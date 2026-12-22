#include <cstdint>
#include <cstdio>
#include <unordered_map>

static int32_t key_at(int i)
{
    return static_cast<int32_t>((static_cast<int64_t>(i) * 48271) % 2147483647);
}

int main()
{
    int n = 2000000;
    std::unordered_map<int32_t, int32_t> m;
    for (int i = 1; i <= n; i++) m[key_at(i)] = i;
    long long sum = 0, hits = 0;
    for (int r = 0; r < 2; r++) {
        for (int i = 1; i <= n; i++) {
            auto it = m.find(key_at(i));
            if (it != m.end()) sum += it->second;
        }
        for (int i = 1; i <= 2 * n; i++)
            if (m.count(key_at(i))) hits++;
    }
    printf("%zu\n%lld\n%lld\n", m.size(), sum, hits);
    return 0;
}
