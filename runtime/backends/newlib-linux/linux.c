/* devkitA64's newlib over Linux's system calls (docs/adr/1414-*.md).
 *
 * make TARGET=switch-linux builds the runtime with the Switch's compiler,
 * flags, newlib (libc, libm) and libsysbase, as the .nro links them
 * (docs/adr/1382-*.md, 1383-*.md), but links programs as static aarch64
 * Linux executables, which run under qemu-aarch64 on any other host. libnx,
 * which gives libsysbase its system calls on a Switch, is replaced by this
 * file: the process entry (_start), libsysbase's __syscall_* hooks (exit,
 * clocks, sleep) and a devoptab for the standard streams and for every path,
 * each one calling Linux directly with svc. Programs run straight through:
 * there are no threads. Nothing here is linked into a Switch build. */
#define _DEFAULT_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <reent.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <sys/iosupport.h>
#include <sys/select.h>
#include <sys/stat.h>
#include <sys/time.h>
#include <time.h>
#include <unistd.h>

/* Linux aarch64 system call numbers (asm-generic/unistd.h) */
enum {
    LX_GETCWD = 17,
    LX_MKDIRAT = 34,
    LX_UNLINKAT = 35,
    LX_RENAMEAT = 38,
    LX_FTRUNCATE = 46,
    LX_CHDIR = 49,
    LX_OPENAT = 56,
    LX_CLOSE = 57,
    LX_GETDENTS64 = 61,
    LX_LSEEK = 62,
    LX_READ = 63,
    LX_WRITE = 64,
    LX_PSELECT6 = 72,
    LX_READLINKAT = 78,
    LX_NEWFSTATAT = 79,
    LX_FSTAT = 80,
    LX_FSYNC = 82,
    LX_EXIT_GROUP = 94,
    LX_NANOSLEEP = 101,
    LX_CLOCK_GETTIME = 113,
    LX_CLOCK_GETRES = 114,
    LX_GETTIMEOFDAY = 169,
    LX_MMAP = 222
};

#define LX_AT_FDCWD (-100)
#define LX_AT_REMOVEDIR 0x200
#define LX_AT_SYMLINK_NOFOLLOW 0x100

static long lx_call(long n, long a, long b, long c, long d, long e, long f) {
    register long x8 __asm__("x8") = n;
    register long x0 __asm__("x0") = a;
    register long x1 __asm__("x1") = b;
    register long x2 __asm__("x2") = c;
    register long x3 __asm__("x3") = d;
    register long x4 __asm__("x4") = e;
    register long x5 __asm__("x5") = f;
    __asm__ volatile("svc #0" : "+r"(x0) : "r"(x8), "r"(x1), "r"(x2), "r"(x3), "r"(x4), "r"(x5) : "memory");
    return x0;
}
#define LX0(n) lx_call(n, 0, 0, 0, 0, 0, 0)
#define LX1(n, a) lx_call(n, (long)(a), 0, 0, 0, 0, 0)
#define LX2(n, a, b) lx_call(n, (long)(a), (long)(b), 0, 0, 0, 0)
#define LX3(n, a, b, c) lx_call(n, (long)(a), (long)(b), (long)(c), 0, 0, 0)
#define LX4(n, a, b, c, d) lx_call(n, (long)(a), (long)(b), (long)(c), (long)(d), 0, 0)

/* Linux's errno values that newlib numbers differently (1 to 34 agree) */
static int lx_errno(long e) {
    switch (e) {
    case 35: return EDEADLK;
    case 36: return ENAMETOOLONG;
    case 37: return ENOLCK;
    case 38: return ENOSYS;
    case 39: return ENOTEMPTY;
    case 40: return ELOOP;
    case 75: return EOVERFLOW;
    case 95: return EOPNOTSUPP;
    default: return e >= 1 && e <= 34 ? (int)e : EIO;
    }
}

/* a Linux result: >= 0 as it is, else -1 with newlib's errno in r */
static long lx_ret(struct _reent *r, long v) {
    if (v < 0 && v > -4096) {
        r->_errno = lx_errno(-v);
        return -1;
    }
    return v;
}

/* a path as Linux takes it: without a "device:" prefix */
static const char *lx_path(const char *p) {
    const char *c = strchr(p, ':');
    return c ? c + 1 : p;
}

static int lx_open_flags(int f) {
    int o = f & O_ACCMODE;
    if (f & O_APPEND) o |= 02000;
    if (f & O_CREAT) o |= 0100;
    if (f & O_TRUNC) o |= 01000;
    if (f & O_EXCL) o |= 0200;
    if (f & O_NONBLOCK) o |= 04000;
    if (f & O_DIRECTORY) o |= 040000;
    if (f & O_NOFOLLOW) o |= 0100000;
    return o | 02000000; /* O_CLOEXEC */
}

/* struct stat of Linux aarch64 (asm-generic/stat.h) */
struct lx_stat {
    unsigned long dev, ino;
    unsigned int mode, nlink, uid, gid;
    unsigned long rdev, pad1;
    long size;
    int blksize, pad2;
    long blocks;
    long atime, atime_ns, mtime, mtime_ns, ctime, ctime_ns;
    unsigned int unused[2];
};

static void lx_stat_out(const struct lx_stat *l, struct stat *st) {
    memset(st, 0, sizeof *st);
    st->st_dev = (dev_t)l->dev;
    st->st_ino = (ino_t)l->ino;
    st->st_mode = (mode_t)l->mode;
    st->st_nlink = (nlink_t)l->nlink;
    st->st_uid = (uid_t)l->uid;
    st->st_gid = (gid_t)l->gid;
    st->st_rdev = (dev_t)l->rdev;
    st->st_size = (off_t)l->size;
    st->st_atim.tv_sec = l->atime;
    st->st_atim.tv_nsec = l->atime_ns;
    st->st_mtim.tv_sec = l->mtime;
    st->st_mtim.tv_nsec = l->mtime_ns;
    st->st_ctim.tv_sec = l->ctime;
    st->st_ctim.tv_nsec = l->ctime_ns;
    st->st_blksize = l->blksize;
    st->st_blocks = l->blocks;
}

/* The devoptab of every path, and of the files opened through it. */
typedef struct {
    int fd;
} lx_file;

static int dev_open(struct _reent *r, void *fs, const char *path, int flags, int mode) {
    long fd = lx_ret(r, LX4(LX_OPENAT, LX_AT_FDCWD, lx_path(path), lx_open_flags(flags), mode));
    if (fd < 0)
        return -1;
    ((lx_file *)fs)->fd = (int)fd;
    return 0;
}

static int dev_close(struct _reent *r, void *fs) {
    return (int)lx_ret(r, LX1(LX_CLOSE, ((lx_file *)fs)->fd));
}

static ssize_t dev_write(struct _reent *r, void *fs, const char *p, size_t n) {
    return lx_ret(r, LX3(LX_WRITE, ((lx_file *)fs)->fd, p, n));
}

static ssize_t dev_read(struct _reent *r, void *fs, char *p, size_t n) {
    return lx_ret(r, LX3(LX_READ, ((lx_file *)fs)->fd, p, n));
}

static off_t dev_seek(struct _reent *r, void *fs, off_t pos, int dir) {
    return lx_ret(r, LX3(LX_LSEEK, ((lx_file *)fs)->fd, pos, dir));
}

static int dev_fstat(struct _reent *r, void *fs, struct stat *st) {
    struct lx_stat l;
    if (lx_ret(r, LX2(LX_FSTAT, ((lx_file *)fs)->fd, &l)) < 0)
        return -1;
    lx_stat_out(&l, st);
    return 0;
}

static int stat_at(struct _reent *r, const char *path, struct stat *st, int flags) {
    struct lx_stat l;
    if (lx_ret(r, LX4(LX_NEWFSTATAT, LX_AT_FDCWD, lx_path(path), &l, flags)) < 0)
        return -1;
    lx_stat_out(&l, st);
    return 0;
}

static int dev_stat(struct _reent *r, const char *path, struct stat *st) {
    return stat_at(r, path, st, 0);
}

static int dev_lstat(struct _reent *r, const char *path, struct stat *st) {
    return stat_at(r, path, st, LX_AT_SYMLINK_NOFOLLOW);
}

static int dev_unlink(struct _reent *r, const char *path) {
    return (int)lx_ret(r, LX3(LX_UNLINKAT, LX_AT_FDCWD, lx_path(path), 0));
}

static int dev_rmdir(struct _reent *r, const char *path) {
    return (int)lx_ret(r, LX3(LX_UNLINKAT, LX_AT_FDCWD, lx_path(path), LX_AT_REMOVEDIR));
}

/* libsysbase's chdir hands over the whole new directory; Linux's current
 * directory follows it, so that relative paths resolve the same for both */
static int dev_chdir(struct _reent *r, const char *path) {
    return (int)lx_ret(r, LX1(LX_CHDIR, lx_path(path)));
}

static int dev_rename(struct _reent *r, const char *from, const char *to) {
    return (int)lx_ret(r, LX4(LX_RENAMEAT, LX_AT_FDCWD, lx_path(from), LX_AT_FDCWD, lx_path(to)));
}

static int dev_mkdir(struct _reent *r, const char *path, int mode) {
    return (int)lx_ret(r, LX3(LX_MKDIRAT, LX_AT_FDCWD, lx_path(path), mode));
}

static int dev_ftruncate(struct _reent *r, void *fs, off_t len) {
    return (int)lx_ret(r, LX2(LX_FTRUNCATE, ((lx_file *)fs)->fd, len));
}

static int dev_fsync(struct _reent *r, void *fs) {
    return (int)lx_ret(r, LX1(LX_FSYNC, ((lx_file *)fs)->fd));
}

static ssize_t dev_readlink(struct _reent *r, const char *path, char *buf, size_t n) {
    return lx_ret(r, LX4(LX_READLINKAT, LX_AT_FDCWD, lx_path(path), buf, n));
}

typedef struct {
    int fd;
    size_t pos, len;
    char buf[4096];
} lx_dir;

static DIR_ITER *dev_diropen(struct _reent *r, DIR_ITER *it, const char *path) {
    lx_dir *d = it->dirStruct;
    long fd = lx_ret(r, LX4(LX_OPENAT, LX_AT_FDCWD, lx_path(path), 040000 | 02000000, 0));
    if (fd < 0)
        return NULL;
    d->fd = (int)fd;
    d->pos = d->len = 0;
    return it;
}

static int dev_dirreset(struct _reent *r, DIR_ITER *it) {
    lx_dir *d = it->dirStruct;
    d->pos = d->len = 0;
    return lx_ret(r, LX3(LX_LSEEK, d->fd, 0, SEEK_SET)) < 0 ? -1 : 0;
}

/* the next entry (struct linux_dirent64), or ENOENT at the end */
static int dev_dirnext(struct _reent *r, DIR_ITER *it, char *name, struct stat *st) {
    lx_dir *d = it->dirStruct;
    const char *e;
    unsigned short reclen;
    unsigned char type;
    if (d->pos >= d->len) {
        long n = lx_ret(r, LX3(LX_GETDENTS64, d->fd, d->buf, sizeof d->buf));
        if (n < 0)
            return -1;
        if (n == 0) {
            r->_errno = ENOENT;
            return -1;
        }
        d->len = (size_t)n;
        d->pos = 0;
    }
    e = d->buf + d->pos;
    memcpy(&reclen, e + 16, sizeof reclen);
    type = (unsigned char)e[18];
    d->pos += reclen;
    strncpy(name, e + 19, NAME_MAX);
    name[NAME_MAX] = 0;
    memset(st, 0, sizeof *st);
    memcpy(&st->st_ino, e, sizeof(uint64_t));
    st->st_mode = type == 4 ? S_IFDIR : type == 8 ? S_IFREG : type == 10 ? S_IFLNK : 0;
    return 0;
}

static int dev_dirclose(struct _reent *r, DIR_ITER *it) {
    return (int)lx_ret(r, LX1(LX_CLOSE, ((lx_dir *)it->dirStruct)->fd));
}

static const devoptab_t dev_host = {
    .name = "host",
    .structSize = sizeof(lx_file),
    .open_r = dev_open,
    .close_r = dev_close,
    .write_r = dev_write,
    .read_r = dev_read,
    .seek_r = dev_seek,
    .fstat_r = dev_fstat,
    .stat_r = dev_stat,
    .unlink_r = dev_unlink,
    .chdir_r = dev_chdir,
    .rename_r = dev_rename,
    .mkdir_r = dev_mkdir,
    .dirStateSize = sizeof(lx_dir),
    .diropen_r = dev_diropen,
    .dirreset_r = dev_dirreset,
    .dirnext_r = dev_dirnext,
    .dirclose_r = dev_dirclose,
    .ftruncate_r = dev_ftruncate,
    .fsync_r = dev_fsync,
    .rmdir_r = dev_rmdir,
    .lstat_r = dev_lstat,
    .readlink_r = dev_readlink,
};

/* The standard streams: libsysbase's handles 0, 1 and 2 have no file
 * structure and name the devices 0, 1 and 2, which are Linux's 0, 1 and 2. */
#define STD_DEV(N, FD)                                                                              \
    static ssize_t N##_write(struct _reent *r, void *fs, const char *p, size_t n) {                \
        (void)fs;                                                                                   \
        return lx_ret(r, LX3(LX_WRITE, FD, p, n));                                                  \
    }                                                                                               \
    static ssize_t N##_read(struct _reent *r, void *fs, char *p, size_t n) {                       \
        (void)fs;                                                                                   \
        return lx_ret(r, LX3(LX_READ, FD, p, n));                                                   \
    }                                                                                               \
    static int N##_fstat(struct _reent *r, void *fs, struct stat *st) {                            \
        struct lx_stat l;                                                                           \
        (void)fs;                                                                                   \
        if (lx_ret(r, LX2(LX_FSTAT, FD, &l)) < 0)                                                   \
            return -1;                                                                              \
        lx_stat_out(&l, st);                                                                        \
        return 0;                                                                                   \
    }                                                                                               \
    static off_t N##_seek(struct _reent *r, void *fs, off_t pos, int dir) {                        \
        (void)fs;                                                                                   \
        return lx_ret(r, LX3(LX_LSEEK, FD, pos, dir));                                              \
    }                                                                                               \
    static const devoptab_t N = {                                                                   \
        .name = #N, .write_r = N##_write, .read_r = N##_read, .fstat_r = N##_fstat, .seek_r = N##_seek \
    };
STD_DEV(lx_stdin, 0)
STD_DEV(lx_stdout, 1)
STD_DEV(lx_stderr, 2)

/* the Linux descriptor behind a newlib one, or -1 */
static int lx_fd(int fd) {
    __handle *h = __get_handle(fd);
    if (!h)
        return -1;
    if (h->device <= 2 && !h->fileStruct)
        return (int)h->device;
    return devoptab_list[h->device] == &dev_host ? ((lx_file *)h->fileStruct)->fd : -1;
}

/* select() for descriptors that are Linux's (the headless backend waits for
 * console input on descriptor 0 with it); libnx gives it on a Switch */
int select(int n, fd_set *rd, fd_set *wr, fd_set *ex, struct timeval *tv) {
    unsigned long lr[16], lw[16], le[16];
    fd_set *sets[3] = {rd, wr, ex};
    unsigned long *lsets[3] = {lr, lw, le};
    int map[64], k, i, ln = 0;
    long ts[2], ret;
    if (n > 64) {
        errno = EINVAL;
        return -1;
    }
    memset(lr, 0, sizeof lr);
    memset(lw, 0, sizeof lw);
    memset(le, 0, sizeof le);
    for (i = 0; i < n; i++) {
        map[i] = -1;
        for (k = 0; k < 3; k++) {
            if (sets[k] && FD_ISSET(i, sets[k])) {
                int l = map[i] >= 0 ? map[i] : lx_fd(i);
                if (l < 0 || l >= 1024) {
                    errno = EBADF;
                    return -1;
                }
                map[i] = l;
                lsets[k][l / 64] |= 1ul << (l % 64);
                if (l + 1 > ln)
                    ln = l + 1;
            }
        }
    }
    if (tv) {
        ts[0] = tv->tv_sec;
        ts[1] = tv->tv_usec * 1000;
    }
    ret = lx_call(LX_PSELECT6, ln, (long)(rd ? lr : NULL), (long)(wr ? lw : NULL), (long)(ex ? le : NULL),
                  (long)(tv ? ts : NULL), 0);
    if (ret < 0) {
        errno = lx_errno(-ret);
        return -1;
    }
    for (i = 0; i < n; i++) {
        for (k = 0; k < 3; k++) {
            if (sets[k] && FD_ISSET(i, sets[k]) && !(lsets[k][map[i] / 64] & (1ul << (map[i] % 64))))
                FD_CLR(i, sets[k]);
        }
    }
    return (int)ret;
}

/* libsysbase's hooks */
void __syscall_exit(int rc) {
    for (;;)
        LX1(LX_EXIT_GROUP, rc);
}

static long lx_clock(clockid_t id) {
    switch (id) {
    case CLOCK_REALTIME: return 0;
    case CLOCK_MONOTONIC: return 1;
    default: return -1;
    }
}

int __syscall_clock_gettime(clockid_t id, struct timespec *tp) {
    long t[2], c = lx_clock(id);
    if (c < 0 || lx_ret(_REENT, LX2(LX_CLOCK_GETTIME, c, t)) < 0) {
        errno = c < 0 ? EINVAL : errno;
        return -1;
    }
    tp->tv_sec = t[0];
    tp->tv_nsec = t[1];
    return 0;
}

int __syscall_clock_getres(clockid_t id, struct timespec *res) {
    long t[2], c = lx_clock(id);
    if (c < 0 || lx_ret(_REENT, LX2(LX_CLOCK_GETRES, c, t)) < 0) {
        errno = c < 0 ? EINVAL : errno;
        return -1;
    }
    if (res) {
        res->tv_sec = t[0];
        res->tv_nsec = t[1];
    }
    return 0;
}

int __syscall_gettod_r(struct _reent *r, struct timeval *tp, struct timezone *tz) {
    long t[2];
    (void)tz;
    if (lx_ret(r, LX2(LX_GETTIMEOFDAY, t, 0)) < 0)
        return -1;
    if (tp) {
        tp->tv_sec = t[0];
        tp->tv_usec = t[1];
    }
    return 0;
}

int __syscall_nanosleep(const struct timespec *req, struct timespec *rem) {
    long q[2], m[2];
    q[0] = req->tv_sec;
    q[1] = req->tv_nsec;
    if (lx_ret(_REENT, LX2(LX_NANOSLEEP, q, m)) < 0) {
        if (rem) {
            rem->tv_sec = m[0];
            rem->tv_nsec = m[1];
        }
        return -1;
    }
    return 0;
}

/* The process entry: Linux's initial stack holds argc, the argument
 * pointers, a null, the environment pointers and a null. */
extern char **environ;
extern char *fake_heap_start, *fake_heap_end;
extern void __libc_init_array(void);
extern int main(int argc, char **argv);
void qbrt_nlx_start(long *sp);
/* newlib's init and fini arrays call these; with no crti.o they are empty */
void _init(void);
void _fini(void);
void _init(void) {}
void _fini(void) {}

__asm__(".text\n"
        ".global _start\n"
        ".type _start, %function\n"
        "_start:\n"
        "  mov x29, #0\n"
        "  mov x30, #0\n"
        "  mov x0, sp\n"
        "  bl qbrt_nlx_start\n"
        "  b .\n");

/* the heap malloc grows into (libsysbase's sbrk between fake_heap_start and
 * fake_heap_end): address space reserved, not committed */
#define HEAP_SIZE (4ul << 30)

void qbrt_nlx_start(long *sp) {
    int argc = (int)sp[0];
    char **argv = (char **)(sp + 1);
    char cwd[PATH_MAX];
    long heap;
    environ = argv + argc + 1;
    /* PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS | MAP_NORESERVE */
    heap = lx_call(LX_MMAP, 0, (long)HEAP_SIZE, 3, 0x02 | 0x20 | 0x4000, -1, 0);
    if (heap < 0 && heap > -4096)
        __syscall_exit(127);
    fake_heap_start = (char *)heap;
    fake_heap_end = (char *)heap + HEAP_SIZE;
    devoptab_list[STD_IN] = &lx_stdin;
    devoptab_list[STD_OUT] = &lx_stdout;
    devoptab_list[STD_ERR] = &lx_stderr;
    setDefaultDevice(AddDevice(&dev_host));
    /* libsysbase keeps the current directory itself, starting at "/" */
    if (LX2(LX_GETCWD, cwd, sizeof cwd) < 0 || chdir(cwd) != 0)
        __syscall_exit(127);
    __libc_init_array();
    exit(main(argc, argv));
}
