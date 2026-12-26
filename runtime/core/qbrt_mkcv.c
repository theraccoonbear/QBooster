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

qbrt_str *qbrt_mkb(int8_t v) { return pack((uint8_t)v, 1); }
qbrt_str *qbrt_mkub(uint8_t v) { return pack(v, 1); }
qbrt_str *qbrt_mkui(uint16_t v) { return pack(v, 2); }
qbrt_str *qbrt_mkul(uint32_t v) { return pack(v, 4); }
qbrt_str *qbrt_mkui64(uint64_t v) { return pack(v, 8); }
qbrt_str *qbrt_mko(int64_t v) { return pack((uint64_t)v, 8); }
qbrt_str *qbrt_mkuo(uint64_t v) { return pack(v, 8); }

/* bit2string and string2bit of a width of 1 */
qbrt_str *qbrt_mkbit(int64_t v) { return pack((uint64_t)v & 1, 1); }
qbrt_str *qbrt_mkubit(uint64_t v) { return pack(v & 1, 1); }

int8_t qbrt_cvb(qbrt_str *s) { return (int8_t)(uint8_t)unpack(s, 1); }
uint8_t qbrt_cvub(qbrt_str *s) { return (uint8_t)unpack(s, 1); }
uint16_t qbrt_cvui(qbrt_str *s) { return (uint16_t)unpack(s, 2); }
uint32_t qbrt_cvul(qbrt_str *s) { return (uint32_t)unpack(s, 4); }
uint64_t qbrt_cvui64(qbrt_str *s) { return unpack(s, 8); }
int64_t qbrt_cvo(qbrt_str *s) { return (int64_t)unpack(s, 8); }
uint64_t qbrt_cvuo(qbrt_str *s) { return unpack(s, 8); }

uint64_t qbrt_cvubit(qbrt_str *s) { return unpack(s, 1) & 1; }
int64_t qbrt_cvbit(qbrt_str *s) { return -(int64_t)(unpack(s, 1) & 1); }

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

/* Microsoft Binary Format: MKSMBF$, MKDMBF$, CVSMBF, CVDMBF. Ports of libqb/src/qbs_mk_cv.cpp's
 * _fmsbintoieee, _fieeetomsbin, _dmsbintoieee and _dieeetomsbin, on the little-endian byte
 * images of the numbers (so the result does not depend on the host's byte order). A
 * conversion that overflows (returns 1 there) is error 5; MKSMBF$ and MKDMBF$ then give "". */
static int mbf_s_to_ieee(const unsigned char *msbin, unsigned char *ieee) {
    unsigned char sign = msbin[2] & 0x80;
    memset(ieee, 0, 4);
    if (msbin[3] == 0)
        return 0;
    ieee[3] |= sign;
    unsigned char ieee_exp = (unsigned char)(msbin[3] - 2);
    ieee[3] |= (unsigned char)(ieee_exp >> 1);
    ieee[2] |= (unsigned char)(ieee_exp << 7);
    ieee[2] |= msbin[2] & 0x7f;
    ieee[1] = msbin[1];
    ieee[0] = msbin[0];
    return 0;
}

static int mbf_s_from_ieee(const unsigned char *ieee, unsigned char *msbin) {
    unsigned char sign = ieee[3] & 0x80;
    unsigned char msbin_exp = 0;
    msbin_exp |= (unsigned char)(ieee[3] << 1);
    msbin_exp |= (unsigned char)(ieee[2] >> 7);
    if (msbin_exp == 0xfe)
        return 1;
    msbin_exp = (unsigned char)(msbin_exp + 2);
    memset(msbin, 0, 4);
    msbin[3] = msbin_exp;
    msbin[2] |= sign;
    msbin[2] |= ieee[2] & 0x7f;
    msbin[1] = ieee[1];
    msbin[0] = ieee[0];
    return 0;
}

static int mbf_d_to_ieee(const unsigned char *src, unsigned char *ieee) {
    unsigned char msbin[8];
    memcpy(msbin, src, 8);
    unsigned char sign = msbin[6] & 0x80;
    memset(ieee, 0, 8);
    if (msbin[7] == 0)
        return 0;
    ieee[7] |= sign;
    uint32_t ieee_exp = (uint32_t)msbin[7] - 128u - 1u + 1023u;
    ieee[7] |= (unsigned char)(ieee_exp >> 4);
    ieee[6] |= (unsigned char)(ieee_exp << 4);
    for (int i = 6; i > 0; i--) {
        msbin[i] = (unsigned char)(msbin[i] << 1);
        msbin[i] |= (unsigned char)(msbin[i - 1] >> 7);
    }
    msbin[0] = (unsigned char)(msbin[0] << 1);
    for (int i = 6; i > 0; i--) {
        ieee[i] |= (unsigned char)(msbin[i] >> 4);
        ieee[i - 1] |= (unsigned char)(msbin[i] << 4);
    }
    ieee[0] |= (unsigned char)(msbin[0] >> 4);
    return (msbin[0] & 0x0f) ? 1 : 0;
}

static int mbf_d_from_ieee(const unsigned char *src, unsigned char *msbin) {
    unsigned char ieee[8];
    unsigned char any_on = 0;
    memcpy(ieee, src, 8);
    memset(msbin, 0, 8);
    for (int i = 0; i < 8; i++)
        any_on |= ieee[i];
    if (!any_on)
        return 0;
    unsigned char sign = ieee[7] & 0x80;
    msbin[6] |= sign;
    uint32_t msbin_exp = (uint32_t)(ieee[7] & 0x7f) << 4;
    msbin_exp += ieee[6] >> 4;
    msbin_exp = msbin_exp - 0x3ffu + 0x80u + 1u;
    if ((msbin_exp & 0xff00u) != 0)
        return 1;
    msbin[7] = (unsigned char)msbin_exp;
    ieee[6] &= 0x0f;
    for (int i = 6; i > 0; i--) {
        msbin[i] |= (unsigned char)(ieee[i] << 3);
        msbin[i] |= (unsigned char)(ieee[i - 1] >> 5);
    }
    msbin[0] |= (unsigned char)(ieee[0] << 3);
    return 0;
}

qbrt_str *qbrt_mksmbf(float v) {
    uint32_t u;
    unsigned char in[4], out[4];
    memcpy(&u, &v, sizeof u);
    for (int i = 0; i < 4; i++)
        in[i] = (unsigned char)(u >> (8 * i));
    if (mbf_s_from_ieee(in, out)) {
        qbrt_error(5);
        return qbrt_str_lit("", 0);
    }
    return qbrt_str_lit((const char *)out, 4);
}

qbrt_str *qbrt_mkdmbf(double v) {
    uint64_t u;
    unsigned char in[8], out[8];
    memcpy(&u, &v, sizeof u);
    for (int i = 0; i < 8; i++)
        in[i] = (unsigned char)(u >> (8 * i));
    if (mbf_d_from_ieee(in, out)) {
        qbrt_error(5);
        return qbrt_str_lit("", 0);
    }
    return qbrt_str_lit((const char *)out, 8);
}

float qbrt_cvsmbf(qbrt_str *s) {
    unsigned char out[4];
    if (s->len < 4) {
        qbrt_error(5);
        return 0;
    }
    if (mbf_s_to_ieee((const unsigned char *)s->chr, out)) {
        qbrt_error(5);
        return 0;
    }
    uint32_t u = 0;
    for (int i = 0; i < 4; i++)
        u |= (uint32_t)out[i] << (8 * i);
    float v;
    memcpy(&v, &u, sizeof v);
    return v;
}

double qbrt_cvdmbf(qbrt_str *s) {
    unsigned char out[8];
    if (s->len < 8) {
        qbrt_error(5);
        return 0;
    }
    if (mbf_d_to_ieee((const unsigned char *)s->chr, out)) {
        qbrt_error(5);
        return 0;
    }
    uint64_t u = 0;
    for (int i = 0; i < 8; i++)
        u |= (uint64_t)out[i] << (8 * i);
    double v;
    memcpy(&v, &u, sizeof v);
    return v;
}
