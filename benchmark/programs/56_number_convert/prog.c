#include <stdio.h>
#include <stdlib.h>

int main(void)
{
    long long isum = 0;
    double fsum = 0.0;
    char text[64];
    for (int i = 0; i < 1000000; i++) {
        snprintf(text, sizeof text, "%lld", (long long)i * 7919 - 500000);
        isum += strtoll(text, NULL, 10);
        snprintf(text, sizeof text, "%.17g", i / 64.0);
        fsum += strtod(text, NULL);
    }
    printf("%lld\n%.2f\n", isum, fsum);
    return 0;
}
