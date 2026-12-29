/*
 * Prints the platform properties this host has, one per line, for the
 * "' requires: NAME" header of a conformance case (scripts/conformance.sh,
 * docs/adr/1036-*.md). Compiled with the project CFLAGS, and under make
 * TARGET=wasm with emcc and run with node, so it reports wasm's properties.
 *
 *   x87-long-double  long double is the x87 80-bit extended type
 *   x86-default-nan  an invalid operation (inf - inf) gives a NaN with the
 *                    sign bit set, as SSE does
 *   glibc-libm       the C library is glibc, whose libm results qb64pe's
 *                    blessed output comes from
 *   fine-sleep       a sleep of a few milliseconds returns close to the time
 *                    asked for, as on Linux; on the macos-latest runner a
 *                    9 ms sleep took 25 to 55 ms on average (#209)
 *   posix-paths      an absolute path starts at the root "/" and an
 *                    executable's name has no suffix (COMMAND$(0)); on
 *                    Windows paths start at a drive ("D:/") and executables
 *                    end in .exe (docs/adr/1344-*.md); the Vita's paths
 *                    are "drive:/path" too (docs/adr/1430-*.md)
 *   shell            SHELL runs commands through a POSIX shell; a target
 *                    without one (wasm32, docs/adr/1343-*.md; the Vita,
 *                    docs/adr/1430-*.md; the Switch's newlib, TARGET=switch-linux,
 *                    docs/adr/1414-*.md; the Wii U, docs/adr/1431-*.md) gives -1, and on Windows system()
 *                    runs them through cmd.exe (docs/adr/1344-*.md)
 *   console-input   the console reads the process's standard input (INPUT and
 *                    LINE INPUT in a console program, ADR-1290); a page has
 *                    lines typed into it instead (ADR-1830), a libretro core
 *                    has no console input, and under wasm32 the line read
 *                    gives the end of input at once (ADR-1223)
 *   posix-files      the C library's paths and file calls are POSIX ones:
 *                    absolute paths start with "/", rename does not replace
 *                    a directory, rmdir(".") is refused, and a directory
 *                    cannot be opened for writing. vitasdk's newlib
 *                    (TARGET=vita-linux, docs/adr/1430-*.md) has none of
 *                    these: its paths are "drive:/path", rename first removes
 *                    an empty directory or a file in the way, "." resolves to
 *                    the current directory's full path, and open of a
 *                    directory opens it as one (libc/sys/vita fs.c and
 *                    syscalls.c). Windows has none of them either: its
 *                    paths start at a drive (docs/adr/1344-*.md)
 *   plain-colons     a colon in a file name is an ordinary character, so
 *                    "C:/x" is the relative path "C:" then "x", as on Linux.
 *                    libsysbase (the Switch's and the Wii U's newlib) reads
 *                    "name:" as a device prefix, and the Vita and Windows
 *                    have drives; there such a name fails with an error
 *                    (docs/adr/1573-*.md)
 *   rename-slash     rename() of a file with a slash after a name fails as
 *                    Linux's does: ENOENT when the folder of the new name is
 *                    missing, else ENOTDIR. macOS (the sdl2-macos jobs)
 *                    gives ENOENT for a slash after a new name that is not
 *                    there, and ENOTDIR for one after the old name whatever
 *                    the new name is
 *
 * wasm32 has none of the first three: long double is IEEE binary128
 * (soft-float), the C library is musl, and the sign of a NaN an operation
 * gives is non-deterministic in the WebAssembly spec (Numerics, NaN
 * propagation): V8 on x86-64 gives the sign bit set at run time, but clang
 * folds inf - inf with a known operand to a positive NaN at -O2, so generated
 * code sees either. It has fine-sleep under node: without pthreads,
 * Emscripten's nanosleep waits in a loop on the clock
 * (emscripten_thread_sleep in system/lib/pthread/library_pthread_stub.c).
 */
#include <float.h>
#include <math.h>
#include <stdio.h>

int main(void) {
    volatile double inf = HUGE_VAL;
    double a = inf, b = inf; /* two sequenced reads: clang warns about inf - inf */
    double nan_value = a - b;
#if LDBL_MANT_DIG == 64
    puts("x87-long-double");
#endif
#ifndef __wasm__
    if (signbit(nan_value))
        puts("x86-default-nan");
#else
    (void)nan_value;
#endif
#ifdef __GLIBC__
    puts("glibc-libm");
#endif
#if defined(__linux__) || defined(__EMSCRIPTEN__)
    puts("fine-sleep");
#endif
#if !defined(_WIN32) && !defined(__vita__)
    puts("posix-paths");
#endif
#if !defined(__EMSCRIPTEN__) && !defined(__vita__) && !defined(__SWITCH__) && !defined(__WIIU__) && !defined(_WIN32)
    puts("shell");
#endif
#ifndef __EMSCRIPTEN__
    puts("console-input");
#endif
#if !defined(__vita__) && !defined(_WIN32)
    puts("posix-files");
#endif
#if !defined(__vita__) && !defined(_WIN32) && !defined(__SWITCH__) && !defined(__WIIU__)
    puts("plain-colons");
#endif
#if !defined(__vita__) && !defined(_WIN32) && !defined(__APPLE__)
    puts("rename-slash");
#endif
    return 0;
}
