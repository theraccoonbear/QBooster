/* The check of scripts/sound-oracle.sh for a program that plays DC on the
 * default raw queue under sounds: qb64pe's streams start and run dry at
 * moments of their own, so the capture holds the sounds' frames (REF, the
 * capture of the same sounds without the raw samples) somewhere, each frame
 * either as it is or summed with the DC. Prints the number of summed frames
 * and exits 0 when REF is found in CAPTURE that way, at least MIN summed
 * frames; exits 1 otherwise. Both files are the output of sound-trim.
 *
 * usage: sound-mixcheck CAPTURE REF DC MIN */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static float *load(const char *path, size_t *frames) {
    FILE *f = fopen(path, "rb");
    if (!f) {
        fprintf(stderr, "sound-mixcheck: cannot open %s\n", path);
        exit(2);
    }
    fseek(f, 0, SEEK_END);
    long size = ftell(f);
    fseek(f, 0, SEEK_SET);
    float *b = malloc((size_t)size + 8);
    if (!b || fread(b, 1, (size_t)size, f) != (size_t)size) {
        fprintf(stderr, "sound-mixcheck: cannot read %s\n", path);
        exit(2);
    }
    fclose(f);
    *frames = (size_t)size / 8;
    return b;
}

static int same(float a, float b) {
    return memcmp(&a, &b, sizeof a) == 0;
}

int main(int argc, char **argv) {
    if (argc != 5) {
        fprintf(stderr, "usage: sound-mixcheck CAPTURE REF DC MIN\n");
        return 2;
    }
    size_t n, m;
    float *c = load(argv[1], &n), *r = load(argv[2], &m);
    float dc = strtof(argv[3], NULL);
    size_t min = (size_t)strtoul(argv[4], NULL, 10);
    volatile float sum;
    for (size_t o = 0; m && o + m <= n; o++) {
        size_t summed = 0, i;
        for (i = 0; i < m; i++) {
            const float *cf = c + (o + i) * 2, *rf = r + i * 2;
            int plain = same(cf[0], rf[0]) && same(cf[1], rf[1]);
            sum = rf[0] + dc;
            float s0 = sum;
            sum = rf[1] + dc;
            float s1 = sum;
            int with_dc = same(cf[0], s0) && same(cf[1], s1);
            if (!plain && !with_dc)
                break;
            if (with_dc && !plain)
                summed++;
        }
        if (i == m && summed >= min) {
            printf("%zu\n", summed);
            return 0;
        }
    }
    printf("0\n");
    return 1;
}
