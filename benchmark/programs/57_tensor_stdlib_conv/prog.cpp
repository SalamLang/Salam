#include <algorithm>
#include <iostream>
#include <vector>

const int S = 64;
const int P = S * S;

static std::vector<float> conv(const std::vector<float> &in, int ic, const std::vector<float> &w, int oc, int k,
                               int group)
{
    std::vector<float> out(oc * P, 0.0f);
    int cg = ic / group;
    int og = oc / group;
    int pad = k / 2;
    for (int o = 0; o < oc; o++) {
        for (int i = 0; i < cg; i++) {
            const float *src = in.data() + ((o / og) * cg + i) * P;
            for (int r = 0; r < k; r++) {
                for (int q = 0; q < k; q++) {
                    float v = w[((o * cg + i) * k + r) * k + q];
                    int lo = std::max(pad - q, 0);
                    int hi = S - std::max(q - pad, 0);
                    for (int y = std::max(pad - r, 0); y < S - std::max(r - pad, 0); y++) {
                        const float *s = src + (y + r - pad) * S + q - pad;
                        float *d = out.data() + (o * S + y) * S;
                        for (int z = lo; z < hi; z++) {
                            d[z] += v * s[z];
                        }
                    }
                }
            }
        }
    }
    for (float &v : out) {
        v = std::max(v, 0.0f);
    }
    return out;
}

int main()
{
    std::vector<float> x(3 * P), w1(16 * 3 * 9), w2(16 * 9), w3(32 * 16);
    for (int i = 0; i < (int)w1.size(); i++) {
        w1[i] = (i * 5 + 2) % 7 - 3;
    }
    for (int i = 0; i < (int)w2.size(); i++) {
        w2[i] = (i * 3 + 1) % 5 - 2;
    }
    for (int i = 0; i < (int)w3.size(); i++) {
        w3[i] = (i * 11 + 4) % 7 - 3;
    }
    long long checksum = 0;
    for (int round = 0; round < 20; round++) {
        for (int i = 0; i < 3 * P; i++) {
            x[i] = (i * 7 + 3 + round) % 5;
        }
        std::vector<float> a = conv(x, 3, w1, 16, 3, 1);
        std::vector<float> b = conv(a, 16, w2, 16, 3, 16);
        std::vector<float> c = conv(b, 16, w3, 32, 1, 1);
        for (int o = 0; o < 32; o++) {
            for (int y = 0; y < S; y += 2) {
                for (int z = 0; z < S; z += 2) {
                    const float *p = c.data() + (o * S + y) * S + z;
                    float m = std::max(std::max(p[0], p[1]), std::max(p[S], p[S + 1]));
                    checksum = (checksum + (long long)m) % 1000000007;
                }
            }
        }
    }
    std::cout << checksum << "\n";
    return 0;
}
