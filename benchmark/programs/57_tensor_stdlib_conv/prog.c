#include <stdio.h>
#include <string.h>

#define S 64
#define P (S * S)

static float x[3 * P], a[16 * P], b[16 * P], c[32 * P];
static float w1[16 * 3 * 9], w2[16 * 9], w3[32 * 16];

static void conv(const float *in, int ic, const float *w, float *out, int oc, int k, int group)
{
    int cg = ic / group;
    int og = oc / group;
    int pad = k / 2;
    int o, i, r, q, y, z;
    memset(out, 0, sizeof(float) * oc * P);
    for (o = 0; o < oc; o++) {
        for (i = 0; i < cg; i++) {
            const float *src = in + ((o / og) * cg + i) * P;
            for (r = 0; r < k; r++) {
                for (q = 0; q < k; q++) {
                    float v = w[((o * cg + i) * k + r) * k + q];
                    for (y = 0; y < S; y++) {
                        int sy = y + r - pad;
                        int lo = pad > q ? pad - q : 0;
                        int hi = q > pad ? S - (q - pad) : S;
                        if (sy < 0 || sy >= S) {
                            continue;
                        }
                        for (z = lo; z < hi; z++) {
                            out[(o * S + y) * S + z] += v * src[sy * S + z + q - pad];
                        }
                    }
                }
            }
        }
    }
    for (i = 0; i < oc * P; i++) {
        if (out[i] < 0) {
            out[i] = 0;
        }
    }
}

int main(void)
{
    long long checksum = 0;
    int i, o, y, z, round;
    for (i = 0; i < 16 * 3 * 9; i++) {
        w1[i] = (i * 5 + 2) % 7 - 3;
    }
    for (i = 0; i < 16 * 9; i++) {
        w2[i] = (i * 3 + 1) % 5 - 2;
    }
    for (i = 0; i < 32 * 16; i++) {
        w3[i] = (i * 11 + 4) % 7 - 3;
    }
    for (round = 0; round < 20; round++) {
        for (i = 0; i < 3 * P; i++) {
            x[i] = (i * 7 + 3 + round) % 5;
        }
        conv(x, 3, w1, a, 16, 3, 1);
        conv(a, 16, w2, b, 16, 3, 16);
        conv(b, 16, w3, c, 32, 1, 1);
        for (o = 0; o < 32; o++) {
            for (y = 0; y < S; y += 2) {
                for (z = 0; z < S; z += 2) {
                    const float *p = c + (o * S + y) * S + z;
                    float m = p[0];
                    if (p[1] > m) {
                        m = p[1];
                    }
                    if (p[S] > m) {
                        m = p[S];
                    }
                    if (p[S + 1] > m) {
                        m = p[S + 1];
                    }
                    checksum = (checksum + (long long)m) % 1000000007;
                }
            }
        }
    }
    printf("%lld\n", checksum);
    return 0;
}
