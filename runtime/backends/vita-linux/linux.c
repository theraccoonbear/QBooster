/*
 * The PS Vita's C library off the device (make TARGET=vita-linux,
 * docs/adr/1430-*.md): the entry of a static 32-bit ARM Linux executable
 * linked with vitasdk's newlib, libc.a and libm.a as a Vita .vpk links them,
 * and the Vita system functions that newlib imports (sceIo*, sceKernel*,
 * sceRtc*, sceClib*), written over Linux's system calls (svc #0, EABI). So
 * programs run with the Vita's own libm, printf, malloc, stdio and path
 * handling under qemu-arm, or on a Linux host that runs 32-bit ARM code.
 *
 * - Entry: _start takes the arguments and environment from Linux's initial
 *   stack, puts the VFP in IEEE mode (as the program thread is on the Vita,
 *   backends/thread/qbrt_thread.c), runs newlib's Vita start-up (crt0.c's
 *   _init_vita_newlib), makes Linux's current directory newlib's, then runs
 *   the init array and exit(main()). Two steps are not the Vita's. The
 *   global reent (_impure_ptr) is made the main thread's: code compiled
 *   against vitasdk's headers names stdin, stdout and stderr through the
 *   global reent, while newlib's stdio, built with dynamic reents, sets up
 *   only the thread's (__getreent), and without this step every write to
 *   stdout here fails with EBADF. And stdout and stderr are flushed at exit,
 *   which newlib's exit does only for the global reent's streams. The Vita
 *   builds (TARGET=vita) have no console, so neither shows there.
 * - Paths: newlib resolves every path against its own current directory into
 *   "drive:/path" (fs.c's __realpath); its drive is "app0:" as on the Vita.
 *   Here the drive is dropped and the rest is the Linux path.
 * - Files: a Vita file handle is the Linux descriptor; "tty0:", which newlib
 *   opens for the standard streams, is descriptors 0, 1 and 2. A directory
 *   handle is an entry of a small table (its descriptor, its path and a
 *   getdents64 buffer). Errors are 0x80010000 | errno, newlib's own numbers,
 *   as sceIo* returns them.
 * - Memory: newlib's heap is one block (sceKernelAllocMemBlock), mapped here
 *   with mmap2.
 * - One thread: mutexes and lightweight mutexes always succeed; the thread
 *   local slots newlib keeps its reent pointer in are one static table;
 *   pthreads (vitasdk's libpthread, not linked) are refused, so programs run
 *   straight through.
 * - Time: the clock is UTC; SceDateTime and SceRtcTick (microseconds since
 *   0001-01-01) are converted with the proleptic Gregorian calendar.
 * - Console input: vitasdk's select only watches sockets and its read takes
 *   no descriptor 0 (vitadescriptor.h's is_fd_valid), so neither can read a
 *   console; the Vita builds have none (the libretro and sdl2 backends read no
 *   console input). select and read of descriptor 0 are Linux's here, so the
 *   conformance cases that type at the console still run.
 * - Sockets, message pipes and device control are refused.
 * Nothing here is linked into a Vita build.
 */
#include <errno.h>
#include <pthread.h>
#include <reent.h>
#include <stdarg.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/select.h>
#include <sys/syslimits.h>
#include <time.h>
#include <unistd.h>

#include <psp2/io/devctl.h>
#include <psp2/io/dirent.h>
#include <psp2/io/fcntl.h>
#include <psp2/io/stat.h>
#include <psp2/kernel/clib.h>
#include <psp2/kernel/processmgr.h>
#include <psp2/kernel/sysmem.h>
#include <psp2/kernel/threadmgr.h>
#include <psp2/net/net.h>
#include <psp2/rtc.h>

/* ---- Linux system calls (ARM EABI) ---- */

enum {
    NR_exit_group = 248, NR_read = 3, NR_write = 4, NR_open = 5, NR_close = 6, NR_unlink = 10,
    NR_chmod = 15, NR_rename = 38, NR_mkdir = 39, NR_rmdir = 40, NR_fsync = 118, NR_llseek = 140,
    NR_newselect = 142, NR_nanosleep = 162, NR_getcwd = 183, NR_mmap2 = 192, NR_munmap = 91,
    NR_truncate64 = 193, NR_ftruncate64 = 194, NR_getdents64 = 217, NR_clock_gettime = 263,
    NR_statx = 397,
};

__attribute__((target("arm"), noinline)) static long sys6(long n, long a, long b, long c, long d, long e, long f) {
    register long r0 __asm__("r0") = a;
    register long r1 __asm__("r1") = b;
    register long r2 __asm__("r2") = c;
    register long r3 __asm__("r3") = d;
    register long r4 __asm__("r4") = e;
    register long r5 __asm__("r5") = f;
    register long r7 __asm__("r7") = n;
    __asm__ volatile("svc #0" : "+r"(r0) : "r"(r1), "r"(r2), "r"(r3), "r"(r4), "r"(r5), "r"(r7) : "memory");
    return r0;
}

#define sys1(n, a) sys6(n, (long)(a), 0, 0, 0, 0, 0)
#define sys2(n, a, b) sys6(n, (long)(a), (long)(b), 0, 0, 0, 0)
#define sys3(n, a, b, c) sys6(n, (long)(a), (long)(b), (long)(c), 0, 0, 0)
#define sys4(n, a, b, c, d) sys6(n, (long)(a), (long)(b), (long)(c), (long)(d), 0, 0)
#define sys5(n, a, b, c, d, e) sys6(n, (long)(a), (long)(b), (long)(c), (long)(d), (long)(e), 0)

/* Linux's errno numbers (asm-generic) as newlib's */
static int newlib_errno(long linux_err) {
    switch (linux_err) {
    case 36: return ENAMETOOLONG;
    case 38: return ENOSYS;
    case 39: return ENOTEMPTY;
    case 40: return ELOOP;
    case 75: return EOVERFLOW;
    default: return linux_err > 0 && linux_err <= 34 ? (int)linux_err : EIO;
    }
}

/* a failed Linux call (-errno) as a Vita error code */
static int sce_err(long r) {
    return (int)(0x80010000u | (unsigned)newlib_errno(-r));
}

#define SCE_ERR(e) ((int)(0x80010000u | (unsigned)(e)))

/* ---- paths ---- */

/* "app0:/a/b" -> "/a/b"; a bare drive is the root */
static const char *host_path(const char *p) {
    const char *c = strchr(p, ':'), *s = strchr(p, '/');
    if (c && (!s || c < s))
        p = c + 1;
    return *p ? p : "/";
}

/* ---- time ---- */

static int64_t days_from_civil(int64_t y, unsigned m, unsigned d) {
    y -= m <= 2;
    int64_t era = (y >= 0 ? y : y - 399) / 400;
    unsigned yoe = (unsigned)(y - era * 400);
    unsigned doy = (153 * (m + (m > 2 ? -3 : 9)) + 2) / 5 + d - 1;
    unsigned doe = yoe * 365 + yoe / 4 - yoe / 100 + doy;
    return era * 146097 + (int64_t)doe - 719468;
}

static void civil_from_days(int64_t z, SceDateTime *t) {
    z += 719468;
    int64_t era = (z >= 0 ? z : z - 146096) / 146097;
    unsigned doe = (unsigned)(z - era * 146097);
    unsigned yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365;
    unsigned doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    unsigned mp = (5 * doy + 2) / 153;
    unsigned d = doy - (153 * mp + 2) / 5 + 1;
    unsigned m = mp < 10 ? mp + 3 : mp - 9;
    t->year = (unsigned short)((int64_t)yoe + era * 400 + (m <= 2));
    t->month = (unsigned short)m;
    t->day = (unsigned short)d;
}

/* microseconds since 1970-01-01 <-> SceDateTime */
static void datetime_from_us(int64_t us, SceDateTime *t) {
    int64_t s = us >= 0 ? us / 1000000 : -((-us + 999999) / 1000000);
    int64_t days = s >= 0 ? s / 86400 : -((-s + 86399) / 86400);
    int64_t sod = s - days * 86400;
    civil_from_days(days, t);
    t->hour = (unsigned short)(sod / 3600);
    t->minute = (unsigned short)(sod / 60 % 60);
    t->second = (unsigned short)(sod % 60);
    t->microsecond = (unsigned)(us - s * 1000000);
}

static int64_t us_from_datetime(const SceDateTime *t) {
    int64_t s = days_from_civil(t->year, t->month, t->day) * 86400 + t->hour * 3600 + t->minute * 60 + t->second;
    return s * 1000000 + t->microsecond;
}

/* days from 0001-01-01 to 1970-01-01 */
#define TICK_EPOCH_US (INT64_C(719162) * 86400 * 1000000)

struct linux_timespec32 {
    long tv_sec, tv_nsec;
};

static int64_t now_us(int clock) {
    struct linux_timespec32 ts;
    if (sys2(NR_clock_gettime, clock, &ts) < 0)
        return 0;
    return (int64_t)ts.tv_sec * 1000000 + ts.tv_nsec / 1000;
}

int sceRtcGetCurrentClock(SceDateTime *time, int time_zone) {
    datetime_from_us(now_us(0) + (int64_t)time_zone * 60 * 1000000, time);
    return 0;
}

int sceRtcGetTime_t(const SceDateTime *time, time_t *t) {
    int64_t us = us_from_datetime(time);
    *t = (time_t)(us >= 0 ? us / 1000000 : -((-us + 999999) / 1000000));
    return 0;
}

int sceRtcSetTime_t(SceDateTime *time, time_t t) {
    datetime_from_us((int64_t)t * 1000000, time);
    return 0;
}

int sceRtcGetTick(const SceDateTime *time, SceRtcTick *tick) {
    tick->tick = (SceUInt64)(us_from_datetime(time) + TICK_EPOCH_US);
    return 0;
}

int sceRtcSetTick(SceDateTime *time, const SceRtcTick *tick) {
    datetime_from_us((int64_t)tick->tick - TICK_EPOCH_US, time);
    return 0;
}

int sceRtcConvertUtcToLocalTime(const SceRtcTick *utc, SceRtcTick *local_time) {
    *local_time = *utc;
    return 0;
}

SceUInt64 sceKernelGetProcessTimeWide(void) {
    return (SceUInt64)now_us(1);
}

SceUInt32 sceKernelGetProcessTimeLow(void) {
    return (SceUInt32)now_us(1);
}

int sceKernelLibcGettimeofday(SceKernelTimeval *tv, SceKernelTimezone *tz) {
    int64_t us = now_us(0);
    if (tv) {
        tv->sec = (SceInt32)(us / 1000000);
        tv->usec = (SceInt32)(us % 1000000);
    }
    if (tz)
        tz->value = 0;
    return 0;
}

int sceKernelDelayThread(SceUInt delay) {
    struct linux_timespec32 ts = {(long)(delay / 1000000), (long)(delay % 1000000) * 1000};
    while (sys2(NR_nanosleep, &ts, &ts) == -4) /* EINTR: the rest is in ts */
        ;
    return 0;
}

/* ---- files ---- */

int sceIoOpen(const char *file, int flags, SceMode mode) {
    static int ttys;
    long r, lf;
    (void)mode;
    if (strcmp(file, "tty0:") == 0) {
        if ((flags & SCE_O_RDWR) == SCE_O_RDONLY)
            return 0;
        return ttys < 2 ? ++ttys : SCE_ERR(EMFILE);
    }
    lf = (flags & SCE_O_RDWR) == SCE_O_RDWR ? 02 : flags & SCE_O_WRONLY ? 01 : 00;
    if (flags & SCE_O_CREAT)
        lf |= 0100;
    if (flags & SCE_O_EXCL)
        lf |= 0200;
    if (flags & SCE_O_TRUNC)
        lf |= 01000;
    if (flags & SCE_O_APPEND)
        lf |= 02000;
    if (flags & SCE_O_NBLOCK)
        lf |= 04000;
    lf |= 0400000; /* O_LARGEFILE */
    r = sys3(NR_open, host_path(file), lf, 0666);
    return r < 0 ? sce_err(r) : (int)r;
}

int sceIoClose(SceUID fd) {
    long r = fd <= 2 ? 0 : sys1(NR_close, fd);
    return r < 0 ? sce_err(r) : 0;
}

SceSSize sceIoRead(SceUID fd, void *buf, SceSize nbyte) {
    long r = sys3(NR_read, fd, buf, nbyte);
    return r < 0 ? sce_err(r) : (SceSSize)r;
}

SceSSize sceIoWrite(SceUID fd, const void *buf, SceSize nbyte) {
    long r = sys3(NR_write, fd, buf, nbyte);
    return r < 0 ? sce_err(r) : (SceSSize)r;
}

SceOff sceIoLseek(SceUID fd, SceOff offset, int whence) {
    int64_t result = 0;
    long r = sys5(NR_llseek, fd, (long)((uint64_t)offset >> 32), (long)(uint32_t)offset, &result, whence);
    return r < 0 ? sce_err(r) : (SceOff)result;
}

long sceIoLseek32(SceUID fd, long offset, int whence) {
    SceOff r = sceIoLseek(fd, offset, whence);
    return r < 0 ? (long)r : r > 0x7fffffff ? SCE_ERR(EOVERFLOW) : (long)r;
}

int sceIoRemove(const char *file) {
    long r = sys1(NR_unlink, host_path(file));
    return r < 0 ? sce_err(r) : 0;
}

int sceIoRename(const char *oldname, const char *newname) {
    char from[PATH_MAX];
    snprintf(from, sizeof from, "%s", host_path(oldname));
    long r = sys2(NR_rename, from, host_path(newname));
    return r < 0 ? sce_err(r) : 0;
}

int sceIoMkdir(const char *dir, SceMode mode) {
    long r = sys2(NR_mkdir, host_path(dir), mode & 0777);
    return r < 0 ? sce_err(r) : 0;
}

int sceIoRmdir(const char *path) {
    long r = sys1(NR_rmdir, host_path(path));
    return r < 0 ? sce_err(r) : 0;
}

int sceIoSyncByFd(SceUID fd, int flag) {
    long r;
    (void)flag;
    r = fd <= 2 ? 0 : sys1(NR_fsync, fd);
    return r < 0 ? sce_err(r) : 0;
}

int sceIoDevctl(const char *dev, unsigned int cmd, void *indata, int inlen, void *outdata, int outlen) {
    (void)dev, (void)cmd, (void)indata, (void)inlen, (void)outdata, (void)outlen;
    return SCE_ERR(ENOTSUP);
}

/* Linux's struct statx, the fields used */
struct linux_statx_ts {
    int64_t tv_sec;
    uint32_t tv_nsec;
    int32_t reserved;
};
struct linux_statx {
    uint32_t mask, blksize;
    uint64_t attributes;
    uint32_t nlink, uid, gid;
    uint16_t mode, spare0;
    uint64_t ino, size, blocks, attributes_mask;
    struct linux_statx_ts atime, btime, ctime, mtime;
    uint32_t rdev_major, rdev_minor, dev_major, dev_minor;
    uint64_t spare2[14];
};

static void fill_stat(const struct linux_statx *x, SceIoStat *st) {
    memset(st, 0, sizeof *st);
    switch (x->mode & 0170000) {
    case 0040000:
        st->st_mode = SCE_S_IFDIR;
        st->st_attr = SCE_SO_IFDIR;
        break;
    case 0100000:
        st->st_mode = SCE_S_IFREG;
        st->st_attr = SCE_SO_IFREG;
        break;
    case 0120000:
        st->st_mode = SCE_S_IFLNK;
        st->st_attr = SCE_SO_IFLNK;
        break;
    }
    st->st_mode |= x->mode & 0777;
    st->st_size = (SceOff)x->size;
    datetime_from_us(x->btime.tv_sec * 1000000 + x->btime.tv_nsec / 1000, &st->st_ctime);
    datetime_from_us(x->atime.tv_sec * 1000000 + x->atime.tv_nsec / 1000, &st->st_atime);
    datetime_from_us(x->mtime.tv_sec * 1000000 + x->mtime.tv_nsec / 1000, &st->st_mtime);
}

#define AT_FDCWD (-100)
#define AT_EMPTY_PATH 0x1000
#define STATX_BASIC 0x7ff

int sceIoGetstat(const char *file, SceIoStat *stat) {
    struct linux_statx x;
    long r = sys5(NR_statx, AT_FDCWD, host_path(file), 0, STATX_BASIC, &x);
    if (r < 0)
        return sce_err(r);
    fill_stat(&x, stat);
    return 0;
}

int sceIoGetstatByFd(SceUID fd, SceIoStat *stat) {
    struct linux_statx x;
    long r = sys5(NR_statx, fd, "", AT_EMPTY_PATH, STATX_BASIC, &x);
    if (r < 0)
        return sce_err(r);
    fill_stat(&x, stat);
    return 0;
}

int sceIoChstat(const char *file, SceIoStat *stat, int bits) {
    long r = 0;
    if (bits & SCE_CST_MODE)
        r = sys2(NR_chmod, host_path(file), stat->st_mode & 0777);
    if (r >= 0 && (bits & SCE_CST_SIZE))
        r = sys4(NR_truncate64, host_path(file), 0, (long)(uint32_t)stat->st_size, (long)((uint64_t)stat->st_size >> 32));
    return r < 0 ? sce_err(r) : 0;
}

int sceIoChstatByFd(SceUID fd, const SceIoStat *buf, unsigned int cbit) {
    long r = 0;
    if (cbit & SCE_CST_SIZE)
        r = sys4(NR_ftruncate64, fd, 0, (long)(uint32_t)buf->st_size, (long)((uint64_t)buf->st_size >> 32));
    return r < 0 ? sce_err(r) : 0;
}

/* directories */
#define MAX_DIRS 16
static struct dir {
    int fd, used, pos, len;
    char path[PATH_MAX];
    char buf[4096];
} dirs[MAX_DIRS];

#define DIR_UID 0x4000

SceUID sceIoDopen(const char *dirname) {
    int i;
    long r;
    for (i = 0; i < MAX_DIRS && dirs[i].used; i++)
        ;
    if (i == MAX_DIRS)
        return SCE_ERR(EMFILE);
    snprintf(dirs[i].path, sizeof dirs[i].path, "%s", host_path(dirname));
    r = sys3(NR_open, dirs[i].path, 0400000 | 040000, 0); /* O_LARGEFILE | O_DIRECTORY (ARM) */
    if (r < 0)
        return sce_err(r);
    dirs[i].fd = (int)r;
    dirs[i].used = 1;
    dirs[i].pos = dirs[i].len = 0;
    return DIR_UID + i;
}

int sceIoDread(SceUID fd, SceIoDirent *dir) {
    struct dir *d;
    struct linux_statx x;
    char path[PATH_MAX];
    if (fd < DIR_UID || fd >= DIR_UID + MAX_DIRS || !dirs[fd - DIR_UID].used)
        return SCE_ERR(EBADF);
    d = &dirs[fd - DIR_UID];
    if (d->pos >= d->len) {
        long r = sys3(NR_getdents64, d->fd, d->buf, sizeof d->buf);
        if (r < 0)
            return sce_err(r);
        if (r == 0)
            return 0;
        d->len = (int)r;
        d->pos = 0;
    }
    /* struct linux_dirent64: d_ino (8), d_off (8), d_reclen (2), d_type (1), d_name */
    const char *ent = d->buf + d->pos;
    uint16_t reclen;
    memcpy(&reclen, ent + 16, sizeof reclen);
    d->pos += reclen;
    memset(dir, 0, sizeof *dir);
    snprintf(dir->d_name, sizeof dir->d_name, "%s", ent + 19);
    snprintf(path, sizeof path, "%s/%s", d->path, dir->d_name);
    if (sys5(NR_statx, AT_FDCWD, path, 0x100 /* AT_SYMLINK_NOFOLLOW */, STATX_BASIC, &x) >= 0)
        fill_stat(&x, &dir->d_stat);
    return 1;
}

int sceIoDclose(SceUID fd) {
    if (fd < DIR_UID || fd >= DIR_UID + MAX_DIRS || !dirs[fd - DIR_UID].used)
        return SCE_ERR(EBADF);
    sys1(NR_close, dirs[fd - DIR_UID].fd);
    dirs[fd - DIR_UID].used = 0;
    return 0;
}

/* ---- memory ---- */

#define MAX_BLOCKS 8
static struct {
    void *base;
    SceSize size;
} blocks[MAX_BLOCKS];

SceUID sceKernelAllocMemBlock(const char *name, SceKernelMemBlockType type, SceSize size,
                              SceKernelAllocMemBlockOpt *opt) {
    int i;
    long r;
    (void)name, (void)type, (void)opt;
    for (i = 0; i < MAX_BLOCKS && blocks[i].base; i++)
        ;
    if (i == MAX_BLOCKS)
        return SCE_ERR(ENOMEM);
    r = sys6(NR_mmap2, 0, (long)size, 3 /* PROT_READ | PROT_WRITE */, 0x22 /* MAP_PRIVATE | MAP_ANONYMOUS */, -1, 0);
    if (r < 0 && r > -4096)
        return sce_err(r);
    blocks[i].base = (void *)r;
    blocks[i].size = size;
    return i + 1;
}

int sceKernelGetMemBlockBase(SceUID uid, void **base) {
    if (uid < 1 || uid > MAX_BLOCKS || !blocks[uid - 1].base)
        return SCE_ERR(EINVAL);
    *base = blocks[uid - 1].base;
    return 0;
}

int sceKernelFreeMemBlock(SceUID uid) {
    if (uid < 1 || uid > MAX_BLOCKS || !blocks[uid - 1].base)
        return SCE_ERR(EINVAL);
    sys2(NR_munmap, blocks[uid - 1].base, blocks[uid - 1].size);
    blocks[uid - 1].base = NULL;
    return 0;
}

/* ---- the one thread ---- */

#define THREAD_ID 0x40010003
static void *tls[0x100];

int sceKernelGetThreadId(void) {
    return THREAD_ID;
}

SceUID sceKernelGetProcessId(void) {
    return 0x10005;
}

int sceKernelGetThreadInfo(SceUID thid, SceKernelThreadInfo *info) {
    (void)info;
    return thid == THREAD_ID ? 0 : SCE_ERR(ESRCH);
}

void *sceKernelGetTLSAddr(int key) {
    return key >= 0 && key < 0x100 ? &tls[key] : NULL;
}

void *sceKernelGetThreadTLSAddr(SceUID thid, int key) {
    return thid == THREAD_ID ? sceKernelGetTLSAddr(key) : NULL;
}

int sceKernelCreateLwMutex(SceKernelLwMutexWork *pWork, const char *pName, unsigned int attr, int initCount,
                           const SceKernelLwMutexOptParam *pOptParam) {
    (void)pWork, (void)pName, (void)attr, (void)initCount, (void)pOptParam;
    return 0;
}

int sceKernelDeleteLwMutex(SceKernelLwMutexWork *pWork) {
    (void)pWork;
    return 0;
}

int sceKernelLockLwMutex(SceKernelLwMutexWork *pWork, int lockCount, unsigned int *pTimeout) {
    (void)pWork, (void)lockCount, (void)pTimeout;
    return 0;
}

int sceKernelUnlockLwMutex(SceKernelLwMutexWork *pWork, int unlockCount) {
    (void)pWork, (void)unlockCount;
    return 0;
}

SceUID sceKernelCreateMutex(const char *name, SceUInt attr, int initCount, SceKernelMutexOptParam *option) {
    (void)name, (void)attr, (void)initCount, (void)option;
    return 0x10007;
}

int sceKernelDeleteMutex(SceUID mutexid) {
    (void)mutexid;
    return 0;
}

int sceKernelLockMutex(SceUID mutexid, int lockCount, unsigned int *timeout) {
    (void)mutexid, (void)lockCount, (void)timeout;
    return 0;
}

int sceKernelUnlockMutex(SceUID mutexid, int unlockCount) {
    (void)mutexid, (void)unlockCount;
    return 0;
}

int sceKernelExitProcess(int res) {
    for (;;)
        sys1(NR_exit_group, res);
}

int sceKernelExitThread(int status) {
    return sceKernelExitProcess(status);
}

int sceKernelExitDeleteThread(int status) {
    return sceKernelExitProcess(status);
}

/* pthreads: there is one thread */
int pthread_attr_init(pthread_attr_t *a) {
    (void)a;
    return 0;
}

int pthread_attr_destroy(pthread_attr_t *a) {
    (void)a;
    return 0;
}

int pthread_attr_setstacksize(pthread_attr_t *a, size_t n) {
    (void)a, (void)n;
    return 0;
}

int pthread_create(pthread_t *t, const pthread_attr_t *a, void *(*fn)(void *), void *arg) {
    (void)t, (void)a, (void)fn, (void)arg;
    return EAGAIN;
}

int pthread_join(pthread_t t, void **ret) {
    (void)t, (void)ret;
    return ESRCH;
}

pthread_t pthread_self(void) {
    return (pthread_t)1;
}

int pthread_equal(pthread_t a, pthread_t b) {
    return a == b;
}

int pthread_mutex_lock(pthread_mutex_t *m) {
    (void)m;
    return 0;
}

int pthread_mutex_unlock(pthread_mutex_t *m) {
    (void)m;
    return 0;
}

int pthread_cond_signal(pthread_cond_t *c) {
    (void)c;
    return 0;
}

int pthread_cond_wait(pthread_cond_t *c, pthread_mutex_t *m) {
    (void)c, (void)m;
    return EINVAL;
}

/* ---- refused ---- */

int sceKernelDeleteMsgPipe(SceUID uid) {
    (void)uid;
    return SCE_ERR(EBADF);
}

int sceKernelSendMsgPipe(SceUID uid, void *message, unsigned int size, int unk1, void *unk2, unsigned int *timeout) {
    (void)uid, (void)message, (void)size, (void)unk1, (void)unk2, (void)timeout;
    return SCE_ERR(EBADF);
}

int sceKernelReceiveMsgPipe(SceUID uid, void *message, SceSize size, int unk1, void *unk2, unsigned int *timeout) {
    (void)uid, (void)message, (void)size, (void)unk1, (void)unk2, (void)timeout;
    return SCE_ERR(EBADF);
}

int sceNetRecv(int s, void *buf, unsigned int len, int flags) {
    (void)s, (void)buf, (void)len, (void)flags;
    return (int)0x80410109; /* SCE_NET_ERROR_EBADF */
}

int sceNetSend(int s, const void *msg, unsigned int len, int flags) {
    (void)s, (void)msg, (void)len, (void)flags;
    return (int)0x80410109;
}

int sceNetSocketClose(int s) {
    (void)s;
    return (int)0x80410109;
}

/* ---- SceLibKernel's C helpers ---- */

/* plain loops: newlib's memcpy may itself be sceClibMemcpy */
__attribute__((optimize("no-tree-loop-distribute-patterns"))) void *sceClibMemcpy(void *dst, const void *src,
                                                                                  SceSize len) {
    unsigned char *d = dst;
    const unsigned char *s = src;
    while (len--)
        *d++ = *s++;
    return dst;
}

__attribute__((optimize("no-tree-loop-distribute-patterns"))) void *sceClibMemmove(void *dst, const void *src,
                                                                                   SceSize len) {
    unsigned char *d = dst;
    const unsigned char *s = src;
    if (d < s)
        while (len--)
            *d++ = *s++;
    else
        while (len--)
            d[len] = s[len];
    return dst;
}

__attribute__((optimize("no-tree-loop-distribute-patterns"))) void *sceClibMemset(void *dst, int ch, SceSize len) {
    unsigned char *d = dst;
    while (len--)
        *d++ = (unsigned char)ch;
    return dst;
}

int sceClibPrintf(const char *fmt, ...) {
    char buf[1024];
    va_list ap;
    int n;
    va_start(ap, fmt);
    n = vsnprintf(buf, sizeof buf, fmt, ap);
    va_end(ap);
    if (n > 0)
        sys3(NR_write, 2, buf, (size_t)n < sizeof buf ? (size_t)n : sizeof buf - 1);
    return n;
}

/* ---- the console (see the top) ---- */

_READ_WRITE_RETURN_TYPE read(int fd, void *buf, size_t n) {
    if (fd == 0) {
        long r = sys3(NR_read, 0, buf, n);
        if (r < 0) {
            errno = newlib_errno(-r);
            return -1;
        }
        return r;
    }
    return _read_r(_REENT, fd, buf, n);
}

int select(int nfds, fd_set *readfds, fd_set *writefds, fd_set *exceptfds, struct timeval *timeout) {
    /* Linux's fd_set for descriptor 0 only, and its 32-bit struct timeval */
    unsigned long rd = 1;
    struct {
        long tv_sec, tv_usec;
    } tv = {0, 0};
    long r;
    if (nfds != 1 || !readfds || !FD_ISSET(0, readfds) || writefds || exceptfds) {
        errno = ENOSYS;
        return -1;
    }
    if (timeout) {
        tv.tv_sec = (long)timeout->tv_sec;
        tv.tv_usec = (long)timeout->tv_usec;
    }
    r = sys5(NR_newselect, 1, &rd, 0, 0, timeout ? &tv : NULL);
    if (r < 0) {
        errno = newlib_errno(-r);
        return -1;
    }
    if (!(rd & 1))
        FD_CLR(0, readfds);
    return (int)r;
}

/* ---- entry ---- */

void _init_vita_heap(void);
void _init_vita_reent(void);
void _init_vita_malloc(void);
void _init_vita_io(void);
void __libc_init_array(void);
struct _reent *__getreent(void);
int main(int argc, char **argv);

void _init(void) {
}

void _fini(void) {
}

void _free_vita_newlib(void) {
}

static void flush_std(void) {
    fflush(stdout);
    fflush(stderr);
}

__attribute__((used)) static void start_c(long *sp) {
    int argc = (int)sp[0];
    char **argv = (char **)(sp + 1);
    char cwd[PATH_MAX];
    unsigned fpscr;
    environ = argv + argc + 1;
    __asm__ volatile("vmrs %0, fpscr" : "=r"(fpscr));
    fpscr &= ~(1u << 25 | 1u << 24 | 3u << 22);
    __asm__ volatile("vmsr fpscr, %0" : : "r"(fpscr));
    _init_vita_heap();
    _init_vita_reent();
    _impure_ptr = __getreent();
    _init_vita_malloc();
    _init_vita_io();
    if (sys2(NR_getcwd, cwd, sizeof cwd) > 0)
        chdir(cwd);
    atexit(flush_std);
    __libc_init_array();
    exit(main(argc, argv));
}

__attribute__((naked, target("arm"))) void _start(void) {
    __asm__("mov r0, sp\n\t"
            "bic sp, sp, #7\n\t"
            "bl start_c\n\t"
            "udf #0");
}
