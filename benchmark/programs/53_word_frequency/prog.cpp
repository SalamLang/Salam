#include <algorithm>
#include <cstdio>
#include <string>
#include <unordered_map>
#include <vector>

int main()
{
    int words = 200000, draws = 3000000;
    std::vector<std::string> vocab;
    for (int i = 0; i < words; i++) vocab.push_back("word" + std::to_string(i));
    std::unordered_map<std::string, int> m;
    long long x = 1;
    for (int i = 0; i < draws; i++) {
        x = (x * 48271) % 2147483647;
        int a = static_cast<int>(x % words);
        x = (x * 48271) % 2147483647;
        int b = static_cast<int>(x % words);
        m[vocab[std::min(a, b)]] += 1;
    }
    long long best = 0, squares = 0;
    for (const auto &kv : m) {
        long long c = kv.second;
        best = std::max(best, c);
        squares += c * c;
    }
    printf("%zu\n%lld\n%lld\n", m.size(), best, squares);
    return 0;
}
