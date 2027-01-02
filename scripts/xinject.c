/*
 * xinject: run a program under an X server and type into its window from a
 * script (docs/adr/1055-*.md). Used by scripts/bless.sh for input cases, and
 * by scripts/conformance.sh with QBOOSTER_INPUT_INJECT. Built in the dev
 * image with "cc -o xinject xinject.c -lX11 -l:libXtst.so.6": the image has
 * the XTest library (libxtst6, which x11-utils needs) but not its headers, so
 * the XTest calls are declared here.
 *
 *   xinject SCRIPT -- COMMAND [ARGS...]
 *
 * COMMAND runs as a child with the caller's stdin, stdout and stderr. Script
 * lines ('#' starts a comment):
 *   wait FILE        wait until FILE exists in the current directory
 *   down KEYSYM      key press (X keysym name: a, Shift_L, Left, F11, ...)
 *   up KEYSYM        key release
 *   tap KEYSYM       press and release
 *   focus out|in     move the keyboard focus to the root window, or back
 *   move X Y         move the pointer to pixel X, Y of the window
 *   press N          mouse button N down (1 left, 2 middle, 3 right, 4 and 5
 *                    the wheel up and down, 6 and 7 the wheel left and right)
 *   release N        mouse button N up
 *   click N          press and release
 *   close            ask the window to close, as its close button does
 *   resize W H       make the window W by H pixels, as a person dragging its
 *                    edge would, and wait until the server has told the
 *                    window's clients of that size (the program may change it
 *                    again at once)
 * Keys, buttons and moves are real server events (XTestFake*Event), so the server keeps the
 * modifier and lock state and every client sees the same thing. Key
 * auto-repeat is turned off for the whole server, so a key held across a
 * wait does not repeat. xinject gives the focus to the child's viewable
 * top-level window (the one whose _NET_WM_PID is the child's or a child's of
 * it, or, where no window has that property, the only viewable one) as soon
 * as it sees it, also during waits, and waits for it before the first key or
 * focus step and until the server reports the focus on it. Before each step
 * it checks that the window is still there and viewable; when it is not (a
 * window SDL2 replaced), it finds the new one and, unless the script last
 * moved the focus out, gives it the focus. Once a window has been found, key
 * and button steps no longer wait for one (a program ending on a key closes
 * its window before the script ends). A wait, or finding the window,
 * that takes longer than 10 s (a wait for a file: XINJECT_WAIT_SECS seconds, when set) ends the run with a line starting "xinject:" on
 * stderr, the child is stopped and the exit status is 125. Otherwise the exit
 * status is the child's.
 */
#define _XOPEN_SOURCE 700
#include <X11/Xatom.h>
#include <X11/Xlib.h>
#include <X11/Xutil.h>

#include <errno.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

/* libXtst (X11/extensions/XTest.h) */
Bool XTestQueryExtension(Display *dpy, int *event_base, int *error_base, int *major, int *minor);
int XTestFakeKeyEvent(Display *dpy, unsigned int keycode, Bool is_press, unsigned long delay);
int XTestFakeButtonEvent(Display *dpy, unsigned int button, Bool is_press, unsigned long delay);
int XTestFakeMotionEvent(Display *dpy, int screen, int x, int y, unsigned long delay);

#define LIMIT_MS 10000
/* Pauses after each key and each focus change, as a person's typing has:
 * SDL takes a release and a press with the same timestamp right after it
 * for an auto-repeat, and reads the server's key state when it gets the
 * focus. */
#define KEY_GAP_MS 20
#define FOCUS_GAP_MS 100

static Display *dpy;
static Window win;
static pid_t child;

static void nap_ms(long ms) {
    struct timespec t = {ms / 1000, (ms % 1000) * 1000000L};
    nanosleep(&t, NULL);
}

static void fail(const char *fmt, const char *arg, int line) {
    fprintf(stderr, "xinject: line %d: ", line);
    fprintf(stderr, fmt, arg);
    fputc('\n', stderr);
    if (child > 0) {
        kill(child, SIGTERM);
        waitpid(child, NULL, 0);
    }
    exit(125);
}

static int child_gone(void) {
    int st;
    if (waitpid(child, &st, WNOHANG) != child)
        return 0;
    child = 0;
    return 1;
}

/* A window can go away between XQueryTree and the calls on it: such errors
 * only make it not found. */
static int ignore_error(Display *d, XErrorEvent *e) {
    (void)d;
    (void)e;
    return 0;
}

/* The window's _NET_WM_PID, or 0 when it has none. */
static long window_pid(Window w) {
    Atom prop = XInternAtom(dpy, "_NET_WM_PID", True), type;
    int format;
    unsigned long n, after;
    unsigned char *data = NULL;
    long pid = 0;
    if (prop == None)
        return 0;
    if (XGetWindowProperty(dpy, w, prop, 0, 1, False, XA_CARDINAL, &type, &format, &n, &after, &data) == Success &&
        data && type == XA_CARDINAL && format == 32 && n == 1)
        pid = (long)*(unsigned long *)data;
    if (data)
        XFree(data);
    return pid;
}

/* 1 if pid is the child or a child of it (the child may be timeout(1)). */
static int ours(long pid) {
    char path[64], buf[512], *p;
    long ppid = 0;
    FILE *f;
    if (pid == (long)child)
        return 1;
    snprintf(path, sizeof path, "/proc/%ld/stat", pid);
    f = fopen(path, "r");
    if (!f)
        return 0;
    if (fgets(buf, sizeof buf, f) && (p = strrchr(buf, ')')) != NULL)
        sscanf(p + 1, " %*c %ld", &ppid);
    fclose(f);
    return ppid == (long)child;
}

static Window find_window(void) {
    Window root_ret, parent, *kids = NULL, mine = 0, any = 0;
    unsigned int n, i, viewable = 0;
    int pids = 0;
    XWindowAttributes wa;
    long pid;
    if (!XQueryTree(dpy, DefaultRootWindow(dpy), &root_ret, &parent, &kids, &n))
        return 0;
    for (i = 0; i < n; i++) {
        if (!XGetWindowAttributes(dpy, kids[i], &wa) || wa.map_state != IsViewable || wa.class != InputOutput)
            continue;
        viewable++;
        any = kids[i];
        pid = window_pid(kids[i]);
        if (pid)
            pids = 1;
        if (pid && ours(pid))
            mine = kids[i];
    }
    if (kids)
        XFree(kids);
    if (mine)
        return mine;
    return !pids && viewable == 1 ? any : 0;
}

/* 0 after "focus out" until "focus in": a window found then does not get it. */
static int want_focus = 1;
/* 1 once a window has been found. */
static int found;

/* The window found is gone or no longer viewable: SDL2 destroys the window
 * it first shows and makes another when its renderer needs OpenGL
 * (SDL_RecreateWindow), and the focus then reverts to the pointer root. */
static int window_lost(void) {
    XWindowAttributes wa;
    return !XGetWindowAttributes(dpy, win, &wa) || wa.map_state != IsViewable;
}

/* Gives the window the focus and waits until the server reports it there;
 * forgets the window (win 0) if it goes meanwhile. */
static void focus_window(void) {
    Window f;
    int t, rev;
    for (t = 0; t < LIMIT_MS; t += 5) {
        if (window_lost()) {
            win = 0;
            return;
        }
        XSetInputFocus(dpy, win, RevertToPointerRoot, CurrentTime);
        XSync(dpy, False);
        XGetInputFocus(dpy, &f, &rev);
        if (f == win)
            break;
        nap_ms(5);
    }
    nap_ms(FOCUS_GAP_MS);
}

/* Looks for the window once (again, when the one found has gone); when
 * found, gives it the focus. */
static void try_window(void) {
    if (win && window_lost())
        win = 0;
    if (win || !(win = find_window()))
        return;
    found = 1;
    if (want_focus)
        focus_window();
}

static void need_window(int line);

/* Keys and buttons need the window only until it is first found: a program
 * that ends on a key closes its window before the rest of the script, whose
 * events then go wherever the server sends them. */
static void key_window(int line) {
    if (found)
        try_window();
    else
        need_window(line);
}

static void need_window(int line) {
    int t;
    if (win && window_lost())
        win = 0;
    for (t = 0; !win && t < LIMIT_MS; t += 10) {
        try_window();
        if (!win)
            nap_ms(10);
    }
    if (!win)
        fail("no viewable window after %s ms", "10000", line);
}

static void send_key(const char *name, int press, int line) {
    KeySym k = XStringToKeysym(name);
    KeyCode kc;
    if (k == NoSymbol)
        fail("unknown keysym %s", name, line);
    kc = XKeysymToKeycode(dpy, k);
    if (!kc)
        fail("no keycode for %s", name, line);
    key_window(line);
    if (!XTestFakeKeyEvent(dpy, kc, press ? True : False, 0))
        fail("XTestFakeKeyEvent failed for %s", name, line);
    XSync(dpy, False);
    nap_ms(KEY_GAP_MS);
}

static void send_focus(int in, int line) {
    need_window(line);
    want_focus = in;
    if (in) {
        focus_window();
        return;
    }
    XSetInputFocus(dpy, DefaultRootWindow(dpy), RevertToPointerRoot, CurrentTime);
    XSync(dpy, False);
    nap_ms(FOCUS_GAP_MS);
}

static void send_move(int x, int y, int line) {
    int rx, ry;
    Window child_win;
    need_window(line);
    if (!XTranslateCoordinates(dpy, win, DefaultRootWindow(dpy), x, y, &rx, &ry, &child_win))
        fail("cannot place the pointer in %s", "the window", line);
    if (!XTestFakeMotionEvent(dpy, DefaultScreen(dpy), rx, ry, 0))
        fail("XTestFakeMotionEvent failed%s", "", line);
    XSync(dpy, False);
    nap_ms(KEY_GAP_MS);
}

static void send_button(const char *name, int press, int line) {
    char *end;
    long n = strtol(name, &end, 10);
    if (*end || n < 1 || n > 9)
        fail("no mouse button %s", name, line);
    key_window(line);
    if (!XTestFakeButtonEvent(dpy, (unsigned)n, press ? True : False, 0))
        fail("XTestFakeButtonEvent failed for %s", name, line);
    XSync(dpy, False);
    nap_ms(KEY_GAP_MS);
}

static void send_close(int line) {
    XEvent e;
    need_window(line);
    memset(&e, 0, sizeof e);
    e.xclient.type = ClientMessage;
    e.xclient.window = win;
    e.xclient.message_type = XInternAtom(dpy, "WM_PROTOCOLS", False);
    e.xclient.format = 32;
    e.xclient.data.l[0] = (long)XInternAtom(dpy, "WM_DELETE_WINDOW", False);
    XSendEvent(dpy, win, False, NoEventMask, &e);
    XSync(dpy, False);
}

/* The size is taken from the server's ConfigureNotify, not read back from the
 * window: a program that refuses a resize can undo it before a read sees it.
 * The server sends none for a size the window already has. */
static void send_resize(int w, int h, int line) {
    XWindowAttributes wa;
    XEvent e;
    int t, done = 0;
    if (w < 1 || h < 1)
        fail("bad size%s", "", line);
    need_window(line);
    XSelectInput(dpy, win, StructureNotifyMask);
    XSync(dpy, False);
    while (XCheckTypedWindowEvent(dpy, win, ConfigureNotify, &e))
        ;
    if (!XGetWindowAttributes(dpy, win, &wa))
        fail("the window went away before %s", "resize", line);
    done = wa.width == w && wa.height == h;
    XResizeWindow(dpy, win, (unsigned)w, (unsigned)h);
    for (t = 0; !done && t < LIMIT_MS; t += 5) {
        XSync(dpy, False);
        while (!done && XCheckTypedWindowEvent(dpy, win, ConfigureNotify, &e))
            done = e.xconfigure.width == w && e.xconfigure.height == h;
        if (!done)
            nap_ms(5);
    }
    XSelectInput(dpy, win, NoEventMask);
    XSync(dpy, False);
    if (!done)
        fail("the window did not take the new size in %s ms", "10000", line);
    nap_ms(KEY_GAP_MS);
}

static void wait_file(const char *path, int line) {
    struct stat st;
    long t, limit = LIMIT_MS;
    const char *env = getenv("XINJECT_WAIT_SECS");
    if (env && strtol(env, NULL, 10) > 0)
        limit = strtol(env, NULL, 10) * 1000;
    for (t = 0; t < limit; t += 5) {
        if (stat(path, &st) == 0)
            return;
        if (child_gone())
            fail("the program ended before %s existed", path, line);
        try_window();
        nap_ms(5);
    }
    fail("%s did not appear in time", path, line);
}

static void run_script(FILE *f) {
    char buf[256], a[128], b[128], c[128];
    int line = 0, n;
    while (fgets(buf, sizeof buf, f)) {
        char *h = strchr(buf, '#');
        line++;
        if (h)
            *h = 0;
        n = sscanf(buf, "%127s %127s %127s", a, b, c);
        if (n <= 0)
            continue;
        if (!strcmp(a, "move") && n == 3)
            send_move(atoi(b), atoi(c), line);
        else if (!strcmp(a, "resize") && n == 3)
            send_resize(atoi(b), atoi(c), line);
        else if (n == 3)
            fail("cannot read: %s", a, line);
        else if (!strcmp(a, "press") && n == 2)
            send_button(b, 1, line);
        else if (!strcmp(a, "release") && n == 2)
            send_button(b, 0, line);
        else if (!strcmp(a, "click") && n == 2) {
            send_button(b, 1, line);
            send_button(b, 0, line);
        } else if (!strcmp(a, "wait") && n == 2)
            wait_file(b, line);
        else if (!strcmp(a, "down") && n == 2)
            send_key(b, 1, line);
        else if (!strcmp(a, "up") && n == 2)
            send_key(b, 0, line);
        else if (!strcmp(a, "tap") && n == 2) {
            send_key(b, 1, line);
            send_key(b, 0, line);
        } else if (!strcmp(a, "focus") && n == 2 && (!strcmp(b, "in") || !strcmp(b, "out")))
            send_focus(b[0] == 'i', line);
        else if (!strcmp(a, "close") && n == 1)
            send_close(line);
        else
            fail("cannot read: %s", a, line);
    }
}

int main(int argc, char **argv) {
    FILE *f;
    int st, eb, erb, ma, mi;
    if (argc < 4 || strcmp(argv[2], "--")) {
        fprintf(stderr, "usage: xinject SCRIPT -- COMMAND [ARGS...]\n");
        return 2;
    }
    f = fopen(argv[1], "r");
    if (!f) {
        fprintf(stderr, "xinject: cannot open %s: %s\n", argv[1], strerror(errno));
        return 2;
    }
    dpy = XOpenDisplay(NULL);
    if (!dpy) {
        fprintf(stderr, "xinject: cannot open the display\n");
        return 2;
    }
    if (!XTestQueryExtension(dpy, &eb, &erb, &ma, &mi)) {
        fprintf(stderr, "xinject: the X server has no XTEST extension\n");
        return 2;
    }
    XSetErrorHandler(ignore_error);
    XAutoRepeatOff(dpy);
    XSync(dpy, False);
    child = fork();
    if (child < 0) {
        fprintf(stderr, "xinject: fork: %s\n", strerror(errno));
        return 2;
    }
    if (child == 0) {
        execvp(argv[3], argv + 3);
        fprintf(stderr, "xinject: cannot run %s: %s\n", argv[3], strerror(errno));
        _exit(127);
    }
    run_script(f);
    fclose(f);
    if (waitpid(child, &st, 0) != child)
        return 125;
    XCloseDisplay(dpy);
    if (WIFEXITED(st))
        return WEXITSTATUS(st);
    return 128 + WTERMSIG(st);
}
