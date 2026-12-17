/* RND, RANDOMIZE and TIMER: ports of func_rnd() and sub_randomize() in
 * QB64-PE's internal/c/libqb.cpp and func_timer() in libqb/src/datetime.cpp
 * (QB64-PE 4.5.0; sequences pinned by conformance/rnd.bas). */
#include "qbrt.h"
#include "../platform.h"

#include <stdio.h>
#include <string.h>

static uint32_t rnd_seed = 327680;
static const uint32_t rnd_seed_first = 327680;

static uint32_t high_word(double seed) {
    uint64_t bits;
    memcpy(&bits, &seed, sizeof bits);
    return (uint32_t)(bits >> 32);
}

void qbrt_randomize(double seed, int32_t passed) {
    uint32_t m;
    if (qbrt_new_error)
        return;
    if (passed == 3) { /* USING */
        m = high_word(seed);
        m ^= m >> 16;
        rnd_seed = ((m & 0xffff) << 8) | (rnd_seed_first & 0xff);
        return;
    }
    if (passed == 1) {
        m = high_word(seed);
        m ^= m >> 16;
        rnd_seed = ((m & 0xffff) << 8) | (rnd_seed & 0xff);
        return;
    }
    /* RANDOMIZE without a seed prompts for one on stdin; not supported. */
    qbrt_error(5);
}

float qbrt_rnd(float n, int32_t passed) {
    if (qbrt_new_error)
        return 0;
    if (!passed)
        n = 1.0f;
    if (n != 0.0f) {
        if (n < 0.0f) {
            uint32_t m;
            memcpy(&m, &n, sizeof m);
            rnd_seed = (m & 0xFFFFFF) + ((m & 0xFF000000) >> 24);
        }
        rnd_seed = (rnd_seed * 16598013u + 12820163u) & 0xFFFFFF;
    }
    return (float)((double)rnd_seed / 0x1000000);
}

void qbrt_delay(double seconds) {
    if (qbrt_new_error)
        return;
    if (seconds < 0 || seconds > 2147483.647) {
        qbrt_error(5);
        return;
    }
    qbrt_wait_ns((uint64_t)(seconds * 1e9));
}

/* sub__limit (libqb/src/datetime.cpp), without the event polling: sleeps
 * of at most 9 ms until one frame period has passed since the previous
 * frame's start (conformance/limit_basic.bas, limit_errors.bas). libqb
 * marks "no call yet" with prev == 0, which its millisecond clock, started
 * at program start, can still read when the program's code runs (1 ms in
 * qb64pe 4.5.0, ADR-1319), so a _LIMIT in that millisecond is not counted;
 * here a flag says it, and pacing starts from the first call. */
void qbrt_limit(double fps) {
    static double prev;
    static int called;
    double ms, now, elapsed;
    if (qbrt_new_error)
        return;
    if (fps <= 0.0) {
        qbrt_error(5);
        return;
    }
    ms = 1000.0 / fps;
    if (ms > 60000.0) {
        qbrt_error(5);
        return;
    }
    for (;;) {
        now = (double)(qbrt_plat_time_ns() / 1000000u);
        if (!called || now < prev) {
            called = 1;
            prev = now;
            return;
        }
        elapsed = now - prev;
        if (elapsed == ms) {
            prev = prev + ms;
            return;
        }
        if (elapsed >= ms)
            break;
        int64_t wait = (int64_t)(ms - elapsed);
        if (!wait)
            wait = 1;
        qbrt_wait_ns((uint64_t)(wait >= 10 ? 9 : wait) * 1000000u);
    }
    if (elapsed <= ms + 32.0)
        prev = prev + ms;
    else
        prev = now;
}

/* sub_sleep (libqb.cpp), its non-Windows path: seconds arrives rounded to a
 * LONG (conformance/sleep_basic.bas). A count of 0 or less has no time
 * limit. Each turn reads the input events first, as libqb's evnt(0), and a
 * key pressed since the SLEEP began ends it (sleep_break; win_sleep_key). */
void qbrt_sleep(int32_t seconds, int32_t passed) {
    double prev, ms, now, elapsed;
    (void)passed;
    if (qbrt_new_error)
        return;
    qbrt_sleep_break_clear();
    prev = (double)(qbrt_plat_time_ns() / 1000000u);
    ms = 1000.0 * (double)seconds;
    for (;;) {
        if (qbrt_sleep_break())
            return;
        if (ms <= 0) {
            qbrt_wait_ns(9000000u);
            continue;
        }
        now = (double)(qbrt_plat_time_ns() / 1000000u);
        if (now < prev)
            return;
        elapsed = now - prev;
        if (elapsed >= ms)
            return;
        int64_t wait = (int64_t)(ms - elapsed);
        if (!wait)
            wait = 1;
        if (wait < 10) {
            qbrt_wait_ns((uint64_t)wait * 1000000u);
            return;
        }
        qbrt_wait_ns(9000000u);
    }
}

double qbrt_timer(double accuracy, int32_t passed) {
    if (qbrt_new_error)
        return 0;
    qbrt_yield(QBRT_YIELD_POLL);
    double result = (double)qbrt_plat_millis_since_midnight() / 1000;
    if (!passed) {
        accuracy = 18.2;
    } else {
        if (accuracy <= 0.0) {
            qbrt_error(5);
            return 0;
        }
        accuracy = 1.0 / accuracy;
    }
    result *= accuracy;
    result = (double)qbrt_qbr(result);
    result /= accuracy;
    if (!passed) {
        float f = (float)result;
        result = f;
    }
    return result;
}

qbrt_str *qbrt_date(void) {
    int y, mo, d, h, mi, sec;
    char buf[16];
    qbrt_plat_local_time(&y, &mo, &d, &h, &mi, &sec);
    int n = snprintf(buf, sizeof buf, "%02d-%02d-%04d", mo, d, y);
    return qbrt_str_lit(buf, n);
}

/* libqb's sub_date and sub_time (datetime.cpp) are stubs: the clock is never set, on
 * any target (conformance/clock_set.bas). */
void qbrt_date_set(qbrt_str *s) {
    (void)s;
}

void qbrt_time_set(qbrt_str *s) {
    (void)s;
}

qbrt_str *qbrt_time(void) {
    int y, mo, d, h, mi, sec;
    char buf[16];
    qbrt_plat_local_time(&y, &mo, &d, &h, &mi, &sec);
    int n = snprintf(buf, sizeof buf, "%02d:%02d:%02d", h, mi, sec);
    return qbrt_str_lit(buf, n);
}
