#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define LM_HOST_TEST
#include "../../std/baremetal/libm.c"

static uint64_t rng = 88172645463325252ULL;

static uint64_t next(void)
{
    rng ^= rng << 13;
    rng ^= rng >> 7;
    rng ^= rng << 17;
    return rng;
}

static double rnd(double lo, double hi)
{
    return lo + (hi - lo) * ((double)(next() >> 11) / 9007199254740992.0);
}

static int64_t ulps(double a, double b)
{
    int64_t x, y;
    if (isnan(a) && isnan(b)) {
        return 0;
    }
    if (a == b) {
        return 0;
    }
    memcpy(&x, &a, 8);
    memcpy(&y, &b, 8);
    if (x < 0) {
        x = INT64_MIN - x;
    }
    if (y < 0) {
        y = INT64_MIN - y;
    }
    return x > y ? x - y : y - x;
}

static int bad;

static void note(const char *name, double a, double b, double got, double want, int64_t max, int64_t *worst, long *miss)
{
    int64_t u = ulps(got, want);
    if (u > *worst) {
        *worst = u;
    }
    if (u != 0) {
        (*miss)++;
    }
    if (u > max) {
        if (bad < 40) {
            printf("%s(%.17g, %.17g) = %.17g want %.17g (%lld ulp)\n", name, a, b, got, want, (long long)u);
        }
        bad++;
    }
}

#define RUN1(NAME, LO, HI, MAX)                                                                         \
    do {                                                                                                \
        int64_t worst = 0;                                                                              \
        long miss = 0;                                                                                  \
        int i;                                                                                          \
        for (i = 0; i < 20000; i++) {                                                                   \
            double a = rnd(LO, HI);                                                                     \
            note(#NAME, a, 0, salam_lm_##NAME(a), NAME(a), MAX, &worst, &miss);                         \
        }                                                                                               \
        printf("%-6s worst %lld ulp, %ld of 20000 differ\n", #NAME, (long long)worst, miss);            \
    } while (0)

int main(void)
{
    int i;
    RUN1(sqrt, 0.0, 1e6, 0);
    RUN1(sqrt, 0.0, 1e-300, 0);
    RUN1(floor, -1e6, 1e6, 0);
    RUN1(ceil, -1e6, 1e6, 0);
    RUN1(trunc, -1e6, 1e6, 0);
    RUN1(round, -1e6, 1e6, 0);
    RUN1(rint, -1e6, 1e6, 0);
    RUN1(exp, -700.0, 700.0, 1);
    RUN1(exp, -1.0, 1.0, 1);
    RUN1(exp2, -1000.0, 1000.0, 1);
    RUN1(log, 1e-300, 1e300, 1);
    RUN1(log, 0.5, 2.0, 1);
    RUN1(log2, 1e-10, 1e10, 1);
    RUN1(log10, 1e-10, 1e10, 1);
    RUN1(sin, -10.0, 10.0, 1);
    RUN1(sin, -1e5, 1e5, 1);
    RUN1(cos, -10.0, 10.0, 1);
    RUN1(cos, -1e5, 1e5, 1);
    RUN1(tan, -10.0, 10.0, 2);
    RUN1(atan, -100.0, 100.0, 1);
    RUN1(asin, -1.0, 1.0, 2);
    RUN1(acos, -1.0, 1.0, 2);
    RUN1(sinh, -20.0, 20.0, 2);
    RUN1(cosh, -20.0, 20.0, 1);
    RUN1(tanh, -5.0, 5.0, 2);
    {
        int64_t worst = 0;
        long miss = 0;
        for (i = 0; i < 20000; i++) {
            double a = rnd(0.0, 50.0);
            double b = rnd(-20.0, 20.0);
            note("pow", a, b, salam_lm_pow(a, b), pow(a, b), 1, &worst, &miss);
        }
        printf("pow    worst %lld ulp, %ld of 20000 differ\n", (long long)worst, miss);
        worst = 0;
        miss = 0;
        for (i = 0; i < 20000; i++) {
            double a = rnd(-1e3, 1e3);
            double b = rnd(-1e3, 1e3);
            note("atan2", a, b, salam_lm_atan2(a, b), atan2(a, b), 1, &worst, &miss);
            note("fmod", a, b, salam_lm_fmod(a, b), fmod(a, b), 0, &worst, &miss);
        }
        printf("atan2/fmod worst %lld ulp, %ld differ\n", (long long)worst, miss);
        worst = 0;
        miss = 0;
        for (i = 0; i < 2000; i++) {
            double a = rnd(-1e300, 1e300);
            double b = rnd(1e-300, 1e-290);
            note("fmod", a, b, salam_lm_fmod(a, b), fmod(a, b), 0, &worst, &miss);
        }
        printf("fmod wide worst %lld ulp\n", (long long)worst);
    }
    {
        double v[] = {0.0, -0.0, 1.0, -1.0, 2.0, 0.5, 10.0, 100.0, 1e-5, 3.0, -3.0, 1e308, 1e-310, INFINITY, -INFINITY, NAN, 0.3, 7.0, 1024.0};
        int n = sizeof(v) / sizeof(v[0]);
        int j;
        for (i = 0; i < n; i++) {
            note("sqrt", v[i], 0, salam_lm_sqrt(v[i]), sqrt(v[i]), 0, &(int64_t){0}, &(long){0});
            note("floor", v[i], 0, salam_lm_floor(v[i]), floor(v[i]), 0, &(int64_t){0}, &(long){0});
            note("ceil", v[i], 0, salam_lm_ceil(v[i]), ceil(v[i]), 0, &(int64_t){0}, &(long){0});
            note("exp", v[i], 0, salam_lm_exp(v[i]), exp(v[i]), 1, &(int64_t){0}, &(long){0});
            note("log", v[i], 0, salam_lm_log(v[i]), log(v[i]), 1, &(int64_t){0}, &(long){0});
            if (fabs(v[i]) < 1e15 || !isfinite(v[i])) {
                note("sin", v[i], 0, salam_lm_sin(v[i]), sin(v[i]), 1, &(int64_t){0}, &(long){0});
                note("cos", v[i], 0, salam_lm_cos(v[i]), cos(v[i]), 1, &(int64_t){0}, &(long){0});
            }
            note("atan", v[i], 0, salam_lm_atan(v[i]), atan(v[i]), 1, &(int64_t){0}, &(long){0});
            note("tanh", v[i], 0, salam_lm_tanh(v[i]), tanh(v[i]), 2, &(int64_t){0}, &(long){0});
            for (j = 0; j < n; j++) {
                note("pow", v[i], v[j], salam_lm_pow(v[i], v[j]), pow(v[i], v[j]), 1, &(int64_t){0}, &(long){0});
                note("fmod", v[i], v[j], salam_lm_fmod(v[i], v[j]), fmod(v[i], v[j]), 0, &(int64_t){0}, &(long){0});
                note("atan2", v[i], v[j], salam_lm_atan2(v[i], v[j]), atan2(v[i], v[j]), 1, &(int64_t){0}, &(long){0});
            }
        }
    }
    {
        double p;
        int e;
        for (e = -20; e <= 20; e++) {
            p = pow(10.0, e);
            note("log10", p, 0, salam_lm_log10(p), log10(p), 0, &(int64_t){0}, &(long){0});
            note("pow10", 10.0, e, salam_lm_pow(10.0, e), p, 0, &(int64_t){0}, &(long){0});
        }
        for (e = -30; e <= 30; e++) {
            note("pow2", 2.0, e, salam_lm_pow(2.0, e), pow(2.0, e), 0, &(int64_t){0}, &(long){0});
            note("log2", pow(2.0, e), 0, salam_lm_log2(pow(2.0, e)), log2(pow(2.0, e)), 0, &(int64_t){0}, &(long){0});
        }
    }
    if (bad) {
        printf("libm: %d mismatches\n", bad);
        return 1;
    }
    printf("libm: ok\n");
    return 0;
}
