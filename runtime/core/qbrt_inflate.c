/*
 * qbrt_inflate.c - _INFLATE$.
 *
 * Behaviour pinned to func__inflate (internal/c/parts/data/compression.cpp
 * in QB64-PE, which calls miniz's uncompress and ignores its result):
 *   - with the expected size given and positive, the result is a string of
 *     exactly that size, NUL-filled past what was decoded; a stream that is
 *     longer is cut off, and a failure leaves what was decoded before it;
 *   - with the size given and zero or negative, the result is empty;
 *   - without a size, a 10 MB buffer is used, grown by 10 MB for as long as
 *     the stream does not fit; a stream that is completely decoded and
 *     verified gives its exact length, any failure gives the whole
 *     NUL-filled buffer with what was decoded at its start.
 * A stream is complete when its zlib header is valid (no preset dictionary,
 * a window of at most 32 KB), its last block ends and its Adler-32 matches;
 * bytes after the checksum are ignored.
 * Pinned by conformance/inflate_basic and inflate_corrupt.
 *
 * The decoder is an independent implementation of RFC 1950 and RFC 1951,
 * not taken from miniz. _DEFLATE$ is not here: its bytes are miniz's.
 */
#include "qbrt.h"

#include <stdlib.h>
#include <string.h>

#define INF_CHUNK ((size_t)10 * 1024 * 1024)
#define INF_MAXBITS 15

enum { INF_OK = 0, INF_FAIL = 1, INF_FULL = 2 };

typedef struct {
    const unsigned char *in;
    size_t inlen, inpos;
    uint32_t bitbuf;
    int bitcnt;
    unsigned char *out;
    size_t cap, olen;
} Inf;

typedef struct {
    uint16_t count[INF_MAXBITS + 1];
    uint16_t symbol[288];
} Huff;

static int inf_bits(Inf *s, int need, uint32_t *v) {
    while (s->bitcnt < need) {
        if (s->inpos >= s->inlen)
            return INF_FAIL;
        s->bitbuf |= (uint32_t)s->in[s->inpos++] << s->bitcnt;
        s->bitcnt += 8;
    }
    *v = s->bitbuf & ((1u << need) - 1u);
    s->bitbuf >>= need;
    s->bitcnt -= need;
    return INF_OK;
}

static int inf_put(Inf *s, unsigned char c) {
    if (s->olen >= s->cap)
        return INF_FULL;
    s->out[s->olen++] = c;
    return INF_OK;
}

static int huff_build(Huff *h, const uint16_t *len, int n) {
    uint16_t offs[INF_MAXBITS + 1];
    int left = 1;
    for (int i = 0; i <= INF_MAXBITS; i++)
        h->count[i] = 0;
    for (int i = 0; i < n; i++)
        h->count[len[i]]++;
    for (int i = 1; i <= INF_MAXBITS; i++) {
        left <<= 1;
        left -= h->count[i];
        if (left < 0)
            return 0; /* over-subscribed */
    }
    offs[1] = 0;
    for (int i = 1; i < INF_MAXBITS; i++)
        offs[i + 1] = (uint16_t)(offs[i] + h->count[i]);
    for (int i = 0; i < n; i++)
        if (len[i])
            h->symbol[offs[len[i]]++] = (uint16_t)i;
    return 1;
}

static int inf_decode(Inf *s, const Huff *h, int *sym) {
    int code = 0, first = 0, index = 0;
    for (int len = 1; len <= INF_MAXBITS; len++) {
        uint32_t b;
        if (inf_bits(s, 1, &b))
            return INF_FAIL;
        code |= (int)b;
        int count = h->count[len];
        if (code - count < first) {
            *sym = h->symbol[index + (code - first)];
            return INF_OK;
        }
        index += count;
        first += count;
        first <<= 1;
        code <<= 1;
    }
    return INF_FAIL;
}

static const uint16_t len_base[29] = {3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258};
static const uint16_t len_extra[29] = {0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0};
static const uint16_t dist_base[30] = {1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577};
static const uint16_t dist_extra[30] = {0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13};

static int inf_codes(Inf *s, const Huff *lit, const Huff *dist) {
    for (;;) {
        int sym, r;
        if ((r = inf_decode(s, lit, &sym)))
            return r;
        if (sym < 256) {
            if ((r = inf_put(s, (unsigned char)sym)))
                return r;
        } else if (sym == 256) {
            return INF_OK;
        } else {
            sym -= 257;
            if (sym >= 29)
                return INF_FAIL;
            uint32_t eb;
            if (inf_bits(s, len_extra[sym], &eb))
                return INF_FAIL;
            size_t len = (size_t)len_base[sym] + eb;
            int ds;
            if ((r = inf_decode(s, dist, &ds)))
                return r;
            if (ds >= 30)
                return INF_FAIL;
            if (inf_bits(s, dist_extra[ds], &eb))
                return INF_FAIL;
            size_t d = (size_t)dist_base[ds] + eb;
            if (d > s->olen)
                return INF_FAIL;
            for (size_t i = 0; i < len; i++) {
                if ((r = inf_put(s, s->out[s->olen - d])))
                    return r;
            }
        }
    }
}

static int inf_stored(Inf *s) {
    uint32_t v, nlen;
    s->bitbuf = 0;
    s->bitcnt = 0;
    if (s->inlen - s->inpos < 4)
        return INF_FAIL;
    v = s->in[s->inpos] | ((uint32_t)s->in[s->inpos + 1] << 8);
    nlen = s->in[s->inpos + 2] | ((uint32_t)s->in[s->inpos + 3] << 8);
    s->inpos += 4;
    if (v != (~nlen & 0xFFFFu))
        return INF_FAIL;
    for (uint32_t i = 0; i < v; i++) {
        if (s->inpos >= s->inlen)
            return INF_FAIL;
        int r = inf_put(s, s->in[s->inpos++]);
        if (r)
            return r;
    }
    return INF_OK;
}

static int inf_fixed(Inf *s) {
    Huff lit, dist;
    uint16_t len[288];
    int i;
    for (i = 0; i < 144; i++)
        len[i] = 8;
    for (; i < 256; i++)
        len[i] = 9;
    for (; i < 280; i++)
        len[i] = 7;
    for (; i < 288; i++)
        len[i] = 8;
    huff_build(&lit, len, 288);
    for (i = 0; i < 30; i++)
        len[i] = 5;
    huff_build(&dist, len, 30);
    return inf_codes(s, &lit, &dist);
}

static int inf_dynamic(Inf *s) {
    static const unsigned char order[19] = {16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15};
    uint16_t len[320];
    Huff lencode, lit, dist;
    uint32_t nlen, ndist, ncode, v;
    if (inf_bits(s, 5, &nlen) || inf_bits(s, 5, &ndist) || inf_bits(s, 4, &ncode))
        return INF_FAIL;
    nlen += 257;
    ndist += 1;
    ncode += 4;
    if (nlen > 286 || ndist > 30)
        return INF_FAIL;
    memset(len, 0, sizeof len);
    for (uint32_t i = 0; i < ncode; i++) {
        if (inf_bits(s, 3, &v))
            return INF_FAIL;
        len[order[i]] = (uint16_t)v;
    }
    if (!huff_build(&lencode, len, 19))
        return INF_FAIL;
    {
        int total = 0;
        for (int i = 1; i <= INF_MAXBITS; i++)
            total += lencode.count[i];
        if (total == 0)
            return INF_FAIL;
    }
    int idx = 0;
    while (idx < (int)(nlen + ndist)) {
        int sym;
        if (inf_decode(s, &lencode, &sym))
            return INF_FAIL;
        if (sym < 16) {
            len[idx++] = (uint16_t)sym;
        } else {
            uint16_t prev = 0;
            uint32_t rep;
            if (sym == 16) {
                if (idx == 0)
                    return INF_FAIL;
                prev = len[idx - 1];
                if (inf_bits(s, 2, &rep))
                    return INF_FAIL;
                rep += 3;
            } else if (sym == 17) {
                if (inf_bits(s, 3, &rep))
                    return INF_FAIL;
                rep += 3;
            } else {
                if (inf_bits(s, 7, &rep))
                    return INF_FAIL;
                rep += 11;
            }
            if (idx + (int)rep > (int)(nlen + ndist))
                return INF_FAIL;
            while (rep--)
                len[idx++] = prev;
        }
    }
    if (len[256] == 0)
        return INF_FAIL;
    if (!huff_build(&lit, len, (int)nlen))
        return INF_FAIL;
    if (!huff_build(&dist, len + nlen, (int)ndist))
        return INF_FAIL;
    return inf_codes(s, &lit, &dist);
}

static uint32_t inf_adler(const unsigned char *p, size_t n) {
    uint32_t a = 1, b = 0;
    while (n) {
        size_t k = n < 5552 ? n : 5552;
        n -= k;
        while (k--) {
            a += *p++;
            b += a;
        }
        a %= 65521u;
        b %= 65521u;
    }
    return (b << 16) | a;
}

/* INF_OK only for a complete stream with a matching checksum */
static int inf_run(Inf *s) {
    if (s->inlen < 2)
        return INF_FAIL;
    unsigned cmf = s->in[0], flg = s->in[1];
    if ((cmf * 256u + flg) % 31u || (flg & 32u) || (cmf & 15u) != 8u || (cmf >> 4) > 7u)
        return INF_FAIL;
    s->inpos = 2;
    for (;;) {
        uint32_t last, type;
        int r;
        if (inf_bits(s, 1, &last) || inf_bits(s, 2, &type))
            return INF_FAIL;
        if (type == 0)
            r = inf_stored(s);
        else if (type == 1)
            r = inf_fixed(s);
        else if (type == 2)
            r = inf_dynamic(s);
        else
            return INF_FAIL;
        if (r)
            return r;
        if (last)
            break;
    }
    s->bitbuf = 0;
    s->bitcnt = 0;
    if (s->inlen - s->inpos < 4)
        return INF_FAIL;
    const unsigned char *c = s->in + s->inpos;
    uint32_t want = ((uint32_t)c[0] << 24) | ((uint32_t)c[1] << 16) | ((uint32_t)c[2] << 8) | c[3];
    return inf_adler(s->out, s->olen) == want ? INF_OK : INF_FAIL;
}

qbrt_str *qbrt_inflate(qbrt_str *z, int64_t size, int32_t passed) {
    Inf s;
    memset(&s, 0, sizeof s);
    s.in = (const unsigned char *)z->chr;
    s.inlen = (size_t)z->len;
    if (passed) {
        if (size <= 0)
            return qbrt_str_lit("", 0);
        if (size > INT32_MAX) {
            qbrt_error(7);
            return qbrt_str_lit("", 0);
        }
        s.cap = (size_t)size;
        s.out = calloc(s.cap ? s.cap : 1, 1);
        if (!s.out) {
            qbrt_error(7);
            return qbrt_str_lit("", 0);
        }
        (void)inf_run(&s);
        qbrt_str *r = qbrt_space((int32_t)s.cap);
        memcpy(r->chr, s.out, s.cap);
        free(s.out);
        return r;
    }
    size_t cap = 0;
    for (;;) {
        cap += INF_CHUNK;
        if (cap > (size_t)INT32_MAX) {
            qbrt_error(7);
            return qbrt_str_lit("", 0);
        }
        free(s.out);
        memset(&s, 0, sizeof s);
        s.in = (const unsigned char *)z->chr;
        s.inlen = (size_t)z->len;
        s.cap = cap;
        s.out = calloc(cap, 1);
        if (!s.out) {
            qbrt_error(7);
            return qbrt_str_lit("", 0);
        }
        int r = inf_run(&s);
        if (r == INF_FULL)
            continue;
        qbrt_str *res = qbrt_space((int32_t)(r == INF_OK ? s.olen : cap));
        memcpy(res->chr, s.out, r == INF_OK ? s.olen : cap);
        free(s.out);
        return res;
    }
}
