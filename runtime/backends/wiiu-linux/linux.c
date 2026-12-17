/* devkitPPC's newlib over 32-bit PowerPC Linux's system calls (docs/adr/1431-*.md).
 *
 * make TARGET=wiiu-linux builds the runtime with the Wii U's compiler, flags
 * and newlib (libc, libm) and libsysbase, as the libretro core and the native
 * app link them, but links programs as static 32-bit big-endian PowerPC Linux
 * executables, which run under qemu-ppc on any other host. wut, which gives
 * libsysbase its system calls on a Wii U, is replaced by this file: the
 * process entry (_start), libsysbase's __syscall_* hooks (exit, clocks, sleep)
 * and a devoptab for the standard streams and for every path, each one calling
 * Linux directly with sc. It follows the Switch's harness
 * (docs/adr/1414-*.md) with the ppc32 system call numbers, flags and
 * structures. Programs run straight through: there are no threads. Nothing
 * here is linked into a Wii U build. */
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

/* Linux ppc32 system call numbers (arch/powerpc/kernel/syscalls/syscall.tbl) */
enum {
    LX_READ = 3,
    LX_WRITE = 4,
    LX_CLOSE = 6,
    LX_CHDIR = 12,
    LX_FSYNC = 118,
    LX_LLSEEK = 140,
    LX_GETCWD = 182,
    LX_MMAP2 = 192,
    LX_FTRUNCATE64 = 194,
    LX_GETDENTS64 = 202,
    LX_EXIT_GROUP = 234,
    LX_OPENAT = 286,
    LX_MKDIRAT = 287,
    LX_UNLINKAT = 292,
    LX_RENAMEAT = 293,
    LX_READLINKAT = 296,
    LX_STATX = 383,
    LX_CLOCK_GETTIME64 = 403,
    LX_CLOCK_GETRES_TIME64 = 406,
    LX_CLOCK_NANOSLEEP_TIME64 = 407,
    LX_PSELECT6_TIME64 = 413
};

/* include/uapi/linux/fcntl.h and stat.h */
#define LX_AT_FDCWD (-100)
#define LX_AT_SYMLINK_NOFOLLOW 0x100
#define LX_AT_REMOVEDIR 0x200
#define LX_AT_EMPTY_PATH 0x1000
#define LX_STATX_BASIC_STATS 0x7ffu

/* sc returns the result in r3, with cr0's summary-overflow bit set when it is
 * an error number (as musl's arch/powerpc/syscall_arch.h); here an error comes
 * back negative, as on other architectures */
static long lx_call(long n, long a, long b, long c, long d, long e, long f) {
    register long r0 __asm__("r0") = n;
    register long r3 __asm__("r3") = a;
    register long r4 __asm__("r4") = b;
    register long r5 __asm__("r5") = c;
    register long r6 __asm__("r6") = d;
    register long r7 __asm__("r7") = e;
    register long r8 __asm__("r8") = f;
    __asm__ volatile("sc\n\tbns+ 1f\n\tneg %1, %1\n1:"
                     : "+r"(r0), "+r"(r3), "+r"(r4), "+r"(r5), "+r"(r6), "+r"(r7), "+r"(r8)
                     :
                     : "memory", "cr0", "r9", "r10", "r11", "r12", "ctr", "xer");
    return r3;
}
#define LX1(n, a) lx_call(n, (long)(a), 0, 0, 0, 0, 0)
#define LX2(n, a, b) lx_call(n, (long)(a), (long)(b), 0, 0, 0, 0)
#define LX3(n, a, b, c) lx_call(n, (long)(a), (long)(b), (long)(c), 0, 0, 0)
#define LX4(n, a, b, c, d) lx_call(n, (long)(a), (long)(b), (long)(c), (long)(d), 0, 0)
#define LX5(n, a, b, c, d, e) lx_call(n, (long)(a), (long)(b), (long)(c), (long)(d), (long)(e), 0)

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

/* arch/powerpc/include/uapi/asm/fcntl.h over asm-generic/fcntl.h */
static int lx_open_flags(int f) {
    int o = f & O_ACCMODE;
    if (f & O_APPEND) o |= 02000;
    if (f & O_CREAT) o |= 0100;
    if (f & O_TRUNC) o |= 01000;
    if (f & O_EXCL) o |= 0200;
    if (f & O_NONBLOCK) o |= 04000;
    if (f & O_DIRECTORY) o |= 040000;
    if (f & O_NOFOLLOW) o |= 0100000;
    return o | 0200000 | 02000000; /* O_LARGEFILE, O_CLOEXEC */
}

/* struct statx (include/uapi/linux/stat.h), the same on every architecture */
struct lx_statx_ts {
    int64_t sec;
    uint32_t nsec;
    int32_t reserved;
};
struct lx_statx {
    uint32_t mask, blksize;
    uint64_t attributes;
    uint32_t nlink, uid, gid;
    uint16_t mode, spare0;
    uint64_t ino, size, blocks, attributes_mask;
    struct lx_statx_ts atime, btime, ctime, mtime;
    uint32_t rdev_major, rdev_minor, dev_major, dev_minor;
    uint64_t spare[14];
};

static int lx_statx(struct _reent *r, int dirfd, const char *path, int flags, struct stat *st) {
    struct lx_statx l;
    if (lx_ret(r, LX5(LX_STATX, dirfd, path, flags, LX_STATX_BASIC_STATS, &l)) < 0)
        return -1;
    memset(st, 0, sizeof *st);
    st->st_dev = (dev_t)(l.dev_major << 8 | l.dev_minor);
    st->st_ino = (ino_t)l.ino;
    st->st_mode = (mode_t)l.mode;
    st->st_nlink = (nlink_t)l.nlink;
    st->st_uid = (uid_t)l.uid;
    st->st_gid = (gid_t)l.gid;
    st->st_rdev = (dev_t)(l.rdev_major << 8 | l.rdev_minor);
    st->st_size = (off_t)l.size;
    st->st_atim.tv_sec = l.atime.sec;
    st->st_atim.tv_nsec = l.atime.nsec;
    st->st_mtim.tv_sec = l.mtime.sec;
    st->st_mtim.tv_nsec = l.mtime.nsec;
    st->st_ctim.tv_sec = l.ctime.sec;
    st->st_ctim.tv_nsec = l.ctime.nsec;
    st->st_blksize = (blksize_t)l.blksize;
    st->st_blocks = (blkcnt_t)l.blocks;
    return 0;
}

static int lx_fstat(struct _reent *r, int fd, struct stat *st) {
    return lx_statx(r, fd, "", LX_AT_EMPTY_PATH, st);
}

/* _llseek: the 64-bit offset in two registers, the result through a pointer */
static off_t lx_seek(struct _reent *r, int fd, off_t pos, int dir) {
    int64_t res;
    uint64_t u = (uint64_t)pos;
    if (lx_ret(r, LX5(LX_LLSEEK, fd, (long)(u >> 32), (long)(uint32_t)u, &res, dir)) < 0)
        return -1;
    return (off_t)res;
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
    return lx_seek(r, ((lx_file *)fs)->fd, pos, dir);
}

static int dev_fstat(struct _reent *r, void *fs, struct stat *st) {
    return lx_fstat(r, ((lx_file *)fs)->fd, st);
}

static int dev_stat(struct _reent *r, const char *path, struct stat *st) {
    return lx_statx(r, LX_AT_FDCWD, lx_path(path), 0, st);
}

static int dev_lstat(struct _reent *r, const char *path, struct stat *st) {
    return lx_statx(r, LX_AT_FDCWD, lx_path(path), LX_AT_SYMLINK_NOFOLLOW, st);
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

/* ftruncate64: the length in an aligned register pair, r5 and r6 */
static int dev_ftruncate(struct _reent *r, void *fs, off_t len) {
    uint64_t u = (uint64_t)len;
    return (int)lx_ret(r, LX4(LX_FTRUNCATE64, ((lx_file *)fs)->fd, 0, (long)(u >> 32), (long)(uint32_t)u));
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
    long fd = lx_ret(r, LX4(LX_OPENAT, LX_AT_FDCWD, lx_path(path), 040000 | 0200000 | 02000000, 0));
    if (fd < 0)
        return NULL;
    d->fd = (int)fd;
    d->pos = d->len = 0;
    return it;
}

static int dev_dirreset(struct _reent *r, DIR_ITER *it) {
    lx_dir *d = it->dirStruct;
    d->pos = d->len = 0;
    return lx_seek(r, d->fd, 0, SEEK_SET) < 0 ? -1 : 0;
}

/* the next entry (struct linux_dirent64: u64 ino, s64 off, u16 reclen, u8
 * type, name), or ENOENT at the end */
static int dev_dirnext(struct _reent *r, DIR_ITER *it, char *name, struct stat *st) {
    lx_dir *d = it->dirStruct;
    const char *e;
    uint64_t ino;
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
    memcpy(&ino, e, sizeof ino);
    memcpy(&reclen, e + 16, sizeof reclen);
    type = (unsigned char)e[18];
    d->pos += reclen;
    strncpy(name, e + 19, NAME_MAX);
    name[NAME_MAX] = 0;
    memset(st, 0, sizeof *st);
    st->st_ino = (ino_t)ino;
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
        (void)fs;                                                                                   \
        return lx_fstat(r, FD, st);                                                                 \
    }                                                                                               \
    static off_t N##_seek(struct _reent *r, void *fs, off_t pos, int dir) {                        \
        (void)fs;                                                                                   \
        return lx_seek(r, FD, pos, dir);                                                            \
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
 * console input on descriptor 0 with it); wut gives none */
#define LX_WORD (8 * (int)sizeof(unsigned long))
int select(int n, fd_set *rd, fd_set *wr, fd_set *ex, struct timeval *tv) {
    unsigned long lr[1024 / LX_WORD], lw[1024 / LX_WORD], le[1024 / LX_WORD];
    fd_set *sets[3] = {rd, wr, ex};
    unsigned long *lsets[3] = {lr, lw, le};
    int map[64], k, i, ln = 0;
    int64_t ts[2];
    long ret;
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
                lsets[k][l / LX_WORD] |= 1ul << (l % LX_WORD);
                if (l + 1 > ln)
                    ln = l + 1;
            }
        }
    }
    if (tv) {
        ts[0] = tv->tv_sec;
        ts[1] = (int64_t)tv->tv_usec * 1000;
    }
    ret = lx_call(LX_PSELECT6_TIME64, ln, (long)(rd ? lr : NULL), (long)(wr ? lw : NULL), (long)(ex ? le : NULL),
                  (long)(tv ? ts : NULL), 0);
    if (ret < 0 && ret > -4096) {
        errno = lx_errno(-ret);
        return -1;
    }
    for (i = 0; i < n; i++) {
        for (k = 0; k < 3; k++) {
            if (sets[k] && FD_ISSET(i, sets[k]) && !(lsets[k][map[i] / LX_WORD] & (1ul << (map[i] % LX_WORD))))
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

/* struct __kernel_timespec: two 64-bit fields */
int __syscall_clock_gettime(clockid_t id, struct timespec *tp) {
    int64_t t[2];
    long c = lx_clock(id);
    if (c < 0) {
        errno = EINVAL;
        return -1;
    }
    if (lx_ret(_REENT, LX2(LX_CLOCK_GETTIME64, c, t)) < 0)
        return -1;
    tp->tv_sec = (time_t)t[0];
    tp->tv_nsec = (long)t[1];
    return 0;
}

int __syscall_clock_getres(clockid_t id, struct timespec *res) {
    int64_t t[2];
    long c = lx_clock(id);
    if (c < 0) {
        errno = EINVAL;
        return -1;
    }
    if (lx_ret(_REENT, LX2(LX_CLOCK_GETRES_TIME64, c, t)) < 0)
        return -1;
    if (res) {
        res->tv_sec = (time_t)t[0];
        res->tv_nsec = (long)t[1];
    }
    return 0;
}

int __syscall_gettod_r(struct _reent *r, struct timeval *tp, struct timezone *tz) {
    int64_t t[2];
    (void)tz;
    if (lx_ret(r, LX2(LX_CLOCK_GETTIME64, 0, t)) < 0)
        return -1;
    if (tp) {
        tp->tv_sec = (time_t)t[0];
        tp->tv_usec = (suseconds_t)(t[1] / 1000);
    }
    return 0;
}

int __syscall_nanosleep(const struct timespec *req, struct timespec *rem) {
    int64_t q[2], m[2];
    q[0] = req->tv_sec;
    q[1] = req->tv_nsec;
    if (lx_ret(_REENT, LX4(LX_CLOCK_NANOSLEEP_TIME64, 1, 0, q, m)) < 0) {
        if (rem) {
            rem->tv_sec = (time_t)m[0];
            rem->tv_nsec = (long)m[1];
        }
        return -1;
    }
    return 0;
}

/* The process entry: Linux's initial stack holds argc, the argument
 * pointers, a null, the environment pointers and a null. r1 points at argc.
 * The EABI's small data areas are addressed from r13 and r2, which the
 * linker's _SDA_BASE_ and _SDA2_BASE_ give. */
extern char **environ;
extern char *fake_heap_start, *fake_heap_end;
extern void __libc_init_array(void);
extern int main(int argc, char **argv);
void qbrt_wlx_start(long *sp);
/* newlib's init and fini arrays call these; with no crti.o they are empty */
void _init(void);
void __init(void);
void __fini(void);
void _init(void) {}
void __init(void) {}
void __fini(void) {}
/* -meabi makes main call __eabi first; libgcc's sets r13 and r2 from symbols
 * that only devkitPPC's own linker scripts define, and _start has set them */
void __eabi(void);
void __eabi(void) {}

__asm__(".text\n"
        ".global _start\n"
        ".type _start, @function\n"
        "_start:\n"
        "  mr 3, 1\n"
        "  clrrwi 1, 1, 4\n"
        "  li 0, 0\n"
        "  stwu 1, -16(1)\n"
        "  stw 0, 0(1)\n"
        "  mtlr 0\n"
        "  lis 13, _SDA_BASE_@ha\n"
        "  addi 13, 13, _SDA_BASE_@l\n"
        "  lis 2, _SDA2_BASE_@ha\n"
        "  addi 2, 2, _SDA2_BASE_@l\n"
        "  bl qbrt_wlx_start\n"
        "  b .\n");

/* The FPSCR the program computes with: IEEE mode (NI, bit 29 in the ISA's
 * numbering, clear), round to nearest (RN 0) and no exception enabled, as
 * the libretro core's program thread sets it (backends/thread/qbrt_thread.c).
 * qemu-ppc starts a process so; a different start is reported. */
static void lx_fpscr(void) {
    union {
        double d;
        uint32_t w[2];
    } f;
    __asm__ volatile("mffs %0" : "=f"(f.d));
    if (f.w[1] & 0xff) {
        static const char msg[] = "wiiu-linux: FPSCR at start was not IEEE mode with round to nearest\n";
        LX3(LX_WRITE, 2, msg, sizeof msg - 1);
        __syscall_exit(127);
    }
}

/* the heap malloc grows into (libsysbase's sbrk between fake_heap_start and
 * fake_heap_end): address space reserved, not committed */
#define HEAP_SIZE (1ul << 30)

void qbrt_wlx_start(long *sp) {
    int argc = (int)sp[0];
    char **argv = (char **)(sp + 1);
    char cwd[PATH_MAX];
    long heap;
    lx_fpscr();
    environ = argv + argc + 1;
    /* PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS | MAP_NORESERVE (powerpc's 0x40) */
    heap = lx_call(LX_MMAP2, 0, (long)HEAP_SIZE, 3, 0x02 | 0x20 | 0x40, -1, 0);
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
