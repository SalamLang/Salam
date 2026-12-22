#include <cstdint>
#include <cstdio>
#include <unordered_map>

static int32_t key_at(int i)
{
    return static_cast<int32_t>((static_cast<int64_t>(i) * 48271) % 2147483647);
}

int main()
{
    int n = 1000000;
    std::unordered_map<int32_t, int32_t> m;
    for (int i = 1; i <= n; i++) m[key_at(i)] = i % 1000;
    long long sum = 0;
    int next = n + 1;
    for (int r = 0; r < 3; r++) {
        for (int i = 1; i <= n; i++) {
            auto it = m.find(key_at(i));
            if (it != m.end()) it->second += 1;
        }
        for (int i = 2; i <= n; i += 2) m.erase(key_at(i));
        for (int i = 2; i <= n; i += 2) m[key_at(i)] = i % 1000;
        for (int i = 0; i < n / 4; i++) {
            m[key_at(next)] = 1;
            m.erase(key_at(next - n / 4));
            next++;
        }
        for (const auto &kv : m) sum += kv.second;
    }
    printf("%zu\n%lld\n", m.size(), sum);
    return 0;
}
