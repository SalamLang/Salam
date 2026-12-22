#include <cstdint>
#include <cstdio>
#include <vector>

int main()
{
    int n = 5000000;
    std::vector<int32_t> v;
    for (int i = 0; i < n; i++) v.push_back(i);
    printf("push: %zu\n", v.size());

    uint32_t sum = 0;
    for (int i = 0; i < n; i++) sum += static_cast<uint32_t>(v[i]);
    printf("get: %d\n", static_cast<int32_t>(sum));

    uint32_t s2 = 0;
    for (int32_t x : v) s2 += static_cast<uint32_t>(x);
    printf("iter: %d\n", static_cast<int32_t>(s2));

    std::vector<int32_t> w = v;
    printf("clone: %zu\n", w.size());

    std::vector<int32_t> e;
    e.insert(e.end(), v.begin(), v.end());
    printf("extend: %zu\n", e.size());

    std::vector<int32_t> sl(v.begin() + 1000, v.begin() + 101000);
    printf("slice: %zu\n", sl.size());

    std::vector<int32_t> m;
    for (int i = 0; i < 200000; i++) m.insert(m.end(), i);
    printf("insert_end: %zu\n", m.size());

    std::vector<int32_t> r;
    for (int i = 0; i < 20000; i++) r.push_back(i);
    for (int i = 0; i < 5000; i++) r.erase(r.begin());
    printf("remove_front: %zu\n", r.size());
    return 0;
}
