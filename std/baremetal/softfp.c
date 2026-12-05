#include <stdint.h>

#ifdef SALAM_SOFTFP_TEST
#  define SF(n) sf_##n
#else
#  define SF(n) __##n
#endif

typedef uint32_t sf_u32;
typedef uint64_t sf_u64;

#define SF_NAN64 0x7FF8000000000000ull
#define SF_NAN32 0x7FC00000u

static int sf_clz64(sf_u64 x)
{
    int n = 0;
    if ((x >> 32) == 0) {
        n += 32;
        x <<= 32;
    }
    if ((x >> 48) == 0) {
        n += 16;
        x <<= 16;
    }
    if ((x >> 56) == 0) {
        n += 8;
        x <<= 8;
    }
    if ((x >> 60) == 0) {
        n += 4;
        x <<= 4;
    }
    if ((x >> 62) == 0) {
        n += 2;
        x <<= 2;
    }
    if ((x >> 63) == 0) {
        n += 1;
    }
    return n;
}

static void sf_mul64(sf_u64 a, sf_u64 b, sf_u64 *hi, sf_u64 *lo)
{
    sf_u64 a0 = a & 0xFFFFFFFFull, a1 = a >> 32;
    sf_u64 b0 = b & 0xFFFFFFFFull, b1 = b >> 32;
    sf_u64 p00 = a0 * b0, p01 = a0 * b1, p10 = a1 * b0, p11 = a1 * b1;
    sf_u64 mid = (p00 >> 32) + (p01 & 0xFFFFFFFFull) + (p10 & 0xFFFFFFFFull);
    *lo = (p00 & 0xFFFFFFFFull) | (mid << 32);
    *hi = p11 + (p01 >> 32) + (p10 >> 32) + (mid >> 32);
}

static sf_u64 sf_shr_sticky(sf_u64 m, int sh)
{
    if (sh <= 0) {
        return m;
    }
    if (sh >= 64) {
        return m != 0;
    }
    return (m >> sh) | ((m & ((1ull << sh) - 1)) != 0);
}

static sf_u64 sf_pack64(sf_u32 sign, int e, sf_u64 m)
{
    sf_u64 bits;
    if (e >= 2047) {
        return ((sf_u64)sign << 63) | 0x7FF0000000000000ull;
    }
    int sub = 0;
    if (e <= 0) {
        m = sf_shr_sticky(m, 1 - e);
        e = 0;
        sub = 1;
    }
    sf_u64 frac = m >> 11;
    sf_u64 rem = m & 0x7FF;
    if (rem > 0x400 || (rem == 0x400 && (frac & 1))) {
        frac++;
    }
    bits = (sub ? 0 : ((sf_u64)(e - 1) << 52)) + frac;
    if (bits >= 0x7FF0000000000000ull) {
        bits = 0x7FF0000000000000ull;
    }
    return ((sf_u64)sign << 63) | bits;
}

static sf_u32 sf_pack32(sf_u32 sign, int e, sf_u64 m)
{
    sf_u32 bits;
    if (e >= 255) {
        return (sign << 31) | 0x7F800000u;
    }
    int sub = 0;
    if (e <= 0) {
        m = sf_shr_sticky(m, 1 - e);
        e = 0;
        sub = 1;
    }
    sf_u64 frac = m >> 40;
    sf_u64 rem = m & 0xFFFFFFFFFFull;
    if (rem > 0x8000000000ull || (rem == 0x8000000000ull && (frac & 1))) {
        frac++;
    }
    bits = (sub ? 0u : ((sf_u32)(e - 1) << 23)) + (sf_u32)frac;
    if (bits >= 0x7F800000u) {
        bits = 0x7F800000u;
    }
    return (sign << 31) | bits;
}

typedef struct {
    sf_u32 sign;
    int e;
    sf_u64 m;
    int kind;
} sf_val;

static sf_val sf_unpack64(sf_u64 x)
{
    sf_val v;
    v.sign = (sf_u32)(x >> 63);
    int ex = (int)((x >> 52) & 0x7FF);
    sf_u64 fr = x & 0xFFFFFFFFFFFFFull;
    v.e = ex;
    v.m = fr;
    if (ex == 0x7FF) {
        v.kind = fr ? 3 : 2;
    } else if (ex == 0) {
        if (fr == 0) {
            v.kind = 1;
        } else {
            v.kind = 0;
            v.e = 1;
            int sh = sf_clz64(fr) - 11;
            v.m = fr << sh;
            v.e -= sh;
        }
    } else {
        v.kind = 0;
        v.m = fr | (1ull << 52);
    }
    return v;
}

static sf_val sf_unpack32(sf_u32 x)
{
    sf_val v;
    v.sign = x >> 31;
    int ex = (int)((x >> 23) & 0xFF);
    sf_u64 fr = x & 0x7FFFFFu;
    v.e = ex;
    v.m = fr;
    if (ex == 0xFF) {
        v.kind = fr ? 3 : 2;
    } else if (ex == 0) {
        if (fr == 0) {
            v.kind = 1;
        } else {
            v.kind = 0;
            v.e = 1;
            int sh = sf_clz64(fr) - 40;
            v.m = fr << sh;
            v.e -= sh;
        }
    } else {
        v.kind = 0;
        v.m = fr | (1ull << 23);
    }
    return v;
}

static sf_u64 sf_addsub64(sf_u64 a, sf_u64 b, int sub)
{
    sf_val x = sf_unpack64(a), y = sf_unpack64(b);
    if (sub) {
        y.sign ^= 1;
    }
    if (x.kind == 3 || y.kind == 3) {
        return SF_NAN64;
    }
    if (x.kind == 2) {
        if (y.kind == 2 && x.sign != y.sign) {
            return SF_NAN64;
        }
        return ((sf_u64)x.sign << 63) | 0x7FF0000000000000ull;
    }
    if (y.kind == 2) {
        return ((sf_u64)y.sign << 63) | 0x7FF0000000000000ull;
    }
    if (x.kind == 1 && y.kind == 1) {
        return (sf_u64)(x.sign & y.sign) << 63;
    }
    if (x.kind == 1) {
        return sf_pack64(y.sign, y.e, y.m << 11);
    }
    if (y.kind == 1) {
        sf_u64 m = x.m << 11;
        return sf_pack64(x.sign, x.e, m);
    }
    sf_u64 ma = x.m << 10, mb = y.m << 10;
    int ea = x.e, eb = y.e;
    sf_u32 sa = x.sign, sb = y.sign;
    if (ea < eb || (ea == eb && ma < mb)) {
        sf_u64 t = ma;
        ma = mb;
        mb = t;
        int te = ea;
        ea = eb;
        eb = te;
        sf_u32 ts = sa;
        sa = sb;
        sb = ts;
    }
    mb = sf_shr_sticky(mb, ea - eb);
    sf_u64 m;
    if (sa == sb) {
        m = ma + mb;
    } else {
        m = ma - mb;
        if (m == 0) {
            return 0;
        }
    }
    int e = ea + 1;
    int lz = sf_clz64(m);
    m <<= lz;
    e -= lz;
    return sf_pack64(sa, e, m);
}

sf_u64 SF(adddf3)(sf_u64 a, sf_u64 b)
{
    return sf_addsub64(a, b, 0);
}

sf_u64 SF(subdf3)(sf_u64 a, sf_u64 b)
{
    return sf_addsub64(a, b, 1);
}

sf_u64 SF(muldf3)(sf_u64 a, sf_u64 b)
{
    sf_val x = sf_unpack64(a), y = sf_unpack64(b);
    sf_u32 s = x.sign ^ y.sign;
    if (x.kind == 3 || y.kind == 3) {
        return SF_NAN64;
    }
    if (x.kind == 2 || y.kind == 2) {
        if (x.kind == 1 || y.kind == 1) {
            return SF_NAN64;
        }
        return ((sf_u64)s << 63) | 0x7FF0000000000000ull;
    }
    if (x.kind == 1 || y.kind == 1) {
        return (sf_u64)s << 63;
    }
    sf_u64 hi, lo;
    sf_mul64(x.m << 11, y.m << 11, &hi, &lo);
    int e = x.e + y.e - 1022;
    if ((hi >> 63) == 0) {
        hi = (hi << 1) | (lo >> 63);
        lo <<= 1;
        e--;
    }
    hi |= lo != 0;
    return sf_pack64(s, e, hi);
}

sf_u64 SF(divdf3)(sf_u64 a, sf_u64 b)
{
    sf_val x = sf_unpack64(a), y = sf_unpack64(b);
    sf_u32 s = x.sign ^ y.sign;
    if (x.kind == 3 || y.kind == 3) {
        return SF_NAN64;
    }
    if (x.kind == 2) {
        if (y.kind == 2) {
            return SF_NAN64;
        }
        return ((sf_u64)s << 63) | 0x7FF0000000000000ull;
    }
    if (y.kind == 2) {
        return (sf_u64)s << 63;
    }
    if (y.kind == 1) {
        if (x.kind == 1) {
            return SF_NAN64;
        }
        return ((sf_u64)s << 63) | 0x7FF0000000000000ull;
    }
    if (x.kind == 1) {
        return (sf_u64)s << 63;
    }
    sf_u64 r = x.m, d = y.m, q = 0;
    int e = x.e - y.e + 1023;
    if (r < d) {
        r <<= 1;
        e--;
    }
    for (int i = 0; i < 64; i++) {
        q <<= 1;
        if (r >= d) {
            r -= d;
            q |= 1;
        }
        r <<= 1;
    }
    q |= r != 0;
    return sf_pack64(s, e, q);
}

sf_u64 SF(extendsfdf2)(sf_u32 a)
{
    sf_val x = sf_unpack32(a);
    if (x.kind == 3) {
        return SF_NAN64;
    }
    if (x.kind == 2) {
        return ((sf_u64)x.sign << 63) | 0x7FF0000000000000ull;
    }
    if (x.kind == 1) {
        return (sf_u64)x.sign << 63;
    }
    sf_u64 m = x.m << 40;
    return sf_pack64(x.sign, x.e + 896, m);
}

sf_u32 SF(truncdfsf2)(sf_u64 a)
{
    sf_val x = sf_unpack64(a);
    if (x.kind == 3) {
        return SF_NAN32;
    }
    if (x.kind == 2) {
        return (x.sign << 31) | 0x7F800000u;
    }
    if (x.kind == 1) {
        return x.sign << 31;
    }
    sf_u64 m = x.m << 11;
    return sf_pack32(x.sign, x.e - 896, m);
}

static sf_u64 sf_from_u64(sf_u64 v, sf_u32 sign)
{
    if (v == 0) {
        return 0;
    }
    int lz = sf_clz64(v);
    sf_u64 m = v << lz;
    return sf_pack64(sign, 1023 + 63 - lz, m);
}

sf_u64 SF(floatundidf)(sf_u64 v)
{
    return sf_from_u64(v, 0);
}

sf_u64 SF(floatdidf)(int64_t v)
{
    if (v < 0) {
        return sf_from_u64((sf_u64)0 - (sf_u64)v, 1);
    }
    return sf_from_u64((sf_u64)v, 0);
}

sf_u64 SF(floatsidf)(int32_t v)
{
    return SF(floatdidf)((int64_t)v);
}

sf_u64 SF(floatunsidf)(sf_u32 v)
{
    return sf_from_u64(v, 0);
}

static sf_u32 sf_f32_from_u64(sf_u64 v, sf_u32 sign)
{
    if (v == 0) {
        return 0;
    }
    int lz = sf_clz64(v);
    return sf_pack32(sign, 127 + 63 - lz, v << lz);
}

sf_u32 SF(floatsisf)(int32_t v)
{
    if (v < 0) {
        return sf_f32_from_u64((sf_u64)0 - (sf_u64)(int64_t)v, 1);
    }
    return sf_f32_from_u64((sf_u64)v, 0);
}

sf_u32 SF(floatunsisf)(sf_u32 v)
{
    return sf_f32_from_u64(v, 0);
}

sf_u32 SF(floatdisf)(int64_t v)
{
    if (v < 0) {
        return sf_f32_from_u64((sf_u64)0 - (sf_u64)v, 1);
    }
    return sf_f32_from_u64((sf_u64)v, 0);
}

sf_u32 SF(floatundisf)(sf_u64 v)
{
    return sf_f32_from_u64(v, 0);
}

static sf_u64 sf_to_u64(sf_u64 a, sf_u32 *neg, int *nan)
{
    sf_val x = sf_unpack64(a);
    *neg = x.sign;
    *nan = 0;
    if (x.kind == 3) {
        *nan = 1;
        return 0;
    }
    if (x.kind == 1) {
        return 0;
    }
    if (x.kind == 2) {
        return ~0ull;
    }
    int sh = x.e - 1023 - 52;
    if (x.e < 1023) {
        return 0;
    }
    if (sh >= 12) {
        return ~0ull;
    }
    if (sh >= 0) {
        return x.m << sh;
    }
    return x.m >> (-sh);
}

int32_t SF(fixdfsi)(sf_u64 a)
{
    sf_u32 neg;
    int nan;
    sf_u64 v = sf_to_u64(a, &neg, &nan);
    if (nan) {
        return 0;
    }
    if (neg) {
        return v >= 0x80000000ull ? (int32_t)0x80000000u : -(int32_t)v;
    }
    return v >= 0x7FFFFFFFull ? 0x7FFFFFFF : (int32_t)v;
}

sf_u32 SF(fixunsdfsi)(sf_u64 a)
{
    sf_u32 neg;
    int nan;
    sf_u64 v = sf_to_u64(a, &neg, &nan);
    if (nan || neg) {
        return 0;
    }
    return v >= 0xFFFFFFFFull ? 0xFFFFFFFFu : (sf_u32)v;
}

int64_t SF(fixdfdi)(sf_u64 a)
{
    sf_u32 neg;
    int nan;
    sf_u64 v = sf_to_u64(a, &neg, &nan);
    if (nan) {
        return 0;
    }
    if (neg) {
        return v >= 0x8000000000000000ull ? (int64_t)0x8000000000000000ull : -(int64_t)v;
    }
    return v >= 0x7FFFFFFFFFFFFFFFull ? 0x7FFFFFFFFFFFFFFFll : (int64_t)v;
}

sf_u64 SF(fixunsdfdi)(sf_u64 a)
{
    sf_u32 neg;
    int nan;
    sf_u64 v = sf_to_u64(a, &neg, &nan);
    if (nan || neg) {
        return 0;
    }
    return v;
}

static int sf_cmp64(sf_u64 a, sf_u64 b, int unordered)
{
    sf_val x = sf_unpack64(a), y = sf_unpack64(b);
    if (x.kind == 3 || y.kind == 3) {
        return unordered;
    }
    if (x.kind == 1 && y.kind == 1) {
        return 0;
    }
    sf_u64 ma = a & 0x7FFFFFFFFFFFFFFFull, mb = b & 0x7FFFFFFFFFFFFFFFull;
    if (x.sign != y.sign) {
        return x.sign ? -1 : 1;
    }
    if (ma == mb) {
        return 0;
    }
    int r = ma < mb ? -1 : 1;
    return x.sign ? -r : r;
}

int SF(eqdf2)(sf_u64 a, sf_u64 b)
{
    return sf_cmp64(a, b, 1);
}

int SF(nedf2)(sf_u64 a, sf_u64 b)
{
    return sf_cmp64(a, b, 1);
}

int SF(ltdf2)(sf_u64 a, sf_u64 b)
{
    return sf_cmp64(a, b, 1);
}

int SF(ledf2)(sf_u64 a, sf_u64 b)
{
    return sf_cmp64(a, b, 1);
}

int SF(gtdf2)(sf_u64 a, sf_u64 b)
{
    return sf_cmp64(a, b, -1);
}

int SF(gedf2)(sf_u64 a, sf_u64 b)
{
    return sf_cmp64(a, b, -1);
}

int SF(unorddf2)(sf_u64 a, sf_u64 b)
{
    return (sf_unpack64(a).kind == 3) | (sf_unpack64(b).kind == 3);
}

sf_u32 SF(addsf3)(sf_u32 a, sf_u32 b)
{
    return SF(truncdfsf2)(SF(adddf3)(SF(extendsfdf2)(a), SF(extendsfdf2)(b)));
}

sf_u32 SF(subsf3)(sf_u32 a, sf_u32 b)
{
    return SF(truncdfsf2)(SF(subdf3)(SF(extendsfdf2)(a), SF(extendsfdf2)(b)));
}

sf_u32 SF(mulsf3)(sf_u32 a, sf_u32 b)
{
    return SF(truncdfsf2)(SF(muldf3)(SF(extendsfdf2)(a), SF(extendsfdf2)(b)));
}

sf_u32 SF(divsf3)(sf_u32 a, sf_u32 b)
{
    return SF(truncdfsf2)(SF(divdf3)(SF(extendsfdf2)(a), SF(extendsfdf2)(b)));
}

int SF(eqsf2)(sf_u32 a, sf_u32 b)
{
    return SF(eqdf2)(SF(extendsfdf2)(a), SF(extendsfdf2)(b));
}

int SF(nesf2)(sf_u32 a, sf_u32 b)
{
    return SF(nedf2)(SF(extendsfdf2)(a), SF(extendsfdf2)(b));
}

int SF(ltsf2)(sf_u32 a, sf_u32 b)
{
    return SF(ltdf2)(SF(extendsfdf2)(a), SF(extendsfdf2)(b));
}

int SF(lesf2)(sf_u32 a, sf_u32 b)
{
    return SF(ledf2)(SF(extendsfdf2)(a), SF(extendsfdf2)(b));
}

int SF(gtsf2)(sf_u32 a, sf_u32 b)
{
    return SF(gtdf2)(SF(extendsfdf2)(a), SF(extendsfdf2)(b));
}

int SF(gesf2)(sf_u32 a, sf_u32 b)
{
    return SF(gedf2)(SF(extendsfdf2)(a), SF(extendsfdf2)(b));
}

int SF(unordsf2)(sf_u32 a, sf_u32 b)
{
    return SF(unorddf2)(SF(extendsfdf2)(a), SF(extendsfdf2)(b));
}

int32_t SF(fixsfsi)(sf_u32 a)
{
    return SF(fixdfsi)(SF(extendsfdf2)(a));
}

sf_u32 SF(fixunssfsi)(sf_u32 a)
{
    return SF(fixunsdfsi)(SF(extendsfdf2)(a));
}

int64_t SF(fixsfdi)(sf_u32 a)
{
    return SF(fixdfdi)(SF(extendsfdf2)(a));
}

sf_u64 SF(fixunssfdi)(sf_u32 a)
{
    return SF(fixunsdfdi)(SF(extendsfdf2)(a));
}
