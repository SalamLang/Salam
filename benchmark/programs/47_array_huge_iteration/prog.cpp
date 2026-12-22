#include <cstdint>
#include <cstdio>
#include <vector>

int main()
{
    int n = 5000000;
    std::vector<int32_t> a(n);
    for (int i = 0; i < n; i++) a[i] = static_cast<int32_t>((static_cast<int64_t>(i) * 48271) % 1000003);
    int64_t seq = 0, strided = 0, scattered = 0;
    for (int p = 0; p < 4; p++) {
        for (int32_t x : a) seq += x;
        for (int s = 0; s < 16; s++)
            for (int i = s; i < n; i += 16) strided += a[i];
        for (int i = 0; i < n; i++) scattered += a[static_cast<int>(((static_cast<int64_t>(i) + 1) * 48271) % n)];
        for (int i = 0; i < n / 2; i++) a[i] = (a[i] + a[n - 1 - i]) % 1000003;
    }
    printf("%lld\n%lld\n%lld\n", (long long)seq, (long long)strided, (long long)scattered);
    return 0;
}
