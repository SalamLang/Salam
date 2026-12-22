#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>

typedef struct {
    int32_t *keys, *vals;
    unsigned char *state;
    int cap, count, used;
} map;

static uint64_t mix(uint64_t x)
{
    x ^= x >> 33;
    x *= 0xff51afd7ed558ccdull;
    x ^= x >> 33;
    x *= 0xc4ceb9fe1a85ec53ull;
    x ^= x >> 33;
    return x;
}

static int find(const map *m, int32_t k)
{
    int mask = m->cap - 1;
    int i = (int)mix((uint64_t)k) & mask;
    while (m->state[i]) {
        if (m->state[i] == 1 && m->keys[i] == k) return i;
        i = (i + 1) & mask;
    }
    return -1;
}

static void grow(map *m, int cap)
{
    map n = {malloc((size_t)cap * sizeof(int32_t)), malloc((size_t)cap * sizeof(int32_t)),
             calloc((size_t)cap, 1), cap, m->count, m->count};
    for (int i = 0; i < m->cap; i++) {
        if (m->state[i] != 1) continue;
        int j = (int)mix((uint64_t)m->keys[i]) & (cap - 1);
        while (n.state[j]) j = (j + 1) & (cap - 1);
        n.state[j] = 1;
        n.keys[j] = m->keys[i];
        n.vals[j] = m->vals[i];
    }
    free(m->keys);
    free(m->vals);
    free(m->state);
    *m = n;
}

static void put(map *m, int32_t k, int32_t v)
{
    if ((int64_t)(m->used + 1) * 5 >= (int64_t)m->cap * 3) grow(m, m->cap ? m->cap * 2 : 16);
    int j = find(m, k);
    if (j >= 0) {
        m->vals[j] = v;
        return;
    }
    int mask = m->cap - 1;
    int i = (int)mix((uint64_t)k) & mask;
    while (m->state[i] == 1) i = (i + 1) & mask;
    if (m->state[i] == 0) m->used++;
    m->state[i] = 1;
    m->keys[i] = k;
    m->vals[i] = v;
    m->count++;
}

static int32_t get(const map *m, int32_t k)
{
    int i = find(m, k);
    return i >= 0 ? m->vals[i] : 0;
}

static void erase(map *m, int32_t k)
{
    int i = find(m, k);
    if (i < 0) return;
    m->state[i] = 2;
    m->count--;
}

static void release(map *m)
{
    free(m->keys);
    free(m->vals);
    free(m->state);
}

int main(void)
{
    int n = 2000000;
    map m = {0};
    for (int i = 0; i < n; i++) put(&m, i, i * 3);
    printf("put: %d\n", m.count);

    uint32_t sum = 0;
    for (int i = 0; i < n; i++) sum += (uint32_t)get(&m, i);
    printf("get_hit: %d\n", (int32_t)sum);

    uint32_t miss = 0;
    for (int i = 0; i < n; i++) miss += (uint32_t)get(&m, i + n);
    printf("get_miss: %d\n", (int32_t)miss);

    int hc = 0;
    for (int i = 0; i < n; i++)
        if (find(&m, i) >= 0) hc++;
    printf("has: %d\n", hc);

    map upd = {0};
    for (int i = 0; i < n; i++) put(&upd, i, i);
    for (int i = 0; i < n; i++) put(&upd, i, i + 1);
    printf("update: %d %d\n", upd.count, get(&upd, 10));

    map rm = {0};
    for (int i = 0; i < n; i++) put(&rm, i, i);
    for (int i = 0; i < n; i++)
        if (i % 2 == 0) erase(&rm, i);
    printf("remove: %d\n", rm.count);

    uint32_t itc = 0;
    for (int i = 0; i < m.cap; i++)
        if (m.state[i] == 1) itc += (uint32_t)m.vals[i];
    printf("iter: %d\n", (int32_t)itc);

    release(&m);
    release(&upd);
    release(&rm);
    return 0;
}
