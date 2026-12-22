#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>

int main(void)
{
    int n = 5000000;
    int32_t *a = malloc((size_t)n * sizeof *a);
    for (int i = 0; i < n; i++) a[i] = (int32_t)(((int64_t)i * 48271) % 1000003);
    int64_t seq = 0, strided = 0, scattered = 0;
    for (int p = 0; p < 4; p++) {
        for (int i = 0; i < n; i++) seq += a[i];
        for (int s = 0; s < 16; s++)
            for (int i = s; i < n; i += 16) strided += a[i];
        for (int i = 0; i < n; i++) scattered += a[(int)((((int64_t)i + 1) * 48271) % n)];
        for (int i = 0; i < n / 2; i++) a[i] = (a[i] + a[n - 1 - i]) % 1000003;
    }
    printf("%lld\n%lld\n%lld\n", (long long)seq, (long long)strided, (long long)scattered);
    free(a);
    return 0;
}
