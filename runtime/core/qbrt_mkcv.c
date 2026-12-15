/* MKI$/MKL$/MKS$/MKD$ and CVI/CVL/CVS/CVD: values as little-endian bytes. */
#include "qbrt.h"

#include <string.h>

static qbrt_str *pack(uint64_t bits, int32_t width) {
    char b[8];
    for (int32_t i = 0; i < width; i++)
        b[i] = (char)(bits >> (8 * i));
    return qbrt_str_lit(b, width);
}

static uint64_t unpack(qbrt_str *s, int32_t width) {
    if (s->len < width) {
        qbrt_error(5); /* illegal function call (conformance/pending/cv_short) */
        return 0;
    }
    uint64_t bits = 0;
    for (int32_t i = 0; i < width; i++)
        bits |= (uint64_t)(unsigned char)s->chr[i] << (8 * i);
    return bits;
}

qbrt_str *qbrt_mki(int16_t v) { return pack((uint16_t)v, 2); }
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
