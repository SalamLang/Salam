#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>

typedef struct {
    const char **keys;
    int32_t *vals;
    unsigned char *state;
    int cap, count;
} map;

static uint64_t hash_str(const char *s)
{
    uint64_t h = 1469598103934665603ull;
    while (*s) {
        h ^= (unsigned char)*s++;
        h *= 1099511628211ull;
    }
    return h;
}

static int slot(const map *m, const char *k)
{
    uint64_t h = hash_str(k);
    int mask = m->cap - 1;
    int i = (int)h & mask;
    int step = (int)((h >> 32) | 1) & mask;
    while (m->state[i] && strcmp(m->keys[i], k) != 0) i = (i + step) & mask;
    return i;
}

static void grow(map *m, int cap)
{
    map n = {malloc((size_t)cap * sizeof(char *)), malloc((size_t)cap * sizeof(int32_t)),
             calloc((size_t)cap, 1), cap, m->count};
    for (int i = 0; i < m->cap; i++) {
        if (!m->state[i]) continue;
        int j = slot(&n, m->keys[i]);
        n.state[j] = 1;
        n.keys[j] = m->keys[i];
        n.vals[j] = m->vals[i];
    }
    free(m->keys);
    free(m->vals);
    free(m->state);
    *m = n;
}

static int32_t *entry(map *m, const char *k)
{
    if ((int64_t)(m->count + 1) * 5 >= (int64_t)m->cap * 3) grow(m, m->cap ? m->cap * 2 : 16);
    int i = slot(m, k);
    if (!m->state[i]) {
        m->state[i] = 1;
        m->keys[i] = k;
        m->vals[i] = 0;
        m->count++;
    }
    return &m->vals[i];
}

static int lookup(const map *m, const char *k)
{
    int i = slot(m, k);
    return m->state[i] ? i : -1;
}

int main(void)
{
    int n = 300000;
    map m = {0};
    char k[32];
    for (int i = 0; i < n; i++) {
        snprintf(k, sizeof k, "key_%d", i);
        int j = m.cap ? lookup(&m, k) : -1;
        if (j >= 0) m.vals[j] = i;
        else *entry(&m, strdup(k)) = i;
    }
    printf("put: %d\n", m.count);

    uint32_t sum = 0;
    for (int i = 0; i < n; i++) {
        snprintf(k, sizeof k, "key_%d", i);
        int j = lookup(&m, k);
        if (j >= 0) sum += (uint32_t)m.vals[j];
    }
    printf("get: %d\n", (int32_t)sum);

    uint32_t mc = 0;
    for (int i = 0; i < n; i++) {
        snprintf(k, sizeof k, "miss_%d", i);
        int j = lookup(&m, k);
        if (j >= 0) mc += (uint32_t)m.vals[j];
    }
    printf("miss: %d\n", (int32_t)mc);

    int hc = 0;
    for (int i = 0; i < n; i++) {
        snprintf(k, sizeof k, "key_%d", i);
        if (lookup(&m, k) >= 0) hc++;
    }
    printf("has: %d\n", hc);

    for (int i = 0; i < m.cap; i++)
        if (m.state[i]) free((char *)m.keys[i]);
    free(m.keys);
    free(m.vals);
    free(m.state);
    return 0;
}
