#include <cstdio>
#include <string>
#include <unordered_map>
#include <vector>

int main()
{
    int n = 1000000;
    std::vector<std::string> keys, miss;
    for (int i = 0; i < n; i++) {
        long long x = (static_cast<long long>(i + 1) * 48271) % 2147483647;
        keys.push_back("key_" + std::to_string(x));
        miss.push_back("miss_" + std::to_string(x));
    }
    std::unordered_map<std::string, int> m;
    for (int i = 0; i < n; i++) m[keys[i]] = i;
    long long sum = 0, hits = 0;
    for (int r = 0; r < 2; r++) {
        for (int i = 0; i < n; i++) {
            auto it = m.find(keys[i]);
            if (it != m.end()) sum += it->second;
        }
        for (int i = 0; i < n; i++)
            if (m.count(miss[i])) hits++;
    }
    printf("%zu\n%lld\n%lld\n", m.size(), sum, hits);
    return 0;
}
