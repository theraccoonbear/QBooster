/* The program-thread mechanism of host-driven execution (platform.h
 * section 9, docs/adr/1062-*.md) with POSIX threads: the program runs on a
 * thread of its own, in strict alternation with the host. `turn` says who
 * may run; each side hands it over under the mutex and waits for it back,
 * so exactly one side runs at a time and the mutex orders their memory.
 * The program ends from any depth by a longjmp to the base of its thread.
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
static int ended, joined;
static void (*program_entry)(void);
static jmp_buf program_end;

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

static void *thread_main(void *arg) {
    (void)arg;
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
    r = pthread_attr_setstacksize(&attr, stack_bytes) || pthread_create(&thread, &attr, thread_main, NULL);
    pthread_attr_destroy(&attr);
    return r ? -1 : 0;
}

int qbrt_plat_ctx_resume(void) {
    int done;
    lock();
    if (!ended) {
        hand_to(TURN_PROGRAM);
        wait_for(TURN_HOST, &cv_host);
    }
    done = ended;
    unlock();
    return done;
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
