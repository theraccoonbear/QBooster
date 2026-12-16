/*
 * xinject: run a program under an X server and feed its window keyboard and
 * mouse events from a script (docs/adr/1055-*.md). Used by scripts/bless.sh
 * for input cases; built in the dev image with "cc -o xinject xinject.c -lX11".
 *
 *   xinject SCRIPT -- COMMAND [ARGS...]
 *
 * COMMAND runs as a child with the caller's stdin, stdout and stderr. Script
 * lines (scripts/input-script.txt documents them; '#' starts a comment):
 *   wait FILE        wait until FILE exists in the current directory
 *   down KEYSYM      key press (X keysym name: a, Shift_L, Left, F11, ...)
 *   up KEYSYM        key release
 *   tap KEYSYM       press and release
 *   move X Y         pointer motion to window pixel X, Y
 *   press N          mouse button N (1 left, 2 middle, 3 right) down
 *   release N        mouse button N up
 *   wheel up|down    one wheel step (X buttons 4 and 5)
 *   focus out|in     the window loses or gains the keyboard focus
 * Events go to the first viewable top-level window with XSendEvent (an empty
 * event mask sends to the window's creator). Each event carries the modifier
 * and lock state the script has built up, as the X server would report it:
 * the state before the event. A wait, or finding the window, that takes
 * longer than 10 s ends the run with a line starting "xinject:" on stderr,
 * the child is stopped and the exit status is 125. Otherwise the exit status
 * is the child's.
 */
#define _XOPEN_SOURCE 700
#include <X11/Xlib.h>
#include <X11/Xutil.h>
#include <X11/keysym.h>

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

#define LIMIT_MS 10000

static Display *dpy;
static Window win;
static unsigned int state; /* modifier and lock masks, and held buttons */
static int px, py;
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

static Window find_window(void) {
    Window root_ret, parent, *kids = NULL, found = 0;
    unsigned int n, i;
    XWindowAttributes wa;
    if (!XQueryTree(dpy, DefaultRootWindow(dpy), &root_ret, &parent, &kids, &n))
        return 0;
    for (i = 0; i < n && !found; i++)
        if (XGetWindowAttributes(dpy, kids[i], &wa) && wa.map_state == IsViewable && wa.class == InputOutput)
            found = kids[i];
    if (kids)
        XFree(kids);
    return found;
}

static void need_window(int line) {
    int t;
    for (t = 0; !win && t < LIMIT_MS; t += 10) {
        win = find_window();
        if (!win)
            nap_ms(10);
    }
    if (!win)
        fail("no viewable window after %s ms", "10000", line);
}

static unsigned int mask_of(KeySym k) {
    switch (k) {
    case XK_Shift_L: case XK_Shift_R: return ShiftMask;
    case XK_Control_L: case XK_Control_R: return ControlMask;
    case XK_Alt_L: case XK_Alt_R: return Mod1Mask;
    default: return 0;
    }
}

static void send_key(const char *name, int press, int line) {
    KeySym k = XStringToKeysym(name);
    KeyCode kc;
    XEvent ev;
    if (k == NoSymbol)
        fail("unknown keysym %s", name, line);
    kc = XKeysymToKeycode(dpy, k);
    if (!kc)
        fail("no keycode for %s", name, line);
    need_window(line);
    memset(&ev, 0, sizeof ev);
    ev.xkey.type = press ? KeyPress : KeyRelease;
    ev.xkey.display = dpy;
    ev.xkey.window = win;
    ev.xkey.root = DefaultRootWindow(dpy);
    ev.xkey.time = CurrentTime;
    ev.xkey.x = px;
    ev.xkey.y = py;
    ev.xkey.state = state;
    ev.xkey.keycode = kc;
    ev.xkey.same_screen = True;
    if (!XSendEvent(dpy, win, True, 0, &ev))
        fail("XSendEvent failed for %s", name, line);
    XFlush(dpy);
    if (press) {
        state |= mask_of(k);
        if (k == XK_Caps_Lock)
            state ^= LockMask;
        if (k == XK_Num_Lock)
            state ^= Mod2Mask;
    } else {
        state &= ~mask_of(k);
    }
}

static void send_button(int button, int press, int line) {
    XEvent ev;
    unsigned int bm = button >= 1 && button <= 5 ? (Button1Mask << (button - 1)) : 0;
    need_window(line);
    memset(&ev, 0, sizeof ev);
    ev.xbutton.type = press ? ButtonPress : ButtonRelease;
    ev.xbutton.display = dpy;
    ev.xbutton.window = win;
    ev.xbutton.root = DefaultRootWindow(dpy);
    ev.xbutton.time = CurrentTime;
    ev.xbutton.x = px;
    ev.xbutton.y = py;
    ev.xbutton.state = state;
    ev.xbutton.button = (unsigned int)button;
    ev.xbutton.same_screen = True;
    if (!XSendEvent(dpy, win, True, 0, &ev))
        fail("XSendEvent failed for button %s", "", line);
    XFlush(dpy);
    if (press)
        state |= bm;
    else
        state &= ~bm;
}

static void send_motion(int x, int y, int line) {
    XEvent ev;
    need_window(line);
    px = x;
    py = y;
    memset(&ev, 0, sizeof ev);
    ev.xmotion.type = MotionNotify;
    ev.xmotion.display = dpy;
    ev.xmotion.window = win;
    ev.xmotion.root = DefaultRootWindow(dpy);
    ev.xmotion.time = CurrentTime;
    ev.xmotion.x = x;
    ev.xmotion.y = y;
    ev.xmotion.state = state;
    ev.xmotion.same_screen = True;
    if (!XSendEvent(dpy, win, True, 0, &ev))
        fail("XSendEvent failed for %s", "move", line);
    XFlush(dpy);
}

static void send_focus(int in, int line) {
    XEvent ev;
    need_window(line);
    memset(&ev, 0, sizeof ev);
    ev.xfocus.type = in ? FocusIn : FocusOut;
    ev.xfocus.display = dpy;
    ev.xfocus.window = win;
    ev.xfocus.mode = NotifyNormal;
    ev.xfocus.detail = NotifyNonlinear;
    if (!XSendEvent(dpy, win, True, 0, &ev))
        fail("XSendEvent failed for %s", "focus", line);
    XFlush(dpy);
}

static void wait_file(const char *path, int line) {
    struct stat st;
    int t;
    for (t = 0; t < LIMIT_MS; t += 5) {
        if (stat(path, &st) == 0)
            return;
        if (child_gone())
            fail("the program ended before %s existed", path, line);
        nap_ms(5);
    }
    fail("%s did not appear within 10 s", path, line);
}

static void run_script(FILE *f) {
    char buf[256], a[128], b[128];
    int line = 0, n, x, y;
    while (fgets(buf, sizeof buf, f)) {
        char *h = strchr(buf, '#');
        line++;
        if (h)
            *h = 0;
        n = sscanf(buf, "%127s %127s", a, b);
        if (n <= 0)
            continue;
        if (!strcmp(a, "wait") && n == 2)
            wait_file(b, line);
        else if (!strcmp(a, "down") && n == 2)
            send_key(b, 1, line);
        else if (!strcmp(a, "up") && n == 2)
            send_key(b, 0, line);
        else if (!strcmp(a, "tap") && n == 2) {
            send_key(b, 1, line);
            send_key(b, 0, line);
        } else if (!strcmp(a, "move") && sscanf(buf, "%*s %d %d", &x, &y) == 2)
            send_motion(x, y, line);
        else if (!strcmp(a, "press") && n == 2)
            send_button(atoi(b), 1, line);
        else if (!strcmp(a, "release") && n == 2)
            send_button(atoi(b), 0, line);
        else if (!strcmp(a, "wheel") && n == 2 && (!strcmp(b, "up") || !strcmp(b, "down"))) {
            send_button(b[0] == 'u' ? 4 : 5, 1, line);
            send_button(b[0] == 'u' ? 4 : 5, 0, line);
        } else if (!strcmp(a, "focus") && n == 2 && (!strcmp(b, "in") || !strcmp(b, "out")))
            send_focus(b[0] == 'i', line);
        else
            fail("cannot read: %s", a, line);
    }
}

int main(int argc, char **argv) {
    FILE *f;
    int st;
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
