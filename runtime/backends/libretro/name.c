/* The core's name (retro_get_system_info's library_name, the directory under
 * the frontend's save directory): compiled per program by
 * scripts/libretro-core.sh with -DQBRT_LIBRETRO_NAME="\"NAME\"". */
#ifndef QBRT_LIBRETRO_NAME
#error QBRT_LIBRETRO_NAME must name the core
#endif

const char qbrt_libretro_name[] = QBRT_LIBRETRO_NAME;
