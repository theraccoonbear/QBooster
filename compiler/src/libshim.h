/* libshim.h - the C libraries a DECLARE LIBRARY block may name.
 *
 * qbooster does not compile the C header qb64pe would include; each library
 * it accepts is a runtime shim (runtime/lib/qbrt_lib.c) with one function per
 * C name, named by the runtime prefix, "lib_" and the C name. */
#ifndef QBOOSTER_LIBSHIM_H
#define QBOOSTER_LIBSHIM_H

#include "ast.h"

/* A fatal diagnostic at line unless the runtime has a shim of lib. */
void libshim_check_library(const char *lib, int line);

/* The declarations of an unnamed DECLARE LIBRARY block, in order (ADR-1592):
 * marks each as unnamed, and is fatal unless every one is on the allowlist
 * (getpid, set_foreground_window, logical_drives): at line, the ADR-1317
 * message, when none is; at the first one that is not, when some are. */
void libshim_unnamed_check(Proc **procs, int n, int line);

/* Checks a SUB or FUNCTION declared in DECLARE LIBRARY "lib" against the
 * runtime's shim of that library (a fatal diagnostic if the library, the C
 * name or the parameters do not match) and sets pr->lib_rt. */
void libshim_resolve(Proc *pr, int line);

#endif
