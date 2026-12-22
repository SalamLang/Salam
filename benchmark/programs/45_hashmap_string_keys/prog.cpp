#include <cstdint>
#include <cstdio>
#include <string>
#include <unordered_map>

int main()
{
    int n = 300000;
    std::unordered_map<std::string, int> m;
    for (int i = 0; i < n; i++) m["key_" + std::to_string(i)] = i;
    printf("put: %zu\n", m.size());

    uint32_t sum = 0;
    for (int i = 0; i < n; i++) {
        auto it = m.find("key_" + std::to_string(i));
        if (it != m.end()) sum += static_cast<uint32_t>(it->second);
    }
    printf("get: %d\n", static_cast<int32_t>(sum));

    uint32_t mc = 0;
    for (int i = 0; i < n; i++) {
        auto it = m.find("miss_" + std::to_string(i));
        if (it != m.end()) mc += static_cast<uint32_t>(it->second);
    }
    printf("miss: %d\n", static_cast<int32_t>(mc));

    int hc = 0;
    for (int i = 0; i < n; i++)
        if (m.count("key_" + std::to_string(i))) hc++;
    printf("has: %d\n", hc);
    return 0;
}
