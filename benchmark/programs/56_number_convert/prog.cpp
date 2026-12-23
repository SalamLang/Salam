#include <charconv>
#include <cstdio>

int main()
{
    long long isum = 0;
    double fsum = 0.0;
    char text[64];
    for (int i = 0; i < 1000000; i++) {
        auto a = std::to_chars(text, text + sizeof text, static_cast<long long>(i) * 7919 - 500000);
        long long n = 0;
        std::from_chars(text, a.ptr, n);
        isum += n;
        auto b = std::to_chars(text, text + sizeof text, i / 64.0);
        double d = 0.0;
        std::from_chars(text, b.ptr, d);
        fsum += d;
    }
    std::printf("%lld\n%.2f\n", isum, fsum);
    return 0;
}
