#ifndef SAMPLE_H
#define SAMPLE_H

#include <stddef.h>
#include <stdint.h>

#define SAMPLE_VERSION 3
#define SAMPLE_FLAG (1 << 4)
#define SAMPLE_MASK 0xFF
#define SAMPLE_NAME "sample"
#define SAMPLE_MACRO(x) ((x) + 1)

typedef unsigned int uint32;
typedef uint8_t byte_t;
typedef struct sample_ctx sample_ctx;
typedef void (*sample_cb)(int code, void *user);

typedef struct {
    int quot;
    int rem;
} pair_t;

struct point {
    double x;
    double y;
    const char *label;
    struct point *next;
};

enum mode { MODE_A, MODE_B = 5, MODE_C };

typedef enum {
    COLOR_RED,
    COLOR_GREEN = 1 << 3,
    COLOR_BLUE
} color_t;

union number {
    int i;
    float f;
};

struct packed_bits {
    unsigned int a : 3;
    unsigned int b : 5;
};

struct with_array {
    int data[4];
};

extern int sample_init(sample_ctx *ctx, unsigned flags);
void sample_close(sample_ctx *ctx);
const char *sample_name(const sample_ctx *ctx);
char *sample_buffer(size_t n);
double sample_dist(struct point a, struct point *b);
pair_t sample_divide(int numerator, int denominator);
int sample_set_cb(sample_ctx *ctx, sample_cb cb, void *user);
int sample_log(const char *fmt, ...);
int sample_sum(const int values[], size_t count);
int sample_mode(enum mode m, color_t c);
long double sample_wide(void);
int sample_with_union(union number n);
int sample_type(int type, int in);
static inline int sample_helper(int x) { return x + 1; }
int sample_get(void);

#endif
