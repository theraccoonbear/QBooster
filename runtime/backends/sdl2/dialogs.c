/*
 * sdl2 backend: the dialogs other than _MESSAGEBOX, shown by a tool of the
 * system (docs/adr/1710-*.md): zenity or kdialog on Linux, for a notification
 * notify-send before them, osascript on macOS. The tool is looked for in PATH
 * each time. With none, and on every other system, the dialog is cancelled.
 *
 * The tool is started with an argument vector, never through a shell. Every
 * string of the program is the value part of an --option=value argument or
 * comes after "--" (for osascript, after an argument that is no option), so
 * the tool takes none for an option. Qt does not stop at "--": see
 * kdialog_args. The tool runs beside the program, which polls the pipe with its
 * answer, and gets none of the program's open files. This file makes no SDL
 * call and runs on the program's side.
 */
#define _XOPEN_SOURCE 700
#define _DARWIN_C_SOURCE /* POSIX_SPAWN_CLOEXEC_DEFAULT */
#include "../../platform.h"
#include "layer.h"

#ifdef __APPLE__
#include <TargetConditionals.h>
#endif

#if (defined(__linux__) && !defined(__ANDROID__)) || (defined(__APPLE__) && !TARGET_OS_IPHONE)

#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <spawn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <unistd.h>

extern char **environ;

static pid_t child; /* 0: no tool is running */
static int out_fd = -1;
static int kind, several;
static char *out;
static size_t out_len, out_cap;

typedef struct args {
    char **v;
    int n, cap;
} args;

static void *need(void *p) {
    if (!p)
        abort();
    return p;
}

static char *join(const char *a, const char *b) {
    size_t n = strlen(a);
    char *s = need(malloc(n + strlen(b) + 1));
    memcpy(s, a, n);
    strcpy(s + n, b);
    return s;
}

/* Adds the argument a followed by b; the vector stays NULL-terminated. */
static void add2(args *l, const char *a, const char *b) {
    if (l->n + 2 > l->cap) {
        l->cap = l->cap ? l->cap * 2 : 16;
        l->v = need(realloc(l->v, (size_t)l->cap * sizeof *l->v));
    }
    l->v[l->n++] = join(a, b);
    l->v[l->n] = NULL;
}

static void add(args *l, const char *a) { add2(l, a, ""); }

static void args_free(args *l) {
    while (l->n)
        free(l->v[--l->n]);
    free(l->v);
}

/* The path of a tool, malloc'd, or NULL. Only absolute directories of PATH count. */
static char *find_tool(const char *name) {
    const char *p = qbrt_plat_getenv("PATH");
    while (p && *p) {
        size_t n = strcspn(p, ":");
        if (*p == '/') {
            char *s = need(malloc(n + strlen(name) + 2));
            memcpy(s, p, n);
            s[n] = '/';
            strcpy(s + n + 1, name);
            if (qbrt_plat_path_kind(s) == 1 && access(s, X_OK) == 0)
                return s;
            free(s);
        }
        p += n;
        p += *p == ':';
    }
    return NULL;
}

/* kdialog takes a relative path for a URL, AppleScript has no current directory */
static char *full_path(const char *path) {
    char cwd[4096], *base, *r;
    if (*path == '/' || qbrt_plat_getcwd(cwd, sizeof cwd) != 0)
        return join(path, "");
    base = join(cwd, "/");
    r = join(base, path);
    free(base);
    return r;
}

#ifdef __APPLE__

/* Argument 1 is the kind of dialog; a cancelled one ends with an error (-128). */
static const char script[] =
#include "dialogs_osascript.h"
    ;

static char *tool_args(const qbrt_dialog *d, args *l) {
    static const char *const kinds[] = {"", "", "input", "open", "save", "folder", "colour", "notify"};
    char *tool = find_tool("osascript"), number[16], *path;
    int i;
    if (!tool)
        return NULL;
    add(l, "osascript");
    add(l, "-e");
    add(l, script);
    add(l, kinds[d->kind]);
    add(l, d->title);
    switch (d->kind) {
    case QBRT_DIALOG_INPUT:
        add(l, d->text);
        add(l, d->initial);
        add(l, d->password ? "hidden" : "shown");
        break;
    case QBRT_DIALOG_OPEN:
    case QBRT_DIALOG_SAVE: {
        char *name, *dir;
        path = full_path(d->initial);
        name = strrchr(path, '/');
        name = name ? name + 1 : path;
        dir = join(path, "");
        dir[name - path] = 0;
        add(l, dir);
        free(dir);
        if (d->kind == QBRT_DIALOG_SAVE)
            add(l, name);
        free(path);
        if (d->kind == QBRT_DIALOG_SAVE)
            break;
        add(l, d->multiple ? "several" : "one");
        /* choose file takes extensions: with a pattern of another form, every file */
        for (i = 0; i < d->n_patterns; i++)
            if (strncmp(d->patterns[i], "*.", 2) || strpbrk(d->patterns[i] + 2, "*?[") || !d->patterns[i][2])
                return tool;
        for (i = 0; i < d->n_patterns; i++)
            add(l, d->patterns[i] + 2);
        break;
    }
    case QBRT_DIALOG_FOLDER:
        path = full_path(d->initial);
        add(l, path);
        free(path);
        break;
    case QBRT_DIALOG_COLOUR:
        for (i = 16; i >= 0; i -= 8) {
            snprintf(number, sizeof number, "%d", (int)(d->colour >> i & 255) * 257);
            add(l, number);
        }
        break;
    default:
        add(l, d->text);
        break;
    }
    return tool;
}

#else

/* s with every character of chars doubled: the tools read backslash escapes in
 * some texts, and zenity's text field a _ before the letter it underlines. */
static char *doubled(const char *s, const char *chars) {
    char *r = need(malloc(strlen(s) * 2 + 1)), *o = r;
    for (; *s; s++) {
        if (strchr(chars, *s))
            *o++ = *s;
        *o++ = *s;
    }
    *o = 0;
    return r;
}

/* The patterns between spaces */
static char *pattern_list(const qbrt_dialog *d) {
    char *s = join("", ""), *t;
    int i;
    for (i = 0; i < d->n_patterns; i++) {
        t = join(s, i ? " " : "");
        free(s);
        s = join(t, d->patterns[i]);
        free(t);
    }
    return s;
}

static const char *icon_name(int icon) {
    return icon == QBRT_ICON_ERROR ? "dialog-error" : icon == QBRT_ICON_WARNING ? "dialog-warning" : icon == QBRT_ICON_QUESTION ? "dialog-question" : "dialog-information";
}

static void colour_name(char *name, size_t cap, uint32_t colour) { snprintf(name, cap, "#%06x", (unsigned)colour); }

static void notify_send_args(const qbrt_dialog *d, args *l) {
    char *text = doubled(d->text, "\\");
    add(l, "notify-send");
    add2(l, "--icon=", icon_name(d->icon));
    add(l, "--");
    add(l, *d->title ? d->title : d->text);
    if (*d->title && *d->text)
        add(l, text);
    free(text);
}

static void zenity_args(const qbrt_dialog *d, args *l) {
    char *text = doubled(d->text, d->kind == QBRT_DIALOG_INPUT ? "\\_" : "\\"), *title, name[16];
    add(l, "zenity");
    switch (d->kind) {
    case QBRT_DIALOG_INPUT:
        add(l, "--entry");
        add2(l, "--text=", text);
        if (*d->initial)
            add2(l, "--entry-text=", d->initial);
        if (d->password)
            add(l, "--hide-text");
        break;
    case QBRT_DIALOG_COLOUR:
        colour_name(name, sizeof name, d->colour);
        add(l, "--color-selection");
        add2(l, "--color=", name);
        break;
    case QBRT_DIALOG_NOTIFY: /* the first line is the title */
        title = doubled(d->title, "\\");
        add(l, "--notification");
        add2(l, "--window-icon=", icon_name(d->icon));
        if (*title) {
            char *head = join(title, "\n"), *both = join(head, text);
            add2(l, "--text=", both);
            free(head);
            free(both);
        } else {
            add2(l, "--text=", text);
        }
        free(title);
        free(text);
        return;
    default:
        add(l, "--file-selection");
        if (d->kind == QBRT_DIALOG_FOLDER)
            add(l, "--directory");
        if (d->kind == QBRT_DIALOG_SAVE) {
            add(l, "--save");
            add(l, "--confirm-overwrite");
        }
        if (d->multiple) {
            add(l, "--multiple");
            add(l, "--separator=|");
        }
        if (*d->initial)
            add2(l, "--filename=", d->initial);
        if (d->n_patterns) {
            char *list = pattern_list(d), *head = join(*d->filter_name ? d->filter_name : list, " | "), *both = join(head, list);
            add2(l, "--file-filter=", both);
            add(l, "--file-filter=* | *");
            free(list);
            free(head);
            free(both);
        }
        break;
    }
    add2(l, "--title=", d->title);
    free(text);
}

/* Qt looks for options of its own (-reverse, -style=, -stylesheet=, ...) in every
 * argument, also after "--". kdialog takes the text to start with and the file
 * filter only as such arguments, so one that is a Qt option is lost to Qt. The
 * path is absolute. */
static void kdialog_args(const qbrt_dialog *d, args *l) {
    char *text = doubled(d->text, "\\"), *path, name[16];
    add(l, "kdialog");
    if (*d->title)
        add2(l, "--title=", d->title);
    switch (d->kind) {
    case QBRT_DIALOG_INPUT:
        add2(l, d->password ? "--password=" : "--inputbox=", text);
        if (!d->password) {
            add(l, "--");
            add(l, d->initial);
        }
        break;
    case QBRT_DIALOG_COLOUR:
        colour_name(name, sizeof name, d->colour);
        add(l, "--getcolor");
        add2(l, "--default=", name);
        break;
    case QBRT_DIALOG_NOTIFY:
        add2(l, "--icon=", icon_name(d->icon));
        add2(l, "--passivepopup=", text);
        add(l, "--");
        add(l, "5");
        break;
    default:
        path = full_path(d->initial);
        add(l, d->kind == QBRT_DIALOG_FOLDER ? "--getexistingdirectory" : d->kind == QBRT_DIALOG_SAVE ? "--getsavefilename" : "--getopenfilename");
        if (d->multiple) {
            add(l, "--multiple");
            add(l, "--separate-output");
        }
        add(l, "--");
        add(l, path);
        free(path);
        if (d->n_patterns) {
            char *list = pattern_list(d), *head = join(d->filter_name, " ("), *open = join(head, list), *all = join(open, ")");
            char *filter = doubled(*d->filter_name ? all : list, "\\");
            add(l, filter);
            free(list);
            free(head);
            free(open);
            free(all);
            free(filter);
        }
        break;
    }
    free(text);
}

/* The desktop's own tool first, as tinyfiledialogs has it */
static int kde(void) {
    const char *s = qbrt_plat_getenv("XDG_CURRENT_DESKTOP");
    if (!s || !*s)
        s = qbrt_plat_getenv("XDG_SESSION_DESKTOP");
    return s && (strstr(s, "KDE") || strstr(s, "LXQt") || strstr(s, "lxqt"));
}

static char *tool_args(const qbrt_dialog *d, args *l) {
    int first = kde(), i;
    char *tool = d->kind == QBRT_DIALOG_NOTIFY ? find_tool("notify-send") : NULL;
    if (tool) {
        notify_send_args(d, l);
        return tool;
    }
    for (i = 0; i < 2; i++) {
        int k = i == 0 ? first : !first;
        tool = find_tool(k ? "kdialog" : "zenity");
        if (tool) {
            (k ? kdialog_args : zenity_args)(d, l);
            return tool;
        }
    }
    return NULL;
}

#endif

/* A program can be started with SIGCHLD ignored. Its children then leave no exit
 * status, and an answered dialog could not be told from a cancelled one. So the
 * signal has its default action while a dialog is open, when the program does
 * nothing but wait, and what the program was started with again after it. */
void qbrt_sdl2_keep_status(int open) {
    static struct sigaction ignored;
    static int changed;
    if (open && !changed && sigaction(SIGCHLD, NULL, &ignored) == 0 && ignored.sa_handler == SIG_IGN) {
        struct sigaction s = ignored;
        s.sa_handler = SIG_DFL;
        changed = sigaction(SIGCHLD, &s, NULL) == 0;
    } else if (!open && changed) {
        sigaction(SIGCHLD, &ignored, NULL);
        changed = 0;
    }
}

/* The program's files are open in the commands of SHELL, as qb64pe's are, so
 * they are not close-on-exec: they are closed in the tool alone. */
static void close_files(posix_spawn_file_actions_t *fa, posix_spawnattr_t *attr) {
#ifdef __APPLE__
    (void)fa;
    posix_spawnattr_setflags(attr, POSIX_SPAWN_CLOEXEC_DEFAULT);
#else
    DIR *dir = opendir("/proc/self/fd");
    struct dirent *e;
    (void)attr;
    while (dir && (e = readdir(dir)) != NULL) {
        int fd = atoi(e->d_name);
        if (fd > 2 && !(fcntl(fd, F_GETFD) & FD_CLOEXEC))
            posix_spawn_file_actions_addclose(fa, fd);
    }
    if (dir)
        closedir(dir);
#endif
}

int qbrt_sdl2_tool_start(const qbrt_dialog *d) {
    args l = {NULL, 0, 0};
    char *tool = tool_args(d, &l);
    posix_spawn_file_actions_t fa;
    posix_spawnattr_t attr;
    int fd[2], err = -1;
    if (tool && pipe(fd) == 0) {
        fcntl(fd[0], F_SETFD, FD_CLOEXEC);
        fcntl(fd[1], F_SETFD, FD_CLOEXEC);
        fcntl(fd[0], F_SETFL, O_NONBLOCK);
        posix_spawn_file_actions_init(&fa);
        posix_spawnattr_init(&attr);
        close_files(&fa, &attr);
        posix_spawn_file_actions_addopen(&fa, 0, "/dev/null", O_RDONLY, 0);
        posix_spawn_file_actions_addopen(&fa, 2, "/dev/null", O_WRONLY, 0);
        posix_spawn_file_actions_adddup2(&fa, fd[1], 1);
        qbrt_sdl2_keep_status(1);
        err = posix_spawn(&child, tool, &fa, &attr, l.v, environ);
        posix_spawn_file_actions_destroy(&fa);
        posix_spawnattr_destroy(&attr);
        close(fd[1]);
        if (err) {
            close(fd[0]);
            child = 0;
            qbrt_sdl2_keep_status(0);
        } else {
            out_fd = fd[0];
            kind = d->kind;
            several = d->multiple;
            out_len = 0;
        }
    }
    args_free(&l);
    free(tool);
    return err == 0;
}

/* #rrggbb, #rrrrggggbbbb, rgb(r,g,b), rgba(r,g,b,a) or r g b; 0 when it is none of them */
static uint32_t colour_of(const char *s) {
    unsigned r, g, b;
    size_t n = strlen(s);
    if (*s == '#') {
        if (strspn(s + 1, "0123456789abcdefABCDEF") != n - 1 || (n != 7 && n != 13))
            return 0;
        if (sscanf(s + 1, n == 7 ? "%2x%2x%2x" : "%2x%*2x%2x%*2x%2x", &r, &g, &b) != 3)
            return 0;
    } else {
        s += strcspn(s, "0123456789");
        if (sscanf(s, "%u%*[ ,]%u%*[ ,]%u", &r, &g, &b) != 3 || r > 255 || g > 255 || b > 255)
            return 0;
    }
    return 0xFF000000u | r << 16 | g << 8 | b;
}

int qbrt_sdl2_tool_poll(qbrt_dialog_answer *a) {
    int status;
    pid_t r;
    while (out_fd >= 0) {
        ssize_t n;
        if (out_cap - out_len < 4097) {
            out_cap = out_cap ? out_cap * 2 : 8192;
            out = need(realloc(out, out_cap));
        }
        n = read(out_fd, out + out_len, 4096);
        if (n > 0) {
            out_len += (size_t)n;
        } else if (n < 0 && errno == EINTR) {
            continue;
        } else if (n < 0 && (errno == EAGAIN || errno == EWOULDBLOCK)) {
            return 0;
        } else {
            close(out_fd);
            out_fd = -1;
        }
    }
    r = waitpid(child, &status, WNOHANG);
    if (r == 0 || (r < 0 && errno == EINTR))
        return 0;
    child = 0;
    qbrt_sdl2_keep_status(0);
    if (out_len && out[out_len - 1] == '\n')
        out_len--;
    if (out)
        out[out_len] = 0;
    if (r > 0 && WIFEXITED(status) && WEXITSTATUS(status) == 0 && out && kind != QBRT_DIALOG_NOTIFY) {
        if (kind == QBRT_DIALOG_COLOUR) {
            a->colour = colour_of(out);
        } else {
            char *p;
            for (p = out; several && (p = strchr(p, '\n')) != NULL; p++)
                *p = '|'; /* kdialog's --separate-output */
            a->text = out;
            out = NULL;
        }
    }
    free(out);
    out = NULL;
    out_cap = 0;
    return 1;
}

void qbrt_sdl2_tool_stop(void) {
    if (child) {
        int i;
        kill(child, SIGTERM);
        for (i = 0; i < 50 && waitpid(child, NULL, WNOHANG) == 0; i++)
            qbrt_headless_sleep_ns(10000000u);
        if (i == 50) {
            kill(child, SIGKILL);
            waitpid(child, NULL, 0);
        }
        child = 0;
        qbrt_sdl2_keep_status(0);
    }
    if (out_fd >= 0)
        close(out_fd);
    out_fd = -1;
}

#else

void qbrt_sdl2_keep_status(int open) { (void)open; }

int qbrt_sdl2_tool_start(const qbrt_dialog *d) {
    (void)d;
    return 0;
}

int qbrt_sdl2_tool_poll(qbrt_dialog_answer *a) {
    (void)a;
    return 1;
}

void qbrt_sdl2_tool_stop(void) {}

#endif
