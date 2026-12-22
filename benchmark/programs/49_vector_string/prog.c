#include <stdio.h>
#include <stdlib.h>
#include <string.h>

int main(void)
{
    int n = 1000000;
    char **v = NULL;
    int len = 0, cap = 0;
    for (int i = 0; i < n; i++) {
        char buf[32];
        snprintf(buf, sizeof buf, "item_%lld", ((long long)(i + 1) * 48271) % 2147483647);
        if (len == cap) {
            cap = cap ? cap * 2 : 4;
            v = realloc(v, (size_t)cap * sizeof *v);
        }
        v[len++] = strdup(buf);
    }
    long long total = 0, ends = 0, has = 0, rising = 0;
    for (int p = 0; p < 5; p++) {
        for (int i = 0; i < len; i++) {
            size_t l = strlen(v[i]);
            total += (long long)l;
            if (v[i][l - 1] == '7') ends++;
            if (strstr(v[i], "99")) has++;
            if (i > 0 && strcmp(v[i - 1], v[i]) < 0) rising++;
        }
    }
    printf("%lld\n%lld\n%lld\n%lld\n", total, ends, has, rising);
    for (int i = 0; i < len; i++) free(v[i]);
    free(v);
    return 0;
}
