#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>

typedef struct { int32_t *data; int len, cap; } vec;

static void push(vec *v, int32_t x)
{
    if (v->len == v->cap) {
        v->cap = v->cap ? v->cap * 2 : 4;
        v->data = realloc(v->data, (size_t)v->cap * sizeof *v->data);
    }
    v->data[v->len++] = x;
}

int main(void)
{
    int n = 5000000;
    int64_t pushed = 0, popped = 0, final = 0;
    for (int r = 0; r < 4; r++) {
        vec v = {0};
        for (int i = 0; i < n; i++) push(&v, (int32_t)(((int64_t)(i + r) * 48271) % 1000003));
        for (int i = 0; i < v.len; i++) pushed += v.data[i];
        for (int i = 0; i < v.len; i++) v.data[i] = (v.data[i] * 3 + 1) % 1000003;
        for (int i = 0; i < n / 2; i++) popped += v.data[--v.len];
        for (int i = 0; i < n / 2; i++) push(&v, i % 1000);
        for (int i = 0; i < v.len; i++) final += v.data[i];
        free(v.data);
    }
    printf("%lld\n%lld\n%lld\n", (long long)pushed, (long long)popped, (long long)final);
    return 0;
}
