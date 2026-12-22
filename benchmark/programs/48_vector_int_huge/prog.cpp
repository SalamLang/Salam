#include <cstdint>
#include <cstdio>
#include <vector>

int main()
{
    int n = 5000000;
    int64_t pushed = 0, popped = 0, final_sum = 0;
    for (int r = 0; r < 4; r++) {
        std::vector<int32_t> v;
        for (int i = 0; i < n; i++) v.push_back(static_cast<int32_t>((static_cast<int64_t>(i + r) * 48271) % 1000003));
        for (int32_t x : v) pushed += x;
        for (int32_t &x : v) x = (x * 3 + 1) % 1000003;
        for (int i = 0; i < n / 2; i++) {
            popped += v.back();
            v.pop_back();
        }
        for (int i = 0; i < n / 2; i++) v.push_back(i % 1000);
        for (int32_t x : v) final_sum += x;
    }
    printf("%lld\n%lld\n%lld\n", (long long)pushed, (long long)popped, (long long)final_sum);
    return 0;
}
