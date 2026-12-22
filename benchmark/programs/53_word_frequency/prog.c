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

int main(void)
{
    int words = 200000, draws = 3000000;
    char **vocab = malloc((size_t)words * sizeof *vocab);
    for (int i = 0; i < words; i++) {
        char buf[32];
        snprintf(buf, sizeof buf, "word%d", i);
        vocab[i] = strdup(buf);
    }
    map m = {0};
    long long x = 1;
    for (int i = 0; i < draws; i++) {
        x = (x * 48271) % 2147483647;
        int a = (int)(x % words);
        x = (x * 48271) % 2147483647;
        int b = (int)(x % words);
        *entry(&m, vocab[a < b ? a : b]) += 1;
    }
    long long best = 0, squares = 0;
    for (int i = 0; i < m.cap; i++) {
        if (!m.state[i]) continue;
        long long c = m.vals[i];
        if (c > best) best = c;
        squares += c * c;
    }
    printf("%d\n%lld\n%lld\n", m.count, best, squares);
    for (int i = 0; i < words; i++) free(vocab[i]);
    free(vocab);
    free(m.keys);
    free(m.vals);
    free(m.state);
    return 0;
}
