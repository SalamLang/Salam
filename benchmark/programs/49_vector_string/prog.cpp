#include <cstdio>
#include <string>
#include <vector>

int main()
{
    int n = 1000000;
    std::vector<std::string> v;
    for (int i = 0; i < n; i++)
        v.push_back("item_" + std::to_string((static_cast<long long>(i + 1) * 48271) % 2147483647));
    long long total = 0, ends = 0, has = 0, rising = 0;
    for (int p = 0; p < 5; p++) {
        for (size_t i = 0; i < v.size(); i++) {
            total += static_cast<long long>(v[i].size());
            if (v[i].back() == '7') ends++;
            if (v[i].find("99") != std::string::npos) has++;
            if (i > 0 && v[i - 1] < v[i]) rising++;
        }
    }
    printf("%lld\n%lld\n%lld\n%lld\n", total, ends, has, rising);
    return 0;
}
