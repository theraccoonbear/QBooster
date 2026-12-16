/* The digits of a number read from text (libqb's n_digit/n_exp/n_neg/n_hex
 * globals) and its conversions, shared by READ (qbrt_data.c) and INPUT #
 * (qbrt_file.c). Internal to the runtime. */
#ifndef QBRT_NUMBER_H
#define QBRT_NUMBER_H

#include <stdint.h>

typedef struct {
    int ndigits;
    uint8_t digit[256];
    int64_t exp;  /* 0: one digit in front of the decimal point */
    int neg;
    int radix;    /* 0 decimal, 1 hex, 2 octal, 3 binary: digits are as written */
} Number;

/* n_float(), n_int64() and n_uint64(): 0 when the value does not fit. */
int qbrt_num_to_float(const Number *n, long double *out);
int qbrt_num_to_int64(const Number *n, int64_t *out);
int qbrt_num_to_uint64(const Number *n, uint64_t *out);

#endif
