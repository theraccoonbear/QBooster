/*
 * xclip: another program at the X11 clipboard, for scripts/clipboard-test.sh
 * (docs/adr/1709-*.md), built in the dev image with "cc -o xclip xclip.c -lX11".
 *
 *   xclip [-i] [-n] FIRST SECOND TAKEN READY DONE -- COMMAND [ARGS...]
 *
 * It owns the CLIPBOARD selection with the bytes of the file FIRST, then starts
 * COMMAND as a child. Once the file READY exists (the program has set its own
 * text) it asks for the clipboard as UTF8_STRING and writes the bytes to the
 * file TAKEN, owns the selection again with the bytes of SECOND, makes the file
 * DONE and goes on answering requests until the child ends. With -i it hands
 * its text over in pieces (INCR), as toolkits do for long texts; with -n it
 * offers an image/png target and no text. A wait of more than 20 seconds stops
 * the child: exit status 125 and a line "xclip:" on stderr. Otherwise the exit
 * status is the child's.
 */
#define _XOPEN_SOURCE 700
#include <X11/Xlib.h>
#include <X11/Xatom.h>

#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

#define LIMIT 20.0
#define PIECE 60000

static pid_t child = -1;
static Display *dpy;
static Window win;
static Atom clipboard, targets, utf8, incr, png, taken_prop;
static int in_pieces, no_text;

typedef struct bytes {
    unsigned char *p;
    size_t n;
} bytes;
static bytes owned;

/* one text being handed over in pieces */
static struct {
    Window to;
    Atom prop, type;
    size_t at;
    int active;
} sending;

static double now_s(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec + (double)ts.tv_nsec / 1e9;
}

static void nap(long ms) {
    struct timespec ts;
    ts.tv_sec = ms / 1000;
    ts.tv_nsec = (ms % 1000) * 1000000L;
    nanosleep(&ts, NULL);
}

static void die(const char *what) {
    fprintf(stderr, "xclip: %s\n", what);
    if (child > 0)
        kill(child, SIGKILL);
    exit(125);
}

static bytes slurp(const char *path) {
    bytes b = {NULL, 0};
    FILE *f = fopen(path, "rb");
    size_t cap = 1 << 22;
    if (!f || !(b.p = malloc(cap)))
        die("cannot read a text file");
    b.n = fread(b.p, 1, cap, f);
    fclose(f);
    return b;
}

static void own(const char *path) {
    free(owned.p);
    owned = slurp(path);
    XSetSelectionOwner(dpy, clipboard, win, CurrentTime);
    XSync(dpy, False);
    if (XGetSelectionOwner(dpy, clipboard) != win)
        die("cannot own the clipboard");
}

static void answer(const XSelectionRequestEvent *r) {
    XEvent ev;
    memset(&ev, 0, sizeof ev);
    ev.xselection.type = SelectionNotify;
    ev.xselection.requestor = r->requestor;
    ev.xselection.selection = r->selection;
    ev.xselection.target = r->target;
    ev.xselection.time = r->time;
    ev.xselection.property = r->property;
    if (r->target == targets) {
        Atom list[2];
        list[0] = targets;
        list[1] = no_text ? png : utf8;
        XChangeProperty(dpy, r->requestor, r->property, XA_ATOM, 32, PropModeReplace, (unsigned char *)list, 2);
    } else if (r->target == utf8 && !no_text) {
        if (in_pieces) {
            long total = (long)owned.n;
            XSelectInput(dpy, r->requestor, PropertyChangeMask);
            XChangeProperty(dpy, r->requestor, r->property, incr, 32, PropModeReplace, (unsigned char *)&total, 1);
            sending.to = r->requestor;
            sending.prop = r->property;
            sending.type = utf8;
            sending.at = 0;
            sending.active = 1;
        } else {
            XChangeProperty(dpy, r->requestor, r->property, utf8, 8, PropModeReplace, owned.p, (int)owned.n);
        }
    } else {
        ev.xselection.property = None;
    }
    XSendEvent(dpy, r->requestor, False, 0, &ev);
    XFlush(dpy);
}

static void next_piece(void) {
    size_t n = owned.n - sending.at;
    if (n > PIECE)
        n = PIECE;
    XChangeProperty(dpy, sending.to, sending.prop, sending.type, 8, PropModeReplace, owned.p + sending.at, (int)n);
    XFlush(dpy);
    sending.at += n;
    if (n == 0)
        sending.active = 0;
}

static int ignore_error(Display *d, XErrorEvent *e) {
    (void)d;
    (void)e;
    return 0; /* a requestor may be gone */
}

/* Answers what has come; 1 with the event when a SelectionNotify for us came. */
static int serve(XEvent *got) {
    XEvent ev;
    while (XPending(dpy)) {
        XNextEvent(dpy, &ev);
        if (ev.type == SelectionRequest) {
            answer(&ev.xselectionrequest);
        } else if (ev.type == PropertyNotify && sending.active && ev.xproperty.window == sending.to &&
                   ev.xproperty.atom == sending.prop && ev.xproperty.state == PropertyDelete) {
            next_piece();
        } else if (ev.type == SelectionNotify) {
            *got = ev;
            return 1;
        }
    }
    return 0;
}

static void take(const char *path) {
    XEvent ev;
    double t0 = now_s();
    FILE *f = fopen(path, "wb");
    if (!f)
        die("cannot write the taken text");
    XConvertSelection(dpy, clipboard, utf8, taken_prop, win, CurrentTime);
    XFlush(dpy);
    while (!serve(&ev)) {
        if (now_s() - t0 > LIMIT)
            die("the program never answered the request for its text");
        nap(2);
    }
    if (ev.xselection.property != None) {
        Atom type;
        int format;
        unsigned long n, left;
        unsigned char *p = NULL;
        XGetWindowProperty(dpy, win, taken_prop, 0, 1 << 22, True, AnyPropertyType, &type, &format, &n, &left, &p);
        if (type == incr)
            die("the program sent its text in pieces, which this test does not read");
        fwrite(p, 1, n, f);
        XFree(p);
    } else {
        fputs("(no text)", f);
    }
    fclose(f);
}

int main(int argc, char **argv) {
    XEvent ev;
    double t0;
    int a = 1, status, st;
    for (; a < argc && argv[a][0] == '-' && strcmp(argv[a], "--"); a++) {
        if (!strcmp(argv[a], "-i"))
            in_pieces = 1;
        else if (!strcmp(argv[a], "-n"))
            no_text = 1;
        else
            break;
    }
    if (a + 6 >= argc || strcmp(argv[a + 5], "--"))
        die("usage: xclip [-i] [-n] FIRST SECOND TAKEN READY DONE -- COMMAND [ARGS...]");
    dpy = XOpenDisplay(NULL);
    if (!dpy)
        die("cannot open the display");
    XSetErrorHandler(ignore_error);
    win = XCreateSimpleWindow(dpy, DefaultRootWindow(dpy), -10, -10, 1, 1, 0, 0, 0);
    clipboard = XInternAtom(dpy, "CLIPBOARD", False);
    targets = XInternAtom(dpy, "TARGETS", False);
    utf8 = XInternAtom(dpy, "UTF8_STRING", False);
    incr = XInternAtom(dpy, "INCR", False);
    png = XInternAtom(dpy, "image/png", False);
    taken_prop = XInternAtom(dpy, "TAKEN", False);
    own(argv[a]);
    child = fork();
    if (child < 0)
        die("fork failed");
    if (child == 0) {
        execvp(argv[a + 6], argv + a + 6);
        perror("xclip: exec");
        _exit(127);
    }
    for (t0 = now_s(); access(argv[a + 3], F_OK); nap(2)) {
        if (waitpid(child, &st, WNOHANG) == child)
            die("the program ended before it made the ready file");
        if (now_s() - t0 > LIMIT)
            die("the ready file never came");
        serve(&ev);
    }
    take(argv[a + 2]);
    sending.active = 0;
    own(argv[a + 1]);
    fclose(fopen(argv[a + 4], "w"));
    for (t0 = now_s(); waitpid(child, &status, WNOHANG) != child; nap(2)) {
        if (now_s() - t0 > LIMIT)
            die("the program never ended");
        serve(&ev);
    }
    XCloseDisplay(dpy);
    return WIFEXITED(status) ? WEXITSTATUS(status) : 128 + WTERMSIG(status);
}
