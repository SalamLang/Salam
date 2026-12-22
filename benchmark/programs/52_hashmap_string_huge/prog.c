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

static char **make(const char *prefix, int n)
{
    char **v = malloc((size_t)n * sizeof *v);
    for (int i = 0; i < n; i++) {
        char buf[32];
        snprintf(buf, sizeof buf, "%s%lld", prefix, ((long long)(i + 1) * 48271) % 2147483647);
        v[i] = strdup(buf);
    }
    return v;
}

int main(void)
{
    int n = 1000000;
    char **keys = make("key_", n), **miss = make("miss_", n);
    map m = {0};
    for (int i = 0; i < n; i++) *entry(&m, keys[i]) = i;
    long long sum = 0, hits = 0;
    for (int r = 0; r < 2; r++) {
        for (int i = 0; i < n; i++) {
            int j = slot(&m, keys[i]);
            if (m.state[j]) sum += m.vals[j];
        }
        for (int i = 0; i < n; i++)
            if (m.state[slot(&m, miss[i])]) hits++;
    }
    printf("%d\n%lld\n%lld\n", m.count, sum, hits);
    for (int i = 0; i < n; i++) {
        free(keys[i]);
        free(miss[i]);
    }
    free(keys);
    free(miss);
    free(m.keys);
    free(m.vals);
    free(m.state);
    return 0;
}
