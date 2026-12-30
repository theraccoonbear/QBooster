/*
 * xshot: run a program under an X server and capture what its window shows
 * (docs/adr/1655-*.md). scripts/window-text-test.sh builds it in the dev image
 * with "cc -o xshot xshot.c -lX11" and runs the same program built by qb64pe
 * and by qbooster's sdl2 backend through it.
 *
 *   xshot [-n COUNT] [-i MS] [-k] [-b] [-t TITLE] [-I ICON] [-p PLACE] [-m MINIMISE] -o DIR -l LIST READY DONE -- COMMAND [ARGS...]
 *
 * COMMAND runs as a child with the caller's stdin, stdout and stderr. Once the
 * file READY exists (the program writes it when its screen is drawn) and
 * 300 ms have passed, xshot reads the child's window COUNT times, MS
 * milliseconds apart (default 40 times, 60 ms), keeping one picture of each
 * distinct content: DIR/HASH.ppm (binary PPM). Then it creates the file DONE,
 * which the program waits for, and waits for the child; with -k it ends the
 * child instead (a program that waits for a key in END). Into the file LIST it
 * writes one line a distinct picture, sorted:
 *   HASH WIDTHxHEIGHT SEEN
 * (HASH is FNV-1a 64 over the pixels, SEEN the number of reads that gave it).
 * With -t TITLE the window's title as the last read saw it (_NET_WM_NAME, else
 * WM_NAME) is written to the file TITLE, followed by a newline.
 * With -I ICON the window's icon as the last read saw it (_NET_WM_ICON, its first
 * image) is written to the file ICON: a line "WIDTH HEIGHT", then a line of 8 hex
 * digits (ARGB) for each pixel, rows top to bottom; the single word none when the
 * window has no icon.
 * With -p PLACE the window's place on the root window at the first read, before
 * the move below, is written to the file PLACE: a line "X Y".
 * With -m MINIMISE the number of times the program asked for its window to be
 * minimised is written to the file MINIMISE. XIconifyWindow sends the request
 * (WM_CHANGE_STATE, IconicState) to the root window for a window manager to act
 * on; there is none, so the window stays, and xshot reads the request instead.
 * The window is the largest viewable child of the root window; the server has
 * no window manager, so it is the program's own window and nothing around it.
 * qb64pe puts its window at -1,-1, where the server refuses to read it, so a
 * window at a negative position is moved to 20,20 first. The part that was
 * outside the screen would then show what the screen had there before, since
 * qb64pe does not always draw it again (#881). So the server is asked, before
 * the first window is mapped, to keep all of its content (a backing store).
 * With -b it is not asked: in a window minimised before it opened qb64pe draws
 * only once the window has been moved, and with a backing store not even then
 * (conformance/window-text/screenicon.bas).
 * A wait of more than XSHOT_WAIT_SECS seconds (default 20) for READY, or for
 * a window, stops the child and ends with status 125 and a line "xshot:" on
 * stderr. Otherwise the exit status is the child's.
 */
#define _XOPEN_SOURCE 700
#include <X11/Xlib.h>
#include <X11/Xatom.h>
#include <X11/Xutil.h>

#include <errno.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

#define MAX_DISTINCT 64

static pid_t child;

static void nap(long ms) {
    struct timespec ts;
    ts.tv_sec = ms / 1000;
    ts.tv_nsec = (ms % 1000) * 1000000L;
    nanosleep(&ts, NULL);
}

static double now_s(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec + (double)ts.tv_nsec / 1e9;
}

static void die(const char *msg) {
    fprintf(stderr, "xshot: %s\n", msg);
    if (child > 0)
        kill(child, SIGKILL);
    exit(125);
}

static int exists(const char *path) {
    struct stat st;
    return stat(path, &st) == 0;
}

/* While the root window's requests are redirected here, as to a window manager,
 * passes them on. The first window to be mapped gets a backing store, and the
 * server handles the requests itself from then on. */
static void first_window(Display *dpy, Window root) {
    XEvent ev;
    while (XCheckMaskEvent(dpy, SubstructureRedirectMask, &ev)) {
        if (ev.type == ConfigureRequest) {
            const XConfigureRequestEvent *c = &ev.xconfigurerequest;
            XWindowChanges ch;
            ch.x = c->x;
            ch.y = c->y;
            ch.width = c->width;
            ch.height = c->height;
            ch.border_width = c->border_width;
            ch.sibling = c->above;
            ch.stack_mode = c->detail;
            XConfigureWindow(dpy, c->window, (unsigned)c->value_mask, &ch);
        } else if (ev.type == MapRequest) {
            XSetWindowAttributes at;
            at.backing_store = Always;
            XChangeWindowAttributes(dpy, ev.xmaprequest.window, CWBackingStore, &at);
            XSelectInput(dpy, root, SubstructureNotifyMask);
            XMapWindow(dpy, ev.xmaprequest.window);
        }
        XSync(dpy, False);
    }
}

static Window find_window(Display *dpy, Window root) {
    Window r, p, *kids = NULL, best = 0;
    unsigned int n, i;
    long best_area = 0;
    if (!XQueryTree(dpy, root, &r, &p, &kids, &n))
        return 0;
    for (i = 0; i < n; i++) {
        XWindowAttributes a;
        if (XGetWindowAttributes(dpy, kids[i], &a) && a.map_state == IsViewable && (long)a.width * a.height > best_area) {
            best_area = (long)a.width * a.height;
            best = kids[i];
        }
    }
    if (kids)
        XFree(kids);
    return best;
}

/* The window's icon: _NET_WM_ICON's first image as text (see the header); "none" when the window has none. */
static void read_icon(Display *dpy, Window win, FILE *f) {
    Atom prop = XInternAtom(dpy, "_NET_WM_ICON", False), type;
    int fmt;
    unsigned long n, after, w, h, i;
    unsigned char *data = NULL;
    if (XGetWindowProperty(dpy, win, prop, 0, 1L << 20, False, XA_CARDINAL, &type, &fmt, &n, &after, &data) != Success || !data ||
        type != XA_CARDINAL || fmt != 32 || n < 2) {
        fprintf(f, "none\n");
        if (data)
            XFree(data);
        return;
    }
    {
        const unsigned long *v = (const unsigned long *)data;
        w = v[0] & 0xFFFFFFFFul;
        h = v[1] & 0xFFFFFFFFul;
        if (w * h + 2 > n) {
            fprintf(f, "none\n");
        } else {
            fprintf(f, "%lu %lu\n", w, h);
            for (i = 0; i < w * h; i++)
                fprintf(f, "%08lX\n", v[2 + i] & 0xFFFFFFFFul);
        }
    }
    XFree(data);
}

/* The window's title: _NET_WM_NAME (UTF-8) when it has one, else WM_NAME; "" when neither is set. */
static void read_title(Display *dpy, Window win, char *out, size_t cap) {
    Atom name = XInternAtom(dpy, "_NET_WM_NAME", False), utf8 = XInternAtom(dpy, "UTF8_STRING", False), type;
    int fmt;
    unsigned long n, after;
    unsigned char *data = NULL;
    out[0] = 0;
    if (XGetWindowProperty(dpy, win, name, 0, (long)(cap / 4), False, utf8, &type, &fmt, &n, &after, &data) == Success && data) {
        if (type == utf8 && fmt == 8) {
            size_t len = n < cap - 1 ? n : cap - 1;
            memcpy(out, data, len);
            out[len] = 0;
            XFree(data);
            return;
        }
        XFree(data);
        data = NULL;
    }
    {
        XTextProperty tp;
        if (XGetWMName(dpy, win, &tp) && tp.value) {
            if (tp.format == 8) {
                size_t len = tp.nitems < cap - 1 ? tp.nitems : cap - 1;
                memcpy(out, tp.value, len);
                out[len] = 0;
            }
            XFree(tp.value);
        }
    }
}

int main(int argc, char **argv) {
    int count = 40, interval = 60, i, k, ndist = 0, status, seen[MAX_DISTINCT], dw[MAX_DISTINCT], dh[MAX_DISTINCT];
    uint64_t dist[MAX_DISTINCT];
    const char *dir = NULL, *list = NULL, *title_file = NULL, *icon_file = NULL, *place_file = NULL, *minimise_file = NULL, *ready, *done, *wait_env = getenv("XSHOT_WAIT_SECS");
    double limit = wait_env ? atof(wait_env) : 20, t0;
    Display *dpy;
    Window root, win;
    static char title[8192];
    int icon_seen = 0, placed = 0, place_x = 0, place_y = 0;
    int a = 1, kill_child = 0, keep = 1;
    while (a < argc && argv[a][0] == '-' && strcmp(argv[a], "--")) {
        if (!strcmp(argv[a], "-n") && a + 1 < argc)
            count = atoi(argv[++a]);
        else if (!strcmp(argv[a], "-i") && a + 1 < argc)
            interval = atoi(argv[++a]);
        else if (!strcmp(argv[a], "-k"))
            kill_child = 1;
        else if (!strcmp(argv[a], "-b"))
            keep = 0;
        else if (!strcmp(argv[a], "-t") && a + 1 < argc)
            title_file = argv[++a];
        else if (!strcmp(argv[a], "-I") && a + 1 < argc)
            icon_file = argv[++a];
        else if (!strcmp(argv[a], "-p") && a + 1 < argc)
            place_file = argv[++a];
        else if (!strcmp(argv[a], "-m") && a + 1 < argc)
            minimise_file = argv[++a];
        else if (!strcmp(argv[a], "-l") && a + 1 < argc)
            list = argv[++a];
        else if (!strcmp(argv[a], "-o") && a + 1 < argc)
            dir = argv[++a];
        else
            die("usage: xshot [-n COUNT] [-i MS] [-k] [-b] [-t TITLE] [-I ICON] [-p PLACE] [-m MINIMISE] -o DIR -l LIST READY DONE -- COMMAND [ARGS...]");
        a++;
    }
    if (!dir || !list || a + 3 >= argc || strcmp(argv[a + 2], "--"))
        die("usage: xshot [-n COUNT] [-i MS] [-k] [-b] [-t TITLE] [-I ICON] [-p PLACE] [-m MINIMISE] -o DIR -l LIST READY DONE -- COMMAND [ARGS...]");
    ready = argv[a];
    done = argv[a + 1];
    if (mkdir(dir, 0777) && errno != EEXIST)
        die("cannot create the picture directory");
    dpy = XOpenDisplay(NULL);
    if (!dpy)
        die("cannot open the display");
    root = DefaultRootWindow(dpy);
    XSelectInput(dpy, root, SubstructureNotifyMask | (keep ? SubstructureRedirectMask : 0));
    XSync(dpy, False);
    child = fork();
    if (child < 0)
        die("fork failed");
    if (child == 0) {
        execvp(argv[a + 3], argv + a + 3);
        perror("xshot: exec");
        _exit(127);
    }
    t0 = now_s();
    while (!exists(ready)) {
        int st;
        if (waitpid(child, &st, WNOHANG) == child)
            die("the program ended before it made the ready file");
        if (now_s() - t0 > limit)
            die("the ready file never came");
        first_window(dpy, root);
        nap(20);
    }
    for (i = 0; i < 15; i++) {
        first_window(dpy, root);
        nap(20);
    }
    win = 0;
    for (i = 0; i < count; i++) {
        XWindowAttributes at;
        XImage *img;
        uint64_t h = 1469598103934665603ULL;
        int x, y;
        first_window(dpy, root);
        win = find_window(dpy, root);
        if (!win) {
            if (now_s() - t0 > limit)
                die("the program has no window");
            nap(interval);
            continue;
        }
        XGetWindowAttributes(dpy, win, &at);
        read_title(dpy, win, title, sizeof title);
        icon_seen = 1;
        if (!placed) {
            placed = 1;
            place_x = at.x;
            place_y = at.y;
        }
        if (at.x < 0 || at.y < 0) {
            /* qb64pe places its window at -1,-1, so the first row and column
             * cannot be read; the server has no window manager to object */
            XMoveWindow(dpy, win, 20, 20);
            XSync(dpy, False);
            nap(100);
            XGetWindowAttributes(dpy, win, &at);
        }
        if (getenv("XSHOT_DEBUG")) {
            Window ch;
            int rx, ry;
            XTranslateCoordinates(dpy, win, root, 0, 0, &rx, &ry, &ch);
            fprintf(stderr, "xshot: window %lx at %d,%d border %d content in root %d,%d size %dx%d depth %d\n", (unsigned long)win,
                    at.x, at.y, at.border_width, rx, ry, at.width, at.height, at.depth);
        }
        img = XGetImage(dpy, win, 0, 0, (unsigned)at.width, (unsigned)at.height, AllPlanes, ZPixmap);
        if (!img)
            die("XGetImage failed");
        for (y = 0; y < img->height; y++)
            for (x = 0; x < img->width; x++) {
                unsigned long p = XGetPixel(img, x, y) & 0xFFFFFF;
                h = (h ^ (p & 0xFF)) * 1099511628211ULL;
                h = (h ^ ((p >> 8) & 0xFF)) * 1099511628211ULL;
                h = (h ^ ((p >> 16) & 0xFF)) * 1099511628211ULL;
            }
        h = (h ^ (uint64_t)img->width) * 1099511628211ULL;
        h = (h ^ (uint64_t)img->height) * 1099511628211ULL;
        for (k = 0; k < ndist && dist[k] != h; k++)
            ;
        if (k == ndist && ndist < MAX_DISTINCT) {
            char path[4096];
            FILE *f;
            snprintf(path, sizeof path, "%s/%016llx.ppm", dir, (unsigned long long)h);
            f = fopen(path, "wb");
            if (!f)
                die("cannot write a picture");
            fprintf(f, "P6\n%d %d\n255\n", img->width, img->height);
            for (y = 0; y < img->height; y++)
                for (x = 0; x < img->width; x++) {
                    unsigned long p = XGetPixel(img, x, y);
                    fputc((int)((p >> 16) & 0xFF), f);
                    fputc((int)((p >> 8) & 0xFF), f);
                    fputc((int)(p & 0xFF), f);
                }
            fclose(f);
            dist[ndist] = h;
            seen[ndist] = 0;
            dw[ndist] = img->width;
            dh[ndist] = img->height;
            ndist++;
        }
        if (k < ndist)
            seen[k]++;
        XDestroyImage(img);
        nap(interval);
    }
    if (minimise_file) {
        FILE *f = fopen(minimise_file, "w");
        Atom change = XInternAtom(dpy, "WM_CHANGE_STATE", False);
        XEvent ev;
        int asked = 0;
        if (!f)
            die("cannot write the minimise file");
        XSync(dpy, False);
        while (XCheckTypedEvent(dpy, ClientMessage, &ev))
            if (ev.xclient.message_type == change && ev.xclient.format == 32 && ev.xclient.data.l[0] == IconicState && ev.xclient.window == win)
                asked++;
        fprintf(f, "%d\n", asked);
        fclose(f);
    }
    if (place_file) {
        FILE *f = fopen(place_file, "w");
        if (!f)
            die("cannot write the place file");
        fprintf(f, "%d %d\n", place_x, place_y);
        fclose(f);
    }
    if (icon_file) {
        FILE *f = fopen(icon_file, "w");
        if (!f)
            die("cannot write the icon file");
        if (icon_seen)
            read_icon(dpy, win, f);
        else
            fprintf(f, "none\n");
        fclose(f);
    }
    if (title_file) {
        FILE *f = fopen(title_file, "w");
        if (!f)
            die("cannot write the title file");
        fprintf(f, "%s\n", title);
        fclose(f);
    }
    {
        FILE *f = fopen(done, "w");
        if (f)
            fclose(f);
    }
    XCloseDisplay(dpy);
    for (i = 0; i < ndist; i++)
        for (k = i + 1; k < ndist; k++)
            if (dist[k] < dist[i]) {
                uint64_t td = dist[i];
                int ts = seen[i], tw = dw[i], th = dh[i];
                dist[i] = dist[k];
                seen[i] = seen[k];
                dw[i] = dw[k];
                dh[i] = dh[k];
                dist[k] = td;
                seen[k] = ts;
                dw[k] = tw;
                dh[k] = th;
            }
    {
        FILE *f = fopen(list, "w");
        if (!f)
            die("cannot write the list");
        for (i = 0; i < ndist; i++)
            fprintf(f, "%016llx %dx%d %d\n", (unsigned long long)dist[i], dw[i], dh[i], seen[i]);
        fclose(f);
    }
    if (kill_child) {
        kill(child, SIGTERM);
        waitpid(child, &status, 0);
        return 0;
    }
    if (waitpid(child, &status, 0) < 0)
        return 125;
    return WIFEXITED(status) ? WEXITSTATUS(status) : 128 + (WIFSIGNALED(status) ? WTERMSIG(status) : 0);
}
