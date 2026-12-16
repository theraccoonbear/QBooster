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
    qbrt_plat_sleep_ns((uint64_t)(seconds * 1e9));
}

double qbrt_timer(double accuracy, int32_t passed) {
    if (qbrt_new_error)
        return 0;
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

qbrt_str *qbrt_time(void) {
    int y, mo, d, h, mi, sec;
    char buf[16];
    qbrt_plat_local_time(&y, &mo, &d, &h, &mi, &sec);
    int n = snprintf(buf, sizeof buf, "%02d:%02d:%02d", h, mi, sec);
    return qbrt_str_lit(buf, n);
}
