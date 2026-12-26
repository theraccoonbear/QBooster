/* Linked into a program by scripts/end-wait-test.sh: when the program has
 * ended, writes what END left on the display page, in the format of the
 * hand-made cases conformance/win_end_prompt_text.bas (END_DUMP=text: the
 * rows of characters and the attributes of two cells of the last row) and
 * win_end_prompt_gfx.bas (END_DUMP=gfx: the CRC-32 of the pixels of each row
 * of 16 pixel rows). Nothing can read the screen after END from BASIC. */
#include "qbrt.h"
#include "qbrt_gfx_internal.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static void dump(void) {
    const char *mode = getenv("END_DUMP");
    qbrt_img *im = &qbrt_gfx_imgs[qbrt_gfx_display_index];
    int r, c;
    if (!mode)
        return;
    if (!strcmp(mode, "text") && im->text) {
        for (r = 0; r < 25; r++) {
            char line[81];
            int n = 0;
            for (c = 0; c < 80; c++)
                line[c] = (char)im->cells[((size_t)r * (size_t)im->width + (size_t)c) * 2];
            n = 80;
            while (n > 0 && line[n - 1] == ' ')
                n--;
            line[n] = 0;
            printf("%s\r\n", line);
        }
        printf("attr %d  %d \r\n", im->cells[((size_t)24 * (size_t)im->width + 0) * 2 + 1],
               im->cells[((size_t)24 * (size_t)im->width + 29) * 2 + 1]);
    } else if (!strcmp(mode, "gfx") && im->px) {
        for (r = 0; r < 25; r++) {
            size_t bytes = (size_t)16 * (size_t)im->width * 4;
            qbrt_str *s = qbrt_str_lit((const char *)im->px + (size_t)r * bytes, (int32_t)bytes);
            printf(" %d %X\r\n", r + 1, (unsigned)qbrt_crc32(s));
        }
    }
    fflush(stdout);
}

__attribute__((constructor)) static void hook(void) {
    atexit(dump);
}
