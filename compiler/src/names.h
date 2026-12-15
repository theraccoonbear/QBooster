/*
 * names.h - every product-specific name the transpiler writes out.
 *
 * Renaming the tool or the runtime prefix means changing these macros and
 * running the rename over runtime/ (whose symbols all start with the prefix
 * below); nothing else should spell them.
 */
#ifndef QBOOSTER_NAMES_H
#define QBOOSTER_NAMES_H

#define QBOOSTER_TOOL_NAME "qbooster"
#define QBOOSTER_RT_PREFIX "qbrt_"
#define QBOOSTER_RT_HEADER "qbrt.h"

/* RT("print") expands to the string "qbrt_print". */
#define RT(name) QBOOSTER_RT_PREFIX name

#endif
