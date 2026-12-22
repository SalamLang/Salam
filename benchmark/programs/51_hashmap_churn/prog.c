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
    if ((int64_t)(m->used + 1) * 5 >= (int64_t)m->cap * 3) {
        int cap = 16;
        while ((int64_t)(m->count + 1) * 5 >= (int64_t)cap * 3) cap *= 2;
        grow(m, cap);
    }
    int mask = m->cap - 1;
    int i = (int)mix((uint64_t)k) & mask, dead = -1;
    while (m->state[i]) {
        if (m->state[i] == 1) {
            if (m->keys[i] == k) {
                m->vals[i] = v;
                return;
            }
        } else if (dead < 0) {
            dead = i;
        }
        i = (i + 1) & mask;
    }
    if (dead >= 0) i = dead;
    else m->used++;
    m->state[i] = 1;
    m->keys[i] = k;
    m->vals[i] = v;
    m->count++;
}

static int32_t key_at(int i)
{
    return (int32_t)(((int64_t)i * 48271) % 2147483647);
}

static void del(map *m, int32_t k)
{
    int i = find(m, k);
    if (i >= 0) {
        m->state[i] = 2;
        m->count--;
    }
}

int main(void)
{
    int n = 1000000;
    map m = {0};
    for (int i = 1; i <= n; i++) put(&m, key_at(i), i % 1000);
    long long sum = 0;
    int next = n + 1;
    for (int r = 0; r < 3; r++) {
        for (int i = 1; i <= n; i++) {
            int j = find(&m, key_at(i));
            if (j >= 0) m.vals[j] += 1;
        }
        for (int i = 2; i <= n; i += 2) del(&m, key_at(i));
        for (int i = 2; i <= n; i += 2) put(&m, key_at(i), i % 1000);
        for (int i = 0; i < n / 4; i++) {
            put(&m, key_at(next), 1);
            del(&m, key_at(next - n / 4));
            next++;
        }
        for (int i = 0; i < m.cap; i++)
            if (m.state[i] == 1) sum += m.vals[i];
    }
    printf("%d\n%lld\n", m.count, sum);
    free(m.keys);
    free(m.vals);
    free(m.state);
    return 0;
}
