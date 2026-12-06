/*
 * Salam Programming Language (2018-2026)
 *
 *   +-------------------+
 *   |     S A L A M     |
 *   +-------------------+
 *
 * Designed by Seyyed Ali Mohammadiyeh and the Salam Team
 *
 * Repository: https://github.com/SalamLang/Salam
 *
 */

/*
 * The math functions that std/math and the packages built on it call, for
 * freestanding targets without an FPU (riscv32). Everything is plain double
 * arithmetic, which the compiler turns into the soft-float calls of softfp.c.
 *
 * sqrt, floor, ceil, trunc, round, rint, fmod and fabs are exact. exp, exp2,
 * log, log2, log10 and pow are evaluated in double-double arithmetic (about
 * 100 bits) and rounded once, so they agree with a correctly rounded libm
 * except in rare half-way cases. sin, cos and tan use the fdlibm kernels with
 * a double-double argument reduction; atan, atan2, asin and acos use the
 * fdlibm atan kernel and are within a few units in the last place. Hyperbolic
 * functions go through the double-double exp.
 */

#ifdef LM_HOST_TEST
#define LM(n) salam_lm_##n
#else
#define LM(n) n
#endif

typedef union {
    double d;
    uint64_t u;
} lm_pun;

static double lm_from(uint64_t u)
{
    lm_pun v;
    v.u = u;
    return v.d;
}

static uint64_t lm_bits(double d)
{
    lm_pun v;
    v.d = d;
    return v.u;
}

#define LM_SIGN 0x8000000000000000ULL
#define LM_MANT 0x000FFFFFFFFFFFFFULL
#define LM_INF 0x7FF0000000000000ULL
#define LM_NAN 0x7FF8000000000000ULL

static double lm_nan(void)
{
    return lm_from(LM_NAN);
}

static double lm_inf(void)
{
    return lm_from(LM_INF);
}

static int lm_isnan(double x)
{
    return (lm_bits(x) & ~LM_SIGN) > LM_INF;
}

static int lm_isinf(double x)
{
    return (lm_bits(x) & ~LM_SIGN) == LM_INF;
}

static double lm_abs(double x)
{
    return lm_from(lm_bits(x) & ~LM_SIGN);
}

static double lm_copysign(double x, double s)
{
    return lm_from((lm_bits(x) & ~LM_SIGN) | (lm_bits(s) & LM_SIGN));
}

double LM(fabs)(double x)
{
    return lm_abs(x);
}

float LM(fabsf)(float x)
{
    return (float)lm_abs((double)x);
}

double LM(sqrt)(double x)
{
    uint64_t b = lm_bits(x);
    int e = (int)((b >> 52) & 0x7FF);
    uint64_t m = b & LM_MANT;
    if (e == 0x7FF) {
        if (m != 0 || (b & LM_SIGN) == 0) {
            return x;
        }
        return lm_nan();
    }
    if ((b << 1) == 0) {
        return x;
    }
    if (b & LM_SIGN) {
        return lm_nan();
    }
    if (e == 0) {
        while ((m & (1ULL << 52)) == 0) {
            m <<= 1;
            e--;
        }
        e++;
    } else {
        m |= 1ULL << 52;
    }
    int ex = e - 1023;
    if (ex & 1) {
        m <<= 1;
        ex--;
    }
    uint64_t rem = 0;
    uint64_t root = 0;
    int j;
    for (j = 0; j < 55; j++) {
        uint64_t bits = 0;
        if (j < 27) {
            bits = (m >> (52 - 2 * j)) & 3;
        }
        rem = (rem << 2) | bits;
        uint64_t t = (root << 2) | 1;
        root <<= 1;
        if (rem >= t) {
            rem -= t;
            root |= 1;
        }
    }
    uint64_t mant = root >> 2;
    uint64_t q = root & 3;
    uint64_t rest = (q & 1) | (rem != 0);
    if ((q & 2) && (rest || (mant & 1))) {
        mant++;
    }
    int s = -26 + (ex - 52) / 2;
    if (mant == (1ULL << 53)) {
        mant >>= 1;
        s++;
    }
    return lm_from(((uint64_t)(s + 1075) << 52) | (mant & LM_MANT));
}

float LM(sqrtf)(float x)
{
    return (float)LM(sqrt)((double)x);
}

static double lm_floor_ceil(double x, int up)
{
    uint64_t b = lm_bits(x);
    int e = (int)((b >> 52) & 0x7FF) - 1023;
    if (e >= 52) {
        return x;
    }
    if (e < 0) {
        if ((b << 1) == 0) {
            return x;
        }
        if (b & LM_SIGN) {
            return up ? lm_from(LM_SIGN) : -1.0;
        }
        return up ? 1.0 : 0.0;
    }
    uint64_t mask = LM_MANT >> e;
    if ((b & mask) == 0) {
        return x;
    }
    int neg = (b & LM_SIGN) != 0;
    if (up != neg) {
        b += mask;
    }
    b &= ~mask;
    return lm_from(b);
}

double LM(floor)(double x)
{
    return lm_floor_ceil(x, 0);
}

double LM(ceil)(double x)
{
    return lm_floor_ceil(x, 1);
}

double LM(trunc)(double x)
{
    if (lm_bits(x) & LM_SIGN) {
        return lm_floor_ceil(x, 1);
    }
    return lm_floor_ceil(x, 0);
}

double LM(round)(double x)
{
    if (lm_isnan(x) || lm_abs(x) >= 4503599627370496.0) {
        return x;
    }
    double t = LM(trunc)(x);
    double d = lm_abs(x - t);
    if (d >= 0.5) {
        t += lm_copysign(1.0, x);
    }
    if (t == 0.0) {
        return lm_copysign(0.0, x);
    }
    return t;
}

double LM(rint)(double x)
{
    double a = lm_abs(x);
    if (lm_isnan(x) || a >= 4503599627370496.0) {
        return x;
    }
    volatile double big = 4503599627370496.0;
    double y = (a + big) - big;
    return lm_copysign(y, x);
}

float LM(floorf)(float x)
{
    return (float)LM(floor)((double)x);
}

float LM(ceilf)(float x)
{
    return (float)LM(ceil)((double)x);
}

float LM(truncf)(float x)
{
    return (float)LM(trunc)((double)x);
}

float LM(roundf)(float x)
{
    return (float)LM(round)((double)x);
}

double LM(fmod)(double x, double y)
{
    uint64_t bx = lm_bits(x);
    uint64_t by = lm_bits(y);
    uint64_t sx = bx & LM_SIGN;
    uint64_t ax = bx & ~LM_SIGN;
    uint64_t ay = by & ~LM_SIGN;
    if (ay == 0 || ax >= LM_INF || ay > LM_INF) {
        return lm_nan();
    }
    if (ay == LM_INF) {
        return x;
    }
    if (ax < ay) {
        return x;
    }
    if (ax == ay) {
        return lm_from(sx);
    }
    int ex = (int)(ax >> 52);
    int ey = (int)(ay >> 52);
    uint64_t mx = ax & LM_MANT;
    uint64_t my = ay & LM_MANT;
    if (ex == 0) {
        ex = 1;
    } else {
        mx |= 1ULL << 52;
    }
    if (ey == 0) {
        ey = 1;
        while ((my >> 52) == 0) {
            my <<= 1;
            ey--;
        }
    } else {
        my |= 1ULL << 52;
    }
    int i;
    for (i = ex - ey; i > 0; i--) {
        if (mx >= my) {
            mx -= my;
            if (mx == 0) {
                return lm_from(sx);
            }
        }
        mx <<= 1;
    }
    if (mx >= my) {
        mx -= my;
        if (mx == 0) {
            return lm_from(sx);
        }
    }
    if (ey < 1) {
        mx >>= 1 - ey;
        ey = 1;
    }
    while ((mx >> 52) == 0 && ey > 1) {
        mx <<= 1;
        ey--;
    }
    if ((mx >> 52) == 0) {
        return lm_from(sx | mx);
    }
    return lm_from(sx | ((uint64_t)ey << 52) | (mx & LM_MANT));
}

float LM(fmodf)(float x, float y)
{
    return (float)LM(fmod)((double)x, (double)y);
}

typedef struct {
    double hi;
    double lo;
} lm_dd;

static lm_dd lm_dd_of(double a)
{
    lm_dd r;
    r.hi = a;
    r.lo = 0.0;
    return r;
}

static lm_dd lm_two_sum(double a, double b)
{
    lm_dd r;
    double s = a + b;
    double bb = s - a;
    r.hi = s;
    r.lo = (a - (s - bb)) + (b - bb);
    return r;
}

static lm_dd lm_fast_sum(double a, double b)
{
    lm_dd r;
    r.hi = a + b;
    r.lo = b - (r.hi - a);
    return r;
}

static void lm_split(double a, double *h, double *l)
{
    double t = 134217729.0 * a;
    *h = t - (t - a);
    *l = a - *h;
}

static lm_dd lm_two_prod(double a, double b)
{
    lm_dd r;
    double ah, al, bh, bl;
    r.hi = a * b;
    lm_split(a, &ah, &al);
    lm_split(b, &bh, &bl);
    r.lo = ((ah * bh - r.hi) + ah * bl + al * bh) + al * bl;
    return r;
}

static lm_dd lm_add(lm_dd a, lm_dd b)
{
    lm_dd s = lm_two_sum(a.hi, b.hi);
    lm_dd t = lm_two_sum(a.lo, b.lo);
    s.lo += t.hi;
    s = lm_fast_sum(s.hi, s.lo);
    s.lo += t.lo;
    return lm_fast_sum(s.hi, s.lo);
}

static lm_dd lm_neg(lm_dd a)
{
    a.hi = -a.hi;
    a.lo = -a.lo;
    return a;
}

static lm_dd lm_sub(lm_dd a, lm_dd b)
{
    return lm_add(a, lm_neg(b));
}

static lm_dd lm_mul(lm_dd a, lm_dd b)
{
    lm_dd p = lm_two_prod(a.hi, b.hi);
    p.lo += a.hi * b.lo + a.lo * b.hi;
    return lm_fast_sum(p.hi, p.lo);
}

static lm_dd lm_mul_d(lm_dd a, double b)
{
    lm_dd p = lm_two_prod(a.hi, b);
    p.lo += a.lo * b;
    return lm_fast_sum(p.hi, p.lo);
}

static lm_dd lm_div(lm_dd a, lm_dd b)
{
    double q1 = a.hi / b.hi;
    lm_dd r = lm_sub(a, lm_mul_d(b, q1));
    double q2 = r.hi / b.hi;
    r = lm_sub(r, lm_mul_d(b, q2));
    double q3 = r.hi / b.hi;
    return lm_add(lm_fast_sum(q1, q2), lm_dd_of(q3));
}

static double lm_pow2(int n)
{
    return lm_from((uint64_t)(n + 1023) << 52);
}

static double lm_ldexp(double x, int n)
{
    if (n > 1023) {
        x *= lm_pow2(1023);
        n -= 1023;
        if (n > 1023) {
            x *= lm_pow2(1023);
            n -= 1023;
            if (n > 1023) {
                n = 1023;
            }
        }
    } else if (n < -1022) {
        x *= lm_pow2(-1022) * lm_pow2(53);
        n += 1022 - 53;
        if (n < -1022) {
            x *= lm_pow2(-1022) * lm_pow2(53);
            n += 1022 - 53;
            if (n < -1022) {
                n = -1022;
            }
        }
    }
    return x * lm_pow2(n);
}

#define LM_LN2_HI 6.931471805599452862e-01
#define LM_LN2_LO 2.319046813846299558e-17
#define LM_LN2_L2 5.707708438416212066e-34

static lm_dd lm_ln2(void)
{
    lm_dd r;
    r.hi = LM_LN2_HI;
    r.lo = LM_LN2_LO;
    return r;
}

static lm_dd lm_dd_exp(lm_dd t)
{
    double fn = LM(rint)(t.hi * 1.4426950408889634);
    int n = (int)fn;
    lm_dd r = lm_sub(t, lm_mul_d(lm_ln2(), fn));
    r = lm_add(r, lm_dd_of(-fn * LM_LN2_L2));
    r.hi *= 0.00390625;
    r.lo *= 0.00390625;
    lm_dd s = lm_dd_of(1.0);
    int k;
    for (k = 10; k >= 1; k--) {
        s = lm_add(lm_dd_of(1.0), lm_div(lm_mul(r, s), lm_dd_of((double)k)));
    }
    for (k = 0; k < 8; k++) {
        s = lm_mul(s, s);
    }
    s.hi = lm_ldexp(s.hi, n);
    s.lo = lm_ldexp(s.lo, n);
    return s;
}

static lm_dd lm_dd_log(double x)
{
    uint64_t b = lm_bits(x);
    int e = (int)((b >> 52) & 0x7FF);
    if (e == 0) {
        x *= 18014398509481984.0;
        b = lm_bits(x);
        e = (int)((b >> 52) & 0x7FF) - 54;
    }
    double m = lm_from((b & LM_MANT) | 0x3FF0000000000000ULL);
    e -= 1023;
    if (m > 1.4142135623730951) {
        m *= 0.5;
        e++;
    }
    lm_dd s = lm_div(lm_dd_of(m - 1.0), lm_two_sum(m, 1.0));
    lm_dd s2 = lm_mul(s, s);
    lm_dd p = lm_div(lm_dd_of(1.0), lm_dd_of(45.0));
    int k;
    for (k = 21; k >= 0; k--) {
        p = lm_add(lm_mul(p, s2), lm_div(lm_dd_of(1.0), lm_dd_of((double)(2 * k + 1))));
    }
    lm_dd l = lm_mul_d(lm_mul(s, p), 2.0);
    lm_dd en = lm_mul_d(lm_ln2(), (double)e);
    en = lm_add(en, lm_dd_of((double)e * LM_LN2_L2));
    return lm_add(en, l);
}

double LM(exp)(double x)
{
    if (lm_isnan(x)) {
        return x;
    }
    if (x > 709.782712893384) {
        return lm_inf();
    }
    if (x < -745.1332191019412) {
        return 0.0;
    }
    if (lm_abs(x) < 5.551115123125783e-17) {
        return 1.0 + x;
    }
    return lm_dd_exp(lm_dd_of(x)).hi;
}

double LM(exp2)(double x)
{
    if (lm_isnan(x)) {
        return x;
    }
    if (x >= 1024.0) {
        return lm_inf();
    }
    if (x < -1075.0) {
        return 0.0;
    }
    return lm_dd_exp(lm_mul_d(lm_ln2(), x)).hi;
}

double LM(log)(double x)
{
    if (lm_isnan(x)) {
        return x;
    }
    if (x < 0.0) {
        return lm_nan();
    }
    if (x == 0.0) {
        return -lm_inf();
    }
    if (lm_isinf(x)) {
        return x;
    }
    if (x == 1.0) {
        return 0.0;
    }
    return lm_dd_log(x).hi;
}

double LM(log2)(double x)
{
    lm_dd k;
    if (lm_isnan(x) || x < 0.0 || x == 0.0 || lm_isinf(x) || x == 1.0) {
        return LM(log)(x);
    }
    k.hi = 1.4426950408889634074;
    k.lo = 2.0355273740931033e-17;
    return lm_mul(lm_dd_log(x), k).hi;
}

double LM(log10)(double x)
{
    lm_dd k;
    if (lm_isnan(x) || x < 0.0 || x == 0.0 || lm_isinf(x) || x == 1.0) {
        return LM(log)(x);
    }
    k.hi = 4.3429448190325181667e-01;
    k.lo = 1.098319650216765073e-17;
    return lm_mul(lm_dd_log(x), k).hi;
}

static int lm_odd_int(double y)
{
    double a = lm_abs(y);
    if (a >= 9007199254740992.0) {
        return 0;
    }
    if (LM(floor)(a) != a) {
        return 0;
    }
    return (int)(((int64_t)a) & 1);
}

static int lm_is_int(double y)
{
    return lm_abs(y) >= 4503599627370496.0 || LM(floor)(y) == y;
}

double LM(pow)(double x, double y)
{
    int yodd;
    int xneg;
    double ax;
    lm_dd t;
    if (y == 0.0 || x == 1.0) {
        return 1.0;
    }
    if (lm_isnan(x) || lm_isnan(y)) {
        return lm_nan();
    }
    yodd = lm_odd_int(y);
    xneg = (lm_bits(x) & LM_SIGN) != 0;
    ax = lm_abs(x);
    if (ax == 0.0) {
        if (y < 0.0) {
            return yodd ? lm_copysign(lm_inf(), x) : lm_inf();
        }
        return yodd ? x : 0.0;
    }
    if (lm_isinf(ax)) {
        if (y < 0.0) {
            return (xneg && yodd) ? lm_from(LM_SIGN) : 0.0;
        }
        return (xneg && yodd) ? -lm_inf() : lm_inf();
    }
    if (lm_isinf(y)) {
        if (ax == 1.0) {
            return 1.0;
        }
        if ((ax < 1.0) == (y > 0.0)) {
            return 0.0;
        }
        return lm_inf();
    }
    if (xneg && !lm_is_int(y)) {
        return lm_nan();
    }
    t = lm_dd_log(ax);
    if (lm_abs(t.hi * y) > 800.0) {
        t.hi = t.hi * y;
        t.lo = 0.0;
    } else {
        t = lm_mul_d(t, y);
    }
    if (t.hi > 709.782712893384) {
        return (xneg && yodd) ? -lm_inf() : lm_inf();
    }
    if (t.hi < -745.1332191019412) {
        return (xneg && yodd) ? lm_from(LM_SIGN) : 0.0;
    }
    ax = lm_dd_exp(t).hi;
    return (xneg && yodd) ? -ax : ax;
}

static lm_dd lm_sinh_parts(double ax, int plus)
{
    lm_dd e = lm_dd_exp(lm_dd_of(ax));
    lm_dd u = lm_div(lm_dd_of(1.0), e);
    lm_dd r = plus ? lm_add(e, u) : lm_sub(e, u);
    r.hi *= 0.5;
    r.lo *= 0.5;
    return r;
}

double LM(sinh)(double x)
{
    double ax = lm_abs(x);
    double r;
    if (lm_isnan(x) || lm_isinf(x) || ax < 9.313225746154785e-10) {
        return x;
    }
    if (ax >= 40.0) {
        if (ax - LM_LN2_HI > 709.782712893384) {
            r = lm_inf();
        } else {
            r = lm_dd_exp(lm_sub(lm_dd_of(ax), lm_ln2())).hi;
        }
    } else {
        r = lm_sinh_parts(ax, 0).hi;
    }
    return lm_copysign(r, x);
}

double LM(cosh)(double x)
{
    double ax = lm_abs(x);
    if (lm_isnan(x)) {
        return x;
    }
    if (lm_isinf(x)) {
        return lm_inf();
    }
    if (ax >= 40.0) {
        if (ax - LM_LN2_HI > 709.782712893384) {
            return lm_inf();
        }
        return lm_dd_exp(lm_sub(lm_dd_of(ax), lm_ln2())).hi;
    }
    return lm_sinh_parts(ax, 1).hi;
}

double LM(tanh)(double x)
{
    double ax = lm_abs(x);
    lm_dd e;
    lm_dd r;
    if (lm_isnan(x) || ax < 9.313225746154785e-10) {
        return x;
    }
    if (ax >= 22.0) {
        return lm_copysign(1.0, x);
    }
    e = lm_dd_exp(lm_dd_of(2.0 * ax));
    r = lm_div(lm_sub(e, lm_dd_of(1.0)), lm_add(e, lm_dd_of(1.0)));
    return lm_copysign(r.hi, x);
}

#define LM_S1 -1.66666666666666324348e-01
#define LM_S2 8.33333333332248946124e-03
#define LM_S3 -1.98412698298579493134e-04
#define LM_S4 2.75573137070700676789e-06
#define LM_S5 -2.50507602534068634195e-08
#define LM_S6 1.58969099521155010221e-10
#define LM_C1 4.16666666666666019037e-02
#define LM_C2 -1.38888888888741095749e-03
#define LM_C3 2.48015872894767294178e-05
#define LM_C4 -2.75573143513906633035e-07
#define LM_C5 2.08757232129817482790e-09
#define LM_C6 -1.13596475577881948265e-11

static double lm_ksin(double x, double y)
{
    double z = x * x;
    double v = z * x;
    double r = LM_S2 + z * (LM_S3 + z * (LM_S4 + z * (LM_S5 + z * LM_S6)));
    if (y == 0.0) {
        return x + v * (LM_S1 + z * r);
    }
    return x - ((z * (0.5 * y - v * r) - y) - v * LM_S1);
}

static double lm_kcos(double x, double y)
{
    double z = x * x;
    double r = z * (LM_C1 + z * (LM_C2 + z * (LM_C3 + z * (LM_C4 + z * (LM_C5 + z * LM_C6)))));
    double ax = lm_abs(x);
    double qx;
    double hz;
    double a;
    if (ax < 0.3) {
        return 1.0 - (0.5 * z - (z * r - x * y));
    }
    if (ax > 0.78125) {
        qx = 0.28125;
    } else {
        qx = lm_from((lm_bits(ax) >> 32 << 32) - 0x0020000000000000ULL);
    }
    hz = 0.5 * z - qx;
    a = 1.0 - qx;
    return a - (hz - (z * r - x * y));
}

static int lm_rem_pio2(double x, double *y0, double *y1)
{
    double fn;
    int n;
    lm_dd t;
    lm_dd a;
    lm_dd u;
    if (lm_abs(x) <= 0.7853981633974483) {
        *y0 = x;
        *y1 = 0.0;
        return 0;
    }
    if (lm_abs(x) >= 1125899906842624.0) {
        x = LM(fmod)(x, 6.283185307179586);
    }
    fn = LM(rint)(x * 0.6366197723675814);
    t = lm_two_prod(fn, 1.5707963267948966);
    a = lm_two_sum(x, -t.hi);
    a = lm_add(a, lm_dd_of(-t.lo));
    u = lm_two_prod(fn, 6.123233995736766e-17);
    a = lm_add(a, lm_neg(u));
    a = lm_add(a, lm_dd_of(-fn * -1.4973849048591698e-33));
    *y0 = a.hi;
    *y1 = a.lo;
    if (lm_abs(fn) < 2147483648.0) {
        n = (int)fn;
    } else {
        n = (int)((int64_t)(LM(fmod)(fn, 4.0)));
    }
    return n & 3;
}

double LM(sin)(double x)
{
    double y0;
    double y1;
    int n;
    if (lm_isnan(x) || lm_isinf(x)) {
        return lm_nan();
    }
    if (lm_abs(x) < 7.450580596923828e-09) {
        return x;
    }
    n = lm_rem_pio2(x, &y0, &y1);
    switch (n) {
    case 0:
        return lm_ksin(y0, y1);
    case 1:
        return lm_kcos(y0, y1);
    case 2:
        return -lm_ksin(y0, y1);
    }
    return -lm_kcos(y0, y1);
}

double LM(cos)(double x)
{
    double y0;
    double y1;
    int n;
    if (lm_isnan(x) || lm_isinf(x)) {
        return lm_nan();
    }
    if (lm_abs(x) < 7.450580596923828e-09) {
        return 1.0;
    }
    n = lm_rem_pio2(x, &y0, &y1);
    switch (n) {
    case 0:
        return lm_kcos(y0, y1);
    case 1:
        return -lm_ksin(y0, y1);
    case 2:
        return -lm_kcos(y0, y1);
    }
    return lm_ksin(y0, y1);
}

double LM(tan)(double x)
{
    double y0;
    double y1;
    int n;
    double s;
    double c;
    if (lm_isnan(x) || lm_isinf(x)) {
        return lm_nan();
    }
    if (lm_abs(x) < 7.450580596923828e-09) {
        return x;
    }
    n = lm_rem_pio2(x, &y0, &y1);
    s = lm_ksin(y0, y1);
    c = lm_kcos(y0, y1);
    if (n & 1) {
        return -c / s;
    }
    return s / c;
}

static const double lm_atanhi[4] = {4.63647609000806093515e-01, 7.85398163397448278999e-01,
                                    9.82793723247329054082e-01, 1.57079632679489655800e+00};
static const double lm_atanlo[4] = {2.26987774529616870924e-17, 3.06161699786838301793e-17,
                                    1.39033110312309984516e-17, 6.12323399573676603587e-17};
static const double lm_at[11] = {
    3.33333333333329318027e-01, -1.99999999998764832476e-01, 1.42857142725034663711e-01,
    -1.11111104054623557880e-01, 9.09088713343650656196e-02, -7.69187620504482999495e-02,
    6.66107313738753120669e-02, -5.83357013379057348645e-02, 4.97687799461593236017e-02,
    -3.65315727442169155270e-02, 1.62858201153657823623e-02};

double LM(atan)(double x)
{
    double ax = lm_abs(x);
    int neg = (lm_bits(x) & LM_SIGN) != 0;
    double z;
    double w;
    double s1;
    double s2;
    int id;
    if (lm_isnan(x)) {
        return x;
    }
    if (ax >= 7.378697629483821e+19) {
        return lm_copysign(lm_atanhi[3] + lm_atanlo[3], x);
    }
    if (ax < 0.4375) {
        if (ax < 7.450580596923828e-09) {
            return x;
        }
        id = -1;
    } else {
        x = ax;
        if (ax < 1.1875) {
            if (ax < 0.6875) {
                id = 0;
                x = (2.0 * ax - 1.0) / (2.0 + ax);
            } else {
                id = 1;
                x = (ax - 1.0) / (ax + 1.0);
            }
        } else if (ax < 2.4375) {
            id = 2;
            x = (ax - 1.5) / (1.0 + 1.5 * ax);
        } else {
            id = 3;
            x = -1.0 / ax;
        }
    }
    z = x * x;
    w = z * z;
    s1 = z * (lm_at[0] + w * (lm_at[2] + w * (lm_at[4] + w * (lm_at[6] + w * (lm_at[8] + w * lm_at[10])))));
    s2 = w * (lm_at[1] + w * (lm_at[3] + w * (lm_at[5] + w * (lm_at[7] + w * lm_at[9]))));
    if (id < 0) {
        return x - x * (s1 + s2);
    }
    z = lm_atanhi[id] - ((x * (s1 + s2) - lm_atanlo[id]) - x);
    return neg ? -z : z;
}

double LM(atan2)(double y, double x)
{
    double z;
    int sy = (lm_bits(y) & LM_SIGN) != 0;
    int sx = (lm_bits(x) & LM_SIGN) != 0;
    if (lm_isnan(x) || lm_isnan(y)) {
        return lm_nan();
    }
    if (y == 0.0) {
        if (!sx) {
            return y;
        }
        return sy ? -3.141592653589793116 : 3.141592653589793116;
    }
    if (x == 0.0) {
        return sy ? -1.5707963267948965580 : 1.5707963267948965580;
    }
    if (lm_isinf(x)) {
        if (lm_isinf(y)) {
            z = sx ? 2.356194490192344837 : 0.7853981633974482790;
        } else {
            z = sx ? 3.141592653589793116 : 0.0;
        }
        return sy ? -z : z;
    }
    if (lm_isinf(y)) {
        return sy ? -1.5707963267948965580 : 1.5707963267948965580;
    }
    z = LM(atan)(lm_abs(y / x));
    if (sx) {
        z = 3.141592653589793116 - (z - 1.2246467991473531772e-16);
    }
    return sy ? -z : z;
}

double LM(asin)(double x)
{
    double ax = lm_abs(x);
    lm_dd w;
    double c;
    if (lm_isnan(x) || ax > 1.0) {
        return lm_nan();
    }
    if (ax == 1.0) {
        return lm_copysign(1.5707963267948965580, x);
    }
    if (ax < 7.450580596923828e-09) {
        return x;
    }
    w = lm_mul(lm_two_sum(1.0, -ax), lm_two_sum(1.0, ax));
    c = LM(sqrt)(w.hi);
    c += (w.hi - c * c + w.lo) / (2.0 * c);
    return lm_copysign(LM(atan2)(ax, c), x);
}

double LM(acos)(double x)
{
    double ax = lm_abs(x);
    lm_dd w;
    double c;
    double r;
    if (lm_isnan(x) || ax > 1.0) {
        return lm_nan();
    }
    if (x == 1.0) {
        return 0.0;
    }
    if (x == -1.0) {
        return 3.141592653589793116;
    }
    w = lm_mul(lm_two_sum(1.0, -ax), lm_two_sum(1.0, ax));
    c = LM(sqrt)(w.hi);
    c += (w.hi - c * c + w.lo) / (2.0 * c);
    r = LM(atan2)(c, ax);
    if (lm_bits(x) & LM_SIGN) {
        r = 3.141592653589793116 - (r - 1.2246467991473531772e-16);
    }
    return r;
}

float LM(expf)(float x)
{
    return (float)LM(exp)((double)x);
}

float LM(logf)(float x)
{
    return (float)LM(log)((double)x);
}

float LM(powf)(float x, float y)
{
    return (float)LM(pow)((double)x, (double)y);
}

float LM(tanhf)(float x)
{
    return (float)LM(tanh)((double)x);
}

float LM(sinf)(float x)
{
    return (float)LM(sin)((double)x);
}

float LM(cosf)(float x)
{
    return (float)LM(cos)((double)x);
}

float LM(tanf)(float x)
{
    return (float)LM(tan)((double)x);
}

float LM(atanf)(float x)
{
    return (float)LM(atan)((double)x);
}
