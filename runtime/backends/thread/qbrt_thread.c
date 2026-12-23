/* The program-thread mechanism of host-driven execution (platform.h
 * section 9, docs/adr/1062-*.md) with POSIX threads: the program runs on a
 * thread of its own, in strict alternation with the host. `turn` says who
 * may run; each side hands it over under the mutex and waits for it back,
 * so exactly one side runs at a time and the mutex orders their memory.
 * The program ends from any depth by a longjmp to the base of its thread.
 * A host call (qbrt_plat_ctx_call) hands the turn to the host with work
 * attached: the host thread runs it inside qbrt_plat_ctx_resume and hands
 * the turn back, so the step goes on and strict alternation holds.
 *
 * Linked into every runtime archive; programs link -lpthread (make
 * print-libs). */
#define _XOPEN_SOURCE 700
#include "../../platform.h"

#include <pthread.h>
#include <setjmp.h>
#include <stdlib.h>

enum { TURN_HOST, TURN_PROGRAM };

static pthread_t thread;
static pthread_mutex_t mu = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t cv_host = PTHREAD_COND_INITIALIZER;
static pthread_cond_t cv_program = PTHREAD_COND_INITIALIZER;
static int turn = TURN_HOST;
static int ended, joined, created;
static void (*program_entry)(void);
static jmp_buf program_end;
static void (*call_fn)(void *); /* a host call waiting for the host thread */
static void *call_arg;

static void lock(void) {
    if (pthread_mutex_lock(&mu))
        abort();
}

static void unlock(void) {
    if (pthread_mutex_unlock(&mu))
        abort();
}

static void wait_for(int who, pthread_cond_t *cv) {
    while (turn != who)
        if (pthread_cond_wait(cv, &mu))
            abort();
}

static void hand_to(int who) {
    turn = who;
    if (pthread_cond_signal(who == TURN_HOST ? &cv_host : &cv_program))
        abort();
}

#ifdef __vita__
/* The program computes in the VFP's IEEE mode: flush-to-zero (FPSCR bit 24)
 * and default NaN (bit 25) off, rounding to nearest (bits 22-23). RetroArch's
 * cpu_features_get (libretro-common features_cpu.c, arm_enable_runfast_mode)
 * turns both on for the thread it runs on, and what a new thread starts with on
 * the Vita is not known (docs/adr/1430-*.md). */
static void ieee_fp_mode(void) {
    unsigned r;
    __asm__ volatile("vmrs %0, fpscr" : "=r"(r));
    r &= ~(1u << 25 | 1u << 24 | 3u << 22);
    __asm__ volatile("vmsr fpscr, %0" : : "r"(r));
}
#endif

static void *thread_main(void *arg) {
    (void)arg;
#ifdef __vita__
    ieee_fp_mode();
#endif
    lock();
    wait_for(TURN_PROGRAM, &cv_program);
    unlock();
    if (!setjmp(program_end))
        program_entry();
    lock();
    ended = 1;
    hand_to(TURN_HOST);
    unlock();
    return NULL;
}

int qbrt_plat_ctx_start(void (*entry)(void), size_t stack_bytes) {
    pthread_attr_t attr;
    int r;
    program_entry = entry;
    if (pthread_attr_init(&attr))
        return -1;
    r = pthread_attr_setstacksize(&attr, stack_bytes);
    if (!r)
        r = pthread_create(&thread, &attr, thread_main, NULL);
    pthread_attr_destroy(&attr);
    created = !r;
    return r ? (r > 0 ? -r : -1) : 0;
}

int qbrt_plat_ctx_resume(void) {
    int done;
    lock();
    if (!ended) {
        hand_to(TURN_PROGRAM);
        for (;;) {
            void (*fn)(void *);
            void *arg;
            wait_for(TURN_HOST, &cv_host);
            if (!call_fn)
                break;
            fn = call_fn;
            arg = call_arg;
            call_fn = NULL;
            unlock();
            fn(arg);
            lock();
            hand_to(TURN_PROGRAM);
        }
    }
    done = ended;
    unlock();
    return done;
}

void qbrt_plat_ctx_call(void (*fn)(void *), void *arg) {
    if (!created || !pthread_equal(pthread_self(), thread)) {
        fn(arg);
        return;
    }
    lock();
    call_fn = fn;
    call_arg = arg;
    hand_to(TURN_HOST);
    wait_for(TURN_PROGRAM, &cv_program);
    unlock();
}

void qbrt_plat_ctx_yield(void) {
    lock();
    hand_to(TURN_HOST);
    wait_for(TURN_PROGRAM, &cv_program);
    unlock();
}

void qbrt_plat_ctx_exit(void) {
    longjmp(program_end, 1);
}

void qbrt_plat_ctx_join(void) {
    if (joined)
        return;
    joined = 1;
    if (pthread_join(thread, NULL))
        abort();
}
