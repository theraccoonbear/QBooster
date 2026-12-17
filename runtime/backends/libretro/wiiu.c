/*
 * The libretro core on the Wii U (make TARGET=wiiu, docs/adr/1431-*.md):
 * what the runtime needs from Cafe OS inside RetroArch's Wii U port.
 *
 * RetroArch's port links devkitPPC's newlib without wut, so newlib's
 * libsysbase finds none of its thread, lock, condition and sleep hooks:
 * pthread_create fails and every lock (malloc's among them) does nothing. The
 * core runs the program on a thread of its own beside RetroArch's (host-driven
 * mode, docs/adr/1069-*.md), so this file gives those hooks, over the Cafe OS
 * calls RetroArch's own import stubs (wiiu/system/imports.h) already bring in.
 *
 * Locks are a word set by compare-and-swap to the owning thread; a thread that
 * finds one taken, or waits on a condition, sleeps NAP_TICKS between looks. A
 * condition is a counter that signal and broadcast advance, so a waiter that
 * read it under the lock cannot miss a wake-up. Every thread made here starts
 * with FPSCR 0: IEEE mode, round to nearest, no exception enabled.
 */
#include <errno.h>
#include <malloc.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <sys/iosupport.h>
#include <sys/lock.h>
#include <time.h>

/* coreinit, as RetroArch's wiiu/include/wiiu/os/thread.h and time.h declare it */
typedef struct OSThread OSThread;
typedef int (*OSThreadEntryPointFn)(int argc, const char **argv);
int OSCreateThread(OSThread *thread, OSThreadEntryPointFn entry, int32_t argc, char *argv, void *stack,
                   uint32_t stack_size, int32_t priority, uint8_t attributes);
int32_t OSResumeThread(OSThread *thread);
int OSJoinThread(OSThread *thread, int *result);
OSThread *OSGetCurrentThread(void);
void OSExitThread(int32_t result);
uint32_t OSGetCoreId(void);
void OSSleepTicks(int64_t ticks);
int64_t OSGetSystemTime(void);

/* the timer's rate: the bus clock (248.625 MHz) / 4, RetroArch's sec_to_ticks */
#define TICKS_PER_SEC 62156250
#define NAP_TICKS (TICKS_PER_SEC / 10000)
#define OSTHREAD_SIZE 0x6a0 /* wut's coreinit/thread.h: WUT_CHECK_SIZE(OSThread, 0x6a0) */
#define DEFAULT_STACK (1024 * 1024)
#define PRIORITY 16

uint64_t qbrt_wiiu_time_ns(void) {
    uint64_t t = (uint64_t)OSGetSystemTime();
    return t / TICKS_PER_SEC * 1000000000u + t % TICKS_PER_SEC * 1000000000u / TICKS_PER_SEC;
}

static void nap(void) {
    OSSleepTicks(NAP_TICKS);
}

static uint32_t self_tag(void) {
    return (uint32_t)(uintptr_t)OSGetCurrentThread();
}

static int take(_LOCK_T *lock, uint32_t tag) {
    uint32_t free_ = 0;
    return __atomic_compare_exchange_n(lock, &free_, tag, 0, __ATOMIC_ACQUIRE, __ATOMIC_RELAXED);
}

void __syscall_lock_init(_LOCK_T *lock) {
    *lock = 0;
}

void __syscall_lock_acquire(_LOCK_T *lock) {
    uint32_t tag = self_tag();
    while (!take(lock, tag))
        nap();
}

int __syscall_lock_try_acquire(_LOCK_T *lock) {
    return take(lock, self_tag()) ? 0 : EBUSY;
}

void __syscall_lock_release(_LOCK_T *lock) {
    __atomic_store_n(lock, 0, __ATOMIC_RELEASE);
}

void __syscall_lock_close(_LOCK_T *lock) {
    (void)lock;
}

void __syscall_lock_init_recursive(_LOCK_RECURSIVE_T *lock) {
    lock->lock = 0;
    lock->counter = 0;
}

void __syscall_lock_acquire_recursive(_LOCK_RECURSIVE_T *lock) {
    uint32_t tag = self_tag();
    if (__atomic_load_n(&lock->lock, __ATOMIC_RELAXED) != tag)
        while (!take(&lock->lock, tag))
            nap();
    lock->counter++;
}

int __syscall_lock_try_acquire_recursive(_LOCK_RECURSIVE_T *lock) {
    uint32_t tag = self_tag();
    if (__atomic_load_n(&lock->lock, __ATOMIC_RELAXED) != tag && !take(&lock->lock, tag))
        return EBUSY;
    lock->counter++;
    return 0;
}

void __syscall_lock_release_recursive(_LOCK_RECURSIVE_T *lock) {
    if (--lock->counter == 0)
        __atomic_store_n(&lock->lock, 0, __ATOMIC_RELEASE);
}

void __syscall_lock_close_recursive(_LOCK_RECURSIVE_T *lock) {
    (void)lock;
}

int __syscall_cond_signal(_COND_T *cond) {
    __atomic_add_fetch(cond, 1, __ATOMIC_RELEASE);
    return 0;
}

int __syscall_cond_broadcast(_COND_T *cond) {
    __atomic_add_fetch(cond, 1, __ATOMIC_RELEASE);
    return 0;
}

static int wait_change(_COND_T *cond, uint32_t seen, uint64_t timeout_ns) {
    uint64_t end = timeout_ns == UINT64_MAX ? UINT64_MAX : qbrt_wiiu_time_ns() + timeout_ns;
    while (__atomic_load_n(cond, __ATOMIC_ACQUIRE) == seen) {
        if (end != UINT64_MAX && qbrt_wiiu_time_ns() >= end)
            return ETIMEDOUT;
        nap();
    }
    return 0;
}

int __syscall_cond_wait(_COND_T *cond, _LOCK_T *lock, uint64_t timeout_ns) {
    uint32_t seen = __atomic_load_n(cond, __ATOMIC_ACQUIRE);
    int r;
    __syscall_lock_release(lock);
    r = wait_change(cond, seen, timeout_ns);
    __syscall_lock_acquire(lock);
    return r;
}

int __syscall_cond_wait_recursive(_COND_T *cond, _LOCK_RECURSIVE_T *lock, uint64_t timeout_ns) {
    uint32_t seen = __atomic_load_n(cond, __ATOMIC_ACQUIRE), depth = lock->counter;
    int r;
    lock->counter = 1;
    __syscall_lock_release_recursive(lock);
    r = wait_change(cond, seen, timeout_ns);
    __syscall_lock_acquire_recursive(lock);
    lock->counter = depth;
    return r;
}

void __syscall_cond_close(_COND_T *cond) {
    (void)cond;
}

struct __pthread_t {
    unsigned char os[OSTHREAD_SIZE] __attribute__((aligned(16))); /* the OSThread, first */
    void *(*func)(void *);
    void *arg;
    void *result;
    void *own_stack;
};

static int thread_entry(int argc, const char **argv) {
    struct __pthread_t *t = (struct __pthread_t *)(void *)argv;
    double zero = 0.0;
    (void)argc;
    __asm__ volatile("mtfsf 0xff,%0" : : "f"(zero));
    t->result = t->func(t->arg);
    return 0;
}

int __syscall_thread_create(struct __pthread_t **thread, void *(*func)(void *), void *arg, void *stack_addr,
                            size_t stack_size) {
    struct __pthread_t *t = memalign(16, sizeof *t);
    if (!t)
        return ENOMEM;
    memset(t, 0, sizeof *t);
    t->func = func;
    t->arg = arg;
    if (!stack_size)
        stack_size = DEFAULT_STACK;
    if (!stack_addr) {
        stack_addr = t->own_stack = memalign(16, stack_size);
        if (!stack_addr) {
            free(t);
            return ENOMEM;
        }
    }
    if (!OSCreateThread((OSThread *)(void *)t->os, thread_entry, 1, (char *)t, (char *)stack_addr + stack_size,
                        (uint32_t)stack_size, PRIORITY, (uint8_t)(1u << OSGetCoreId()))) {
        free(t->own_stack);
        free(t);
        return EAGAIN;
    }
    OSResumeThread((OSThread *)(void *)t->os);
    *thread = t;
    return 0;
}

void *__syscall_thread_join(struct __pthread_t *thread) {
    int r;
    void *result;
    OSJoinThread((OSThread *)(void *)thread->os, &r);
    result = thread->result;
    free(thread->own_stack);
    free(thread);
    return result;
}

int __syscall_thread_detach(struct __pthread_t *thread) {
    (void)thread;
    return ENOSYS;
}

void __syscall_thread_exit(void *value) {
    ((struct __pthread_t *)(void *)OSGetCurrentThread())->result = value;
    OSExitThread(0);
}

struct __pthread_t *__syscall_thread_self(void) {
    return (struct __pthread_t *)(void *)OSGetCurrentThread();
}

int __syscall_nanosleep(const struct timespec *req, struct timespec *rem) {
    uint64_t ns = (uint64_t)req->tv_sec * 1000000000u + (uint64_t)req->tv_nsec;
    OSSleepTicks((int64_t)(ns / 1000000000u * TICKS_PER_SEC + ns % 1000000000u * TICKS_PER_SEC / 1000000000u));
    if (rem)
        rem->tv_sec = 0, rem->tv_nsec = 0;
    return 0;
}
