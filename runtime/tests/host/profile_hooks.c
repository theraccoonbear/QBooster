/* No-op function-entry hooks for the straight-through build of
 * scripts/host-test.sh --sdl2, whose runtime has sdl2.c and pads.c compiled
 * with -finstrument-functions (the host driver has hooks of its own). glibc
 * defines these; other C libraries, macOS's libSystem among them, do not,
 * and the link fails without them. */
#include <limits.h>

#ifndef __GLIBC__
__attribute__((no_instrument_function)) void __cyg_profile_func_enter(void *fn, void *site) {
    (void)fn;
    (void)site;
}

__attribute__((no_instrument_function)) void __cyg_profile_func_exit(void *fn, void *site) {
    (void)fn;
    (void)site;
}
#else
typedef int qbrt_profile_hooks_from_glibc;
#endif
