/* Trims the frames of scripts/sound-oracle.sh: reads a capture of stereo
 * 32-bit float frames, either raw (ALSA's file plugin under qb64pe) or a
 * 44-byte-header WAV (QBRT_AUDIO_WAV), drops the all-zero frames before the
 * first and after the last non-zero one, writes the rest to OUT and prints
 * "FRAMES" on standard output. A negative zero is written as a positive one:
 * qb64pe's engine adds each stream into a buffer of zeros before it reaches
 * the device, which turns -0 into +0; qbooster queues the product as it is.
 *
 * usage: sound-trim raw|wav IN OUT */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

int main(int argc, char **argv) {
    if (argc != 4 || (strcmp(argv[1], "raw") && strcmp(argv[1], "wav"))) {
        fprintf(stderr, "usage: sound-trim raw|wav IN OUT\n");
        return 2;
    }
    FILE *f = fopen(argv[2], "rb");
    if (!f) {
        fprintf(stderr, "sound-trim: cannot open %s\n", argv[2]);
        return 2;
    }
    fseek(f, 0, SEEK_END);
    long size = ftell(f);
    fseek(f, 0, SEEK_SET);
    long skip = strcmp(argv[1], "wav") ? 0 : 44;
    if (size < skip)
        size = skip;
    unsigned char *b = malloc((size_t)size + 1);
    if (!b || fread(b, 1, (size_t)size, f) != (size_t)size) {
        fprintf(stderr, "sound-trim: cannot read %s\n", argv[2]);
        return 2;
    }
    fclose(f);
    size_t frames = (size_t)(size - skip) / 8, first = 0, last = 0;
    unsigned char *d = b + skip;
    for (size_t i = 0; i < frames * 2; i++) {
        unsigned char *w = d + i * 4;
        if (w[0] == 0 && w[1] == 0 && w[2] == 0 && w[3] == 0x80)
            w[3] = 0;
    }
    int any = 0;
    for (size_t i = 0; i < frames; i++) {
        unsigned char z = 0;
        for (int k = 0; k < 8; k++)
            z |= d[i * 8 + (size_t)k];
        if (z) {
            if (!any)
                first = i;
            last = i;
            any = 1;
        }
    }
    size_t n = any ? last - first + 1 : 0;
    f = fopen(argv[3], "wb");
    if (!f || (n && fwrite(d + first * 8, 8, n, f) != n) || fclose(f)) {
        fprintf(stderr, "sound-trim: cannot write %s\n", argv[3]);
        return 2;
    }
    printf("%zu\n", n);
    return 0;
}
