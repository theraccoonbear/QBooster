/*
 * _BASE64ENCODE$, _BASE64DECODE$, _CRC32, _ADLER32, _MD5$, _ENCODEURL$ and
 * _DECODEURL$.
 *
 * The behaviour follows QB64-PE 4.5.0's func__base64encode and
 * func__base64decode (internal/c/parts/data/encoding.cpp, which uses
 * modp_b64 with ModpDecodePolicy::kStrict), func__crc32 and func__adler32
 * (parts/data/compression.cpp, which uses miniz's mz_crc32 and mz_adler32)
 * and func__md5 (parts/video/font/hashing.cpp, which uses FreeType's md5.c;
 * the result as upper-case hex). The Base64, CRC-32, Adler-32 and MD5 code
 * here is an independent implementation of those standard algorithms, not
 * taken from modp_b64, miniz or FreeType.
 *
 * qbrt_encodeurl and qbrt_decodeurl are ports of the BASIC FUNCTIONs
 * _IKW_EncodeURL$ and _IKW_DecodeURL$ of QB64-PE's
 * internal/support/include/afterlastline.bm.
 * Pinned by conformance/str_base64, str_hash and str_url.
 *
 * Original code (the URL functions): Copyright 2022-2024 QB64 Phoenix
 * Edition Team. MIT License (see qbrt_numfmt.c for the full notice).
 */
#include "qbrt.h"

#include <string.h>

static const char b64_chars[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";

qbrt_str *qbrt_base64encode(qbrt_str *s) {
    int32_t n = s->len;
    qbrt_str *r = qbrt_space((n + 2) / 3 * 4);
    const unsigned char *p = (const unsigned char *)s->chr;
    char *o = r->chr;
    int32_t i = 0;
    for (; i + 2 < n; i += 3) {
        *o++ = b64_chars[p[i] >> 2];
        *o++ = b64_chars[((p[i] & 3) << 4) | (p[i + 1] >> 4)];
        *o++ = b64_chars[((p[i + 1] & 15) << 2) | (p[i + 2] >> 6)];
        *o++ = b64_chars[p[i + 2] & 63];
    }
    if (n - i == 1) {
        *o++ = b64_chars[p[i] >> 2];
        *o++ = b64_chars[(p[i] & 3) << 4];
        *o++ = '=';
        *o++ = '=';
    } else if (n - i == 2) {
        *o++ = b64_chars[p[i] >> 2];
        *o++ = b64_chars[((p[i] & 3) << 4) | (p[i + 1] >> 4)];
        *o++ = b64_chars[(p[i + 1] & 15) << 2];
        *o++ = '=';
    }
    return r;
}

static int b64_value(unsigned char c) {
    const char *f = c ? strchr(b64_chars, c) : NULL;
    return f ? (int)(f - b64_chars) : -1;
}

/* modp_b64_decode, strict: the length a multiple of 4, one or two '=' at the
 * end only, every other character from the alphabet; anything else gives an
 * empty string. Bits past the last whole byte are ignored. */
qbrt_str *qbrt_base64decode(qbrt_str *s) {
    int32_t len = s->len;
    const unsigned char *p = (const unsigned char *)s->chr;
    if (len == 0 || len % 4 != 0)
        return qbrt_str_lit("", 0);
    if (p[len - 1] == '=') {
        len--;
        if (p[len - 1] == '=')
            len--;
    }
    if (len % 4 == 1)
        return qbrt_str_lit("", 0);
    int32_t out = len / 4 * 3 + (len % 4) * 6 / 8;
    qbrt_str *r = qbrt_space(out);
    unsigned char *o = (unsigned char *)r->chr;
    for (int32_t i = 0; i < len; i += 4) {
        int32_t k = len - i < 4 ? len - i : 4;
        uint32_t x = 0;
        for (int32_t j = 0; j < 4; j++) {
            int v = j < k ? b64_value(p[i + j]) : 0;
            if (v < 0)
                return qbrt_str_lit("", 0);
            x = (x << 6) | (uint32_t)v;
        }
        *o++ = (unsigned char)(x >> 16);
        if (k > 2)
            *o++ = (unsigned char)(x >> 8);
        if (k > 3)
            *o++ = (unsigned char)x;
    }
    return r;
}

uint32_t qbrt_crc32(qbrt_str *s) {
    uint32_t c = 0xFFFFFFFFu;
    for (int32_t i = 0; i < s->len; i++) {
        c ^= (unsigned char)s->chr[i];
        for (int k = 0; k < 8; k++)
            c = (c >> 1) ^ (0xEDB88320u & (0u - (c & 1u)));
    }
    return ~c;
}

uint32_t qbrt_adler32(qbrt_str *s) {
    uint32_t a = 1, b = 0;
    for (int32_t i = 0; i < s->len; i++) {
        a = (a + (unsigned char)s->chr[i]) % 65521u;
        b = (b + a) % 65521u;
    }
    return (b << 16) | a;
}

/* MD5 (RFC 1321) */
static uint32_t md5_rol(uint32_t x, int c) {
    return (x << c) | (x >> (32 - c));
}

static void md5_block(uint32_t h[4], const unsigned char *blk) {
    static const uint32_t K[64] = {
        0xd76aa478, 0xe8c7b756, 0x242070db, 0xc1bdceee, 0xf57c0faf, 0x4787c62a, 0xa8304613, 0xfd469501,
        0x698098d8, 0x8b44f7af, 0xffff5bb1, 0x895cd7be, 0x6b901122, 0xfd987193, 0xa679438e, 0x49b40821,
        0xf61e2562, 0xc040b340, 0x265e5a51, 0xe9b6c7aa, 0xd62f105d, 0x02441453, 0xd8a1e681, 0xe7d3fbc8,
        0x21e1cde6, 0xc33707d6, 0xf4d50d87, 0x455a14ed, 0xa9e3e905, 0xfcefa3f8, 0x676f02d9, 0x8d2a4c8a,
        0xfffa3942, 0x8771f681, 0x6d9d6122, 0xfde5380c, 0xa4beea44, 0x4bdecfa9, 0xf6bb4b60, 0xbebfbc70,
        0x289b7ec6, 0xeaa127fa, 0xd4ef3085, 0x04881d05, 0xd9d4d039, 0xe6db99e5, 0x1fa27cf8, 0xc4ac5665,
        0xf4292244, 0x432aff97, 0xab9423a7, 0xfc93a039, 0x655b59c3, 0x8f0ccc92, 0xffeff47d, 0x85845dd1,
        0x6fa87e4f, 0xfe2ce6e0, 0xa3014314, 0x4e0811a1, 0xf7537e82, 0xbd3af235, 0x2ad7d2bb, 0xeb86d391};
    static const int R[64] = {7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22,
                              5, 9,  14, 20, 5, 9,  14, 20, 5, 9,  14, 20, 5, 9,  14, 20,
                              4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23,
                              6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21};
    uint32_t w[16];
    for (int i = 0; i < 16; i++)
        w[i] = (uint32_t)blk[i * 4] | (uint32_t)blk[i * 4 + 1] << 8 | (uint32_t)blk[i * 4 + 2] << 16 |
               (uint32_t)blk[i * 4 + 3] << 24;
    uint32_t a = h[0], b = h[1], c = h[2], d = h[3];
    for (int i = 0; i < 64; i++) {
        uint32_t f;
        int g;
        if (i < 16) {
            f = (b & c) | (~b & d);
            g = i;
        } else if (i < 32) {
            f = (d & b) | (~d & c);
            g = (5 * i + 1) % 16;
        } else if (i < 48) {
            f = b ^ c ^ d;
            g = (3 * i + 5) % 16;
        } else {
            f = c ^ (b | ~d);
            g = (7 * i) % 16;
        }
        uint32_t t = d;
        d = c;
        c = b;
        b = b + md5_rol(a + f + K[i] + w[g], R[i]);
        a = t;
    }
    h[0] += a;
    h[1] += b;
    h[2] += c;
    h[3] += d;
}

qbrt_str *qbrt_md5(qbrt_str *s) {
    static const char hexd[] = "0123456789ABCDEF";
    uint32_t h[4] = {0x67452301, 0xefcdab89, 0x98badcfe, 0x10325476};
    const unsigned char *p = (const unsigned char *)s->chr;
    uint64_t n = (uint64_t)s->len;
    uint64_t i = 0;
    unsigned char tail[128];
    for (; i + 64 <= n; i += 64)
        md5_block(h, p + i);
    size_t rest = (size_t)(n - i);
    memset(tail, 0, sizeof tail);
    if (rest)
        memcpy(tail, p + i, rest);
    tail[rest] = 0x80;
    size_t tl = rest + 1 + 8 <= 64 ? 64 : 128;
    uint64_t bits = n * 8;
    for (int k = 0; k < 8; k++)
        tail[tl - 8 + k] = (unsigned char)(bits >> (8 * k));
    md5_block(h, tail);
    if (tl == 128)
        md5_block(h, tail + 64);
    qbrt_str *r = qbrt_space(32);
    for (int k = 0; k < 16; k++) {
        unsigned char byte = (unsigned char)(h[k / 4] >> (8 * (k % 4)));
        r->chr[k * 2] = hexd[byte >> 4];
        r->chr[k * 2 + 1] = hexd[byte & 15];
    }
    return r;
}

/* _IKW_EncodeURL$: unreserved characters as they are; # / : ? @ [ ] only
 * before the query, which ? starts; = once in each query key, & once in each
 * query value; every other byte %XX in upper-case hex */
qbrt_str *qbrt_encodeurl(qbrt_str *s) {
    static const char hexd[] = "0123456789ABCDEF";
    qbrt_str *r = qbrt_space(s->len * 3);
    int32_t o = 0;
    int in_query = 0, is_key = 0;
    for (int32_t i = 0; i < s->len; i++) {
        int a = (unsigned char)s->chr[i], valid = 0;
        if (a == '-' || a == '.' || a == '_' || a == '~' || (a >= '0' && a <= '9') || (a >= 'A' && a <= 'Z') ||
            (a >= 'a' && a <= 'z')) {
            valid = 1;
        } else if (a == '#' || a == '/' || a == ':' || a == '?' || a == '@' || a == '[' || a == ']') {
            if (!in_query) {
                valid = 1;
                if (a == '?')
                    in_query = is_key = 1;
            }
        } else if (a == '=') {
            if (in_query && is_key) {
                valid = 1;
                is_key = 0;
            }
        } else if (a == '&') {
            if (in_query && !is_key) {
                valid = 1;
                is_key = 1;
            }
        }
        if (valid) {
            r->chr[o++] = (char)a;
        } else {
            r->chr[o++] = '%';
            r->chr[o++] = hexd[a >> 4];
            r->chr[o++] = hexd[a & 15];
        }
    }
    r->len = o;
    return r;
}

/* _IKW_DecodeURL$: % takes the next two characters (fewer at the end) as
 * VAL("&H" + MID$(url$, p + 1, 2)) AND &HFF and skips them */
qbrt_str *qbrt_decodeurl(qbrt_str *s) {
    qbrt_str *r = qbrt_space(s->len);
    int32_t o = 0;
    for (int32_t i = 0; i < s->len; i++) {
        unsigned char a = (unsigned char)s->chr[i];
        if (a != '%') {
            r->chr[o++] = (char)a;
            continue;
        }
        char h[4] = {'&', 'H', 0, 0};
        int32_t k = 0;
        while (k < 2 && i + 1 + k < s->len) {
            h[2 + k] = s->chr[i + 1 + k];
            k++;
        }
        qbrt_str hs = {.chr = h, .len = 2 + k, .cap = 4};
        r->chr[o++] = (char)(qbrt_qbr(qbrt_val(&hs)) & 0xFF);
        i += 2;
    }
    r->len = o;
    return r;
}
