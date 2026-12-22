#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>

typedef struct {
    int32_t *data;
    int len, cap;
} vec;

static void reserve(vec *v, int want)
{
    if (want <= v->cap) return;
    int cap = v->cap ? v->cap : 8;
    while (cap < want) cap *= 2;
    v->data = realloc(v->data, (size_t)cap * sizeof *v->data);
    v->cap = cap;
}

static void push(vec *v, int32_t x)
{
    reserve(v, v->len + 1);
    v->data[v->len++] = x;
}

static void insert(vec *v, int at, int32_t x)
{
    reserve(v, v->len + 1);
    memmove(v->data + at + 1, v->data + at, (size_t)(v->len - at) * sizeof *v->data);
    v->data[at] = x;
    v->len++;
}

static void remove_at(vec *v, int at)
{
    memmove(v->data + at, v->data + at + 1, (size_t)(v->len - at - 1) * sizeof *v->data);
    v->len--;
}

static vec copy_range(const vec *v, int start, int count)
{
    vec out = {0};
    reserve(&out, count);
    memcpy(out.data, v->data + start, (size_t)count * sizeof *out.data);
    out.len = count;
    return out;
}

int main(void)
{
    int n = 5000000;
    vec v = {0};
    for (int i = 0; i < n; i++) push(&v, i);
    printf("push: %d\n", v.len);

    uint32_t sum = 0;
    for (int i = 0; i < n; i++) sum += (uint32_t)v.data[i];
    printf("get: %d\n", (int32_t)sum);

    uint32_t s2 = 0;
    for (int i = 0; i < v.len; i++) s2 += (uint32_t)v.data[i];
    printf("iter: %d\n", (int32_t)s2);

    vec w = copy_range(&v, 0, v.len);
    printf("clone: %d\n", w.len);

    vec e = {0};
    for (int i = 0; i < v.len; i++) push(&e, v.data[i]);
    printf("extend: %d\n", e.len);

    vec sl = copy_range(&v, 1000, 100000);
    printf("slice: %d\n", sl.len);

    vec m = {0};
    for (int i = 0; i < 200000; i++) insert(&m, m.len, i);
    printf("insert_end: %d\n", m.len);

    vec r = {0};
    for (int i = 0; i < 20000; i++) push(&r, i);
    for (int i = 0; i < 5000; i++) remove_at(&r, 0);
    printf("remove_front: %d\n", r.len);

    free(v.data);
    free(w.data);
    free(e.data);
    free(sl.data);
    free(m.data);
    free(r.data);
    return 0;
}
