/*
 * Prints the platform properties this host has, one per line, for the
 * "' requires: NAME" header of a conformance case (scripts/conformance.sh,
 * docs/adr/1036-*.md). Compiled with the project CFLAGS.
 *
 *   x87-long-double  long double is the x87 80-bit extended type
 *   x86-default-nan  an invalid operation (inf - inf) gives a NaN with the
 *                    sign bit set, as SSE does
 *   glibc-libm       the C library is glibc, whose libm results qb64pe's
 *                    blessed output comes from
 */
#include <float.h>
#include <math.h>
#include <stdio.h>

int main(void) {
    volatile double inf = HUGE_VAL;
    double nan_value = inf - inf;
#if LDBL_MANT_DIG == 64
    puts("x87-long-double");
#endif
    if (signbit(nan_value))
        puts("x86-default-nan");
#ifdef __GLIBC__
    puts("glibc-libm");
#endif
    return 0;
}
