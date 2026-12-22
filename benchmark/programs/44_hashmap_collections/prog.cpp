#include <cstdint>
#include <cstdio>
#include <unordered_map>

int main()
{
    int n = 2000000;
    std::unordered_map<int, int32_t> m;
    for (int i = 0; i < n; i++) m[i] = i * 3;
    printf("put: %zu\n", m.size());

    auto get = [&m](int k) -> uint32_t {
        auto it = m.find(k);
        return it != m.end() ? static_cast<uint32_t>(it->second) : 0;
    };

    uint32_t sum = 0;
    for (int i = 0; i < n; i++) sum += get(i);
    printf("get_hit: %d\n", static_cast<int32_t>(sum));

    uint32_t miss = 0;
    for (int i = 0; i < n; i++) miss += get(i + n);
    printf("get_miss: %d\n", static_cast<int32_t>(miss));

    int hc = 0;
    for (int i = 0; i < n; i++)
        if (m.count(i)) hc++;
    printf("has: %d\n", hc);

    std::unordered_map<int, int32_t> upd;
    for (int i = 0; i < n; i++) upd[i] = i;
    for (int i = 0; i < n; i++) upd[i] = i + 1;
    printf("update: %zu %d\n", upd.size(), upd[10]);

    std::unordered_map<int, int32_t> rm;
    for (int i = 0; i < n; i++) rm[i] = i;
    for (int i = 0; i < n; i++)
        if (i % 2 == 0) rm.erase(i);
    printf("remove: %zu\n", rm.size());

    uint32_t itc = 0;
    for (const auto &kv : m) itc += static_cast<uint32_t>(kv.second);
    printf("iter: %d\n", static_cast<int32_t>(itc));
    return 0;
}
