/* MKI$/MKL$/MKS$/MKD$ and CVI/CVL/CVS/CVD: values as little-endian bytes. */
#include "qbrt.h"

#include <float.h>
#include <string.h>

void qbrt_le_copy(void *dst, const void *src, int64_t n, int32_t w) {
    if (!QBRT_BIG_ENDIAN || w <= 1) {
        memmove(dst, src, (size_t)n);
        return;
    }
    unsigned char *d = dst;
    const unsigned char *s = src;
    for (int64_t i = 0; i + w <= n; i += w) {
        for (int32_t k = 0; k < w / 2; k++) {
            unsigned char t = s[i + k];
            d[i + k] = s[i + w - 1 - k];
            d[i + w - 1 - k] = t;
        }
        if (w & 1)
            d[i + w / 2] = s[i + w / 2];
    }
}

static qbrt_str *pack(uint64_t bits, int32_t width) {
    char b[8];
    for (int32_t i = 0; i < width; i++)
        b[i] = (char)(bits >> (8 * i));
    return qbrt_str_lit(b, width);
}

static uint64_t unpack(qbrt_str *s, int32_t width) {
    if (s->len < width) {
        qbrt_error(5); /* illegal function call (conformance/cv_short) */
        return 0;
    }
    uint64_t bits = 0;
    for (int32_t i = 0; i < width; i++)
        bits |= (uint64_t)(unsigned char)s->chr[i] << (8 * i);
    return bits;
}

/* int32_t so that a LONG argument wraps to 16 bits here (MKI$(70000)) */
qbrt_str *qbrt_mki(int32_t v) { return pack((uint16_t)v, 2); }
qbrt_str *qbrt_mkl(int32_t v) { return pack((uint32_t)v, 4); }

qbrt_str *qbrt_mks(float v) {
    uint32_t u;
    memcpy(&u, &v, sizeof u);
    return pack(u, 4);
}

qbrt_str *qbrt_mkd(double v) {
    uint64_t u;
    memcpy(&u, &v, sizeof u);
    return pack(u, 8);
}

qbrt_str *qbrt_mki64(int64_t v) { return pack((uint64_t)v, 8); }

/* _FLOAT: 32 bytes, the long double's bytes first, the rest zero (f2string) */
qbrt_str *qbrt_mkf(long double v) {
    char b[32];
    memset(b, 0, sizeof b);
#if LDBL_MANT_DIG == 64
    memcpy(b, &v, 10); /* x87 extended: the padding after its 10 bytes is not written */
#else
    memcpy(b, &v, sizeof v < sizeof b ? sizeof v : sizeof b);
#endif
    return qbrt_str_lit(b, 32);
}

int64_t qbrt_cvi64(qbrt_str *s) { return (int64_t)unpack(s, 8); }

long double qbrt_cvf(qbrt_str *s) {
    if (s->len < 32) {
        qbrt_error(5);
        return 0;
    }
    long double v;
    memcpy(&v, s->chr, sizeof v);
    return v;
}

int16_t qbrt_cvi(qbrt_str *s) { return (int16_t)(uint16_t)unpack(s, 2); }
int32_t qbrt_cvl(qbrt_str *s) { return (int32_t)(uint32_t)unpack(s, 4); }

float qbrt_cvs(qbrt_str *s) {
    uint32_t u = (uint32_t)unpack(s, 4);
    float v;
    memcpy(&v, &u, sizeof v);
    return v;
}

double qbrt_cvd(qbrt_str *s) {
    uint64_t u = unpack(s, 8);
    double v;
    memcpy(&v, &u, sizeof v);
    return v;
}
