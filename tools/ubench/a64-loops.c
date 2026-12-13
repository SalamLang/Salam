#ifdef UB_CHECK
typedef unsigned long long uint64_t;
#else
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#ifdef _WIN32
#include <windows.h>
static double now(void) {
    LARGE_INTEGER f, c;
    QueryPerformanceFrequency(&f);
    QueryPerformanceCounter(&c);
    return (double)c.QuadPart * 1e6 / (double)f.QuadPart;
}
#else
#include <time.h>
static double now(void) {
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return t.tv_sec * 1e6 + t.tv_nsec / 1e3;
}
#endif
#endif
#define CLOB "cc", "memory", "x0", "x1", "x2", "x3", "x4", "x5", "x6", "x7", "x8", "x9", "x10", "x11", "x12", "x13", "x14", "x15", \
    "d0", "d1", "d2", "d3", "d4", "d5", "d6", "d7", "d16", "d17", "d18", "d19", "d20", "d21", "d22", "d23"
__attribute__((noinline)) static uint64_t k0(void) {
    uint64_t out;
    __asm__ volatile(
        "mov x0, #1\n"
        "mov w1, #0\n"
        "mov x2, #0x8480\n"
        "movk x2, #0x1e, lsl #16\n"
        "1:\n"
        "mov x3, x0\n"
        "mov w4, #0\n"
        "mov x5, #10\n"
        "mov x6, #0xcccd\n"
        "movk x6, #0xc, lsl #16\n"
        "cbz w3, 3f\n"
        "b 9f\n"
        ".p2align 6\n"
        "9:\n"
        "2:\n"
        "umull x7, w6, w3\n"
        "lsr x7, x7, #23\n"
        "msub w3, w7, w5, w3\n"
        "madd x4, x4, x5, x3\n"
        "mov x3, x7\n"
        "cbnz w3, 2b\n"
        "3:\n"
        "mov x3, x1\n"
        "cmp x4, x0\n"
        "csinc x1, x1, x3, ne\n"
        "add x0, x0, #1\n"
        "cmp x0, x2\n"
        "b.le 1b\n"
        "mov %x[out], x1\n"
        : [out] "=r"(out) : : CLOB);
    return out;
}
__attribute__((noinline)) static uint64_t k1(void) {
    uint64_t out;
    __asm__ volatile(
        "mov x0, #1\n"
        "mov w1, #0\n"
        "mov x2, #0x8480\n"
        "movk x2, #0x1e, lsl #16\n"
        "1:\n"
        "mov x3, x0\n"
        "mov w4, #0\n"
        "mov x5, #10\n"
        "mov x6, #0xcccd\n"
        "movk x6, #0xc, lsl #16\n"
        "cbz w3, 3f\n"
        "b 9f\n"
        ".p2align 6\n"
        "9:\n"
        "2:\n"
        "umull x7, w6, w3\n"
        "cmp w3, #9\n"
        "lsr x7, x7, #23\n"
        "msub w3, w7, w5, w3\n"
        "madd x4, x4, x5, x3\n"
        "mov x3, x7\n"
        "b.hi 2b\n"
        "3:\n"
        "mov x3, x1\n"
        "cmp x4, x0\n"
        "csinc x1, x1, x3, ne\n"
        "add x0, x0, #1\n"
        "cmp x0, x2\n"
        "b.le 1b\n"
        "mov %x[out], x1\n"
        : [out] "=r"(out) : : CLOB);
    return out;
}
__attribute__((noinline)) static uint64_t k2(void) {
    uint64_t out;
    __asm__ volatile(
        "mov x0, #1\n"
        "mov w1, #0\n"
        "mov x2, #0x8480\n"
        "movk x2, #0x1e, lsl #16\n"
        "mov x5, #10\n"
        "mov x6, #0xcccd\n"
        "movk x6, #0xc, lsl #16\n"
        "1:\n"
        "mov x3, x0\n"
        "mov w4, #0\n"
        "cbz w3, 3f\n"
        "b 9f\n"
        ".p2align 6\n"
        "9:\n"
        "2:\n"
        "umull x7, w6, w3\n"
        "lsr x7, x7, #23\n"
        "msub w3, w7, w5, w3\n"
        "madd x4, x4, x5, x3\n"
        "mov x3, x7\n"
        "cbnz w3, 2b\n"
        "3:\n"
        "mov x3, x1\n"
        "cmp x4, x0\n"
        "csinc x1, x1, x3, ne\n"
        "add x0, x0, #1\n"
        "cmp x0, x2\n"
        "b.le 1b\n"
        "mov %x[out], x1\n"
        : [out] "=r"(out) : : CLOB);
    return out;
}
__attribute__((noinline)) static uint64_t k3(void) {
    uint64_t out;
    __asm__ volatile(
        "mov x0, #1\n"
        "mov w1, #0\n"
        "mov x2, #0x8480\n"
        "movk x2, #0x1e, lsl #16\n"
        "1:\n"
        "mov x3, x0\n"
        "mov w4, #0\n"
        "mov x5, #10\n"
        "mov x6, #0xcccd\n"
        "movk x6, #0xc, lsl #16\n"
        "cbz w3, 3f\n"
        "b 9f\n"
        ".p2align 6\n"
        "9:\n"
        "2:\n"
        "umull x7, w6, w3\n"
        "lsr x7, x7, #23\n"
        "msub w3, w7, w5, w3\n"
        "madd x4, x4, x5, x3\n"
        "mov x3, x7\n"
        "cbnz w3, 2b\n"
        "3:\n"
        "cmp x4, x0\n"
        "csinc x1, x1, x1, ne\n"
        "add x0, x0, #1\n"
        "cmp x0, x2\n"
        "b.le 1b\n"
        "mov %x[out], x1\n"
        : [out] "=r"(out) : : CLOB);
    return out;
}
__attribute__((noinline)) static uint64_t k4(void) {
    uint64_t out;
    __asm__ volatile(
        "mov x0, #1\n"
        "mov w1, #0\n"
        "mov x2, #0x8480\n"
        "movk x2, #0x1e, lsl #16\n"
        "mov x5, #10\n"
        "mov x6, #0xcccd\n"
        "movk x6, #0xc, lsl #16\n"
        "1:\n"
        "mov x3, x0\n"
        "mov w4, #0\n"
        "cbz w3, 3f\n"
        "b 9f\n"
        ".p2align 6\n"
        "9:\n"
        "2:\n"
        "umull x7, w6, w3\n"
        "cmp w3, #9\n"
        "lsr x7, x7, #23\n"
        "msub w3, w7, w5, w3\n"
        "madd x4, x4, x5, x3\n"
        "mov x3, x7\n"
        "b.hi 2b\n"
        "3:\n"
        "cmp x4, x0\n"
        "csinc x1, x1, x1, ne\n"
        "add x0, x0, #1\n"
        "cmp x0, x2\n"
        "b.le 1b\n"
        "mov %x[out], x1\n"
        : [out] "=r"(out) : : CLOB);
    return out;
}
__attribute__((noinline)) static uint64_t k5(void) {
    uint64_t out;
    __asm__ volatile(
        "mov x0, #1\n"
        "mov w1, #0\n"
        "mov x2, #0x8480\n"
        "movk x2, #0x1e, lsl #16\n"
        "mov w5, #0xcccd\n"
        "movk w5, #0xcccc, lsl #16\n"
        "mov x9, #10\n"
        "1:\n"
        "mov x3, x0\n"
        "mov w4, #0\n"
        "cbz w3, 3f\n"
        "b 9f\n"
        ".p2align 6\n"
        "9:\n"
        "2:\n"
        "mov w6, w3\n"
        "umull x3, w3, w5\n"
        "cmp w6, #9\n"
        "lsr x3, x3, #35\n"
        "msub w7, w3, w9, w6\n"
        "madd x4, x4, x9, x7\n"
        "b.hi 2b\n"
        "3:\n"
        "cmp x4, x0\n"
        "csinc x1, x1, x1, ne\n"
        "add x0, x0, #1\n"
        "cmp x0, x2\n"
        "b.le 1b\n"
        "mov %x[out], x1\n"
        : [out] "=r"(out) : : CLOB);
    return out;
}
__attribute__((noinline)) static uint64_t k6(void) {
    uint64_t out;
    __asm__ volatile(
        "mov x0, #1\n"
        "mov w1, #0\n"
        "mov x2, #0x8480\n"
        "movk x2, #0x1e, lsl #16\n"
        "1:\n"
        "mov x3, x0\n"
        "mov w4, #0\n"
        "mov x5, #10\n"
        "mov x6, #0xcccd\n"
        "movk x6, #0xc, lsl #16\n"
        "cbz w3, 3f\n"
        "b 9f\n"
        ".p2align 6\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "9:\n"
        "2:\n"
        "umull x7, w6, w3\n"
        "lsr x7, x7, #23\n"
        "msub w3, w7, w5, w3\n"
        "madd x4, x4, x5, x3\n"
        "mov x3, x7\n"
        "cbnz w3, 2b\n"
        "3:\n"
        "mov x3, x1\n"
        "cmp x4, x0\n"
        "csinc x1, x1, x3, ne\n"
        "add x0, x0, #1\n"
        "cmp x0, x2\n"
        "b.le 1b\n"
        "mov %x[out], x1\n"
        : [out] "=r"(out) : : CLOB);
    return out;
}
__attribute__((noinline)) static uint64_t k7(void) {
    uint64_t out;
    __asm__ volatile(
        "mov x0, #1\n"
        "mov w1, #0\n"
        "mov x2, #0x8480\n"
        "movk x2, #0x1e, lsl #16\n"
        "1:\n"
        "mov x3, x0\n"
        "mov w4, #0\n"
        "mov x5, #10\n"
        "mov x6, #0xcccd\n"
        "movk x6, #0xc, lsl #16\n"
        "cbz w3, 3f\n"
        "b 9f\n"
        ".p2align 6\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "9:\n"
        "2:\n"
        "umull x7, w6, w3\n"
        "cmp w3, #9\n"
        "lsr x7, x7, #23\n"
        "msub w3, w7, w5, w3\n"
        "madd x4, x4, x5, x3\n"
        "mov x3, x7\n"
        "b.hi 2b\n"
        "3:\n"
        "mov x3, x1\n"
        "cmp x4, x0\n"
        "csinc x1, x1, x3, ne\n"
        "add x0, x0, #1\n"
        "cmp x0, x2\n"
        "b.le 1b\n"
        "mov %x[out], x1\n"
        : [out] "=r"(out) : : CLOB);
    return out;
}
__attribute__((noinline)) static uint64_t k8(void) {
    uint64_t out;
    __asm__ volatile(
        "mov x0, #1\n"
        "mov w1, #0\n"
        "mov x2, #0x8480\n"
        "movk x2, #0x1e, lsl #16\n"
        "mov x5, #10\n"
        "mov x6, #0xcccd\n"
        "movk x6, #0xc, lsl #16\n"
        "1:\n"
        "mov x3, x0\n"
        "mov w4, #0\n"
        "cbz w3, 3f\n"
        "b 9f\n"
        ".p2align 6\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "9:\n"
        "2:\n"
        "umull x7, w6, w3\n"
        "lsr x7, x7, #23\n"
        "msub w3, w7, w5, w3\n"
        "madd x4, x4, x5, x3\n"
        "mov x3, x7\n"
        "cbnz w3, 2b\n"
        "3:\n"
        "mov x3, x1\n"
        "cmp x4, x0\n"
        "csinc x1, x1, x3, ne\n"
        "add x0, x0, #1\n"
        "cmp x0, x2\n"
        "b.le 1b\n"
        "mov %x[out], x1\n"
        : [out] "=r"(out) : : CLOB);
    return out;
}
__attribute__((noinline)) static uint64_t k9(void) {
    uint64_t out;
    __asm__ volatile(
        "mov x0, #1\n"
        "mov w1, #0\n"
        "mov x2, #0x8480\n"
        "movk x2, #0x1e, lsl #16\n"
        "1:\n"
        "mov x3, x0\n"
        "mov w4, #0\n"
        "mov x5, #10\n"
        "mov x6, #0xcccd\n"
        "movk x6, #0xc, lsl #16\n"
        "cbz w3, 3f\n"
        "b 9f\n"
        ".p2align 6\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "9:\n"
        "2:\n"
        "umull x7, w6, w3\n"
        "lsr x7, x7, #23\n"
        "msub w3, w7, w5, w3\n"
        "madd x4, x4, x5, x3\n"
        "mov x3, x7\n"
        "cbnz w3, 2b\n"
        "3:\n"
        "cmp x4, x0\n"
        "csinc x1, x1, x1, ne\n"
        "add x0, x0, #1\n"
        "cmp x0, x2\n"
        "b.le 1b\n"
        "mov %x[out], x1\n"
        : [out] "=r"(out) : : CLOB);
    return out;
}
__attribute__((noinline)) static uint64_t k10(void) {
    uint64_t out;
    __asm__ volatile(
        "mov x0, #1\n"
        "mov w1, #0\n"
        "mov x2, #0x8480\n"
        "movk x2, #0x1e, lsl #16\n"
        "mov x5, #10\n"
        "mov x6, #0xcccd\n"
        "movk x6, #0xc, lsl #16\n"
        "1:\n"
        "mov x3, x0\n"
        "mov w4, #0\n"
        "cbz w3, 3f\n"
        "b 9f\n"
        ".p2align 6\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "9:\n"
        "2:\n"
        "umull x7, w6, w3\n"
        "cmp w3, #9\n"
        "lsr x7, x7, #23\n"
        "msub w3, w7, w5, w3\n"
        "madd x4, x4, x5, x3\n"
        "mov x3, x7\n"
        "b.hi 2b\n"
        "3:\n"
        "cmp x4, x0\n"
        "csinc x1, x1, x1, ne\n"
        "add x0, x0, #1\n"
        "cmp x0, x2\n"
        "b.le 1b\n"
        "mov %x[out], x1\n"
        : [out] "=r"(out) : : CLOB);
    return out;
}
__attribute__((noinline)) static uint64_t k11(void) {
    uint64_t out;
    __asm__ volatile(
        "mov x0, #1\n"
        "mov w1, #0\n"
        "mov x2, #0x8480\n"
        "movk x2, #0x1e, lsl #16\n"
        "mov w5, #0xcccd\n"
        "movk w5, #0xcccc, lsl #16\n"
        "mov x9, #10\n"
        "1:\n"
        "mov x3, x0\n"
        "mov w4, #0\n"
        "cbz w3, 3f\n"
        "b 9f\n"
        ".p2align 6\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "9:\n"
        "2:\n"
        "mov w6, w3\n"
        "umull x3, w3, w5\n"
        "cmp w6, #9\n"
        "lsr x3, x3, #35\n"
        "msub w7, w3, w9, w6\n"
        "madd x4, x4, x9, x7\n"
        "b.hi 2b\n"
        "3:\n"
        "cmp x4, x0\n"
        "csinc x1, x1, x1, ne\n"
        "add x0, x0, #1\n"
        "cmp x0, x2\n"
        "b.le 1b\n"
        "mov %x[out], x1\n"
        : [out] "=r"(out) : : CLOB);
    return out;
}
__attribute__((noinline)) static uint64_t k12(void) {
    uint64_t out;
    __asm__ volatile(
        "mov x0, #1\n"
        "mov w1, #0\n"
        "mov x2, #0x8480\n"
        "movk x2, #0x1e, lsl #16\n"
        "1:\n"
        "mov x3, x0\n"
        "mov w4, #0\n"
        "mov x5, #10\n"
        "mov x6, #0xcccd\n"
        "movk x6, #0xc, lsl #16\n"
        "cbz w3, 3f\n"
        "b 9f\n"
        ".p2align 6\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "9:\n"
        "2:\n"
        "umull x7, w6, w3\n"
        "lsr x7, x7, #23\n"
        "msub w3, w7, w5, w3\n"
        "madd x4, x4, x5, x3\n"
        "mov x3, x7\n"
        "cbnz w3, 2b\n"
        "3:\n"
        "mov x3, x1\n"
        "cmp x4, x0\n"
        "csinc x1, x1, x3, ne\n"
        "add x0, x0, #1\n"
        "cmp x0, x2\n"
        "b.le 1b\n"
        "mov %x[out], x1\n"
        : [out] "=r"(out) : : CLOB);
    return out;
}
__attribute__((noinline)) static uint64_t k13(void) {
    uint64_t out;
    __asm__ volatile(
        "mov x0, #1\n"
        "mov w1, #0\n"
        "mov x2, #0x8480\n"
        "movk x2, #0x1e, lsl #16\n"
        "1:\n"
        "mov x3, x0\n"
        "mov w4, #0\n"
        "mov x5, #10\n"
        "mov x6, #0xcccd\n"
        "movk x6, #0xc, lsl #16\n"
        "cbz w3, 3f\n"
        "b 9f\n"
        ".p2align 6\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "9:\n"
        "2:\n"
        "umull x7, w6, w3\n"
        "cmp w3, #9\n"
        "lsr x7, x7, #23\n"
        "msub w3, w7, w5, w3\n"
        "madd x4, x4, x5, x3\n"
        "mov x3, x7\n"
        "b.hi 2b\n"
        "3:\n"
        "mov x3, x1\n"
        "cmp x4, x0\n"
        "csinc x1, x1, x3, ne\n"
        "add x0, x0, #1\n"
        "cmp x0, x2\n"
        "b.le 1b\n"
        "mov %x[out], x1\n"
        : [out] "=r"(out) : : CLOB);
    return out;
}
__attribute__((noinline)) static uint64_t k14(void) {
    uint64_t out;
    __asm__ volatile(
        "mov x0, #1\n"
        "mov w1, #0\n"
        "mov x2, #0x8480\n"
        "movk x2, #0x1e, lsl #16\n"
        "mov x5, #10\n"
        "mov x6, #0xcccd\n"
        "movk x6, #0xc, lsl #16\n"
        "1:\n"
        "mov x3, x0\n"
        "mov w4, #0\n"
        "cbz w3, 3f\n"
        "b 9f\n"
        ".p2align 6\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "9:\n"
        "2:\n"
        "umull x7, w6, w3\n"
        "lsr x7, x7, #23\n"
        "msub w3, w7, w5, w3\n"
        "madd x4, x4, x5, x3\n"
        "mov x3, x7\n"
        "cbnz w3, 2b\n"
        "3:\n"
        "mov x3, x1\n"
        "cmp x4, x0\n"
        "csinc x1, x1, x3, ne\n"
        "add x0, x0, #1\n"
        "cmp x0, x2\n"
        "b.le 1b\n"
        "mov %x[out], x1\n"
        : [out] "=r"(out) : : CLOB);
    return out;
}
__attribute__((noinline)) static uint64_t k15(void) {
    uint64_t out;
    __asm__ volatile(
        "mov x0, #1\n"
        "mov w1, #0\n"
        "mov x2, #0x8480\n"
        "movk x2, #0x1e, lsl #16\n"
        "1:\n"
        "mov x3, x0\n"
        "mov w4, #0\n"
        "mov x5, #10\n"
        "mov x6, #0xcccd\n"
        "movk x6, #0xc, lsl #16\n"
        "cbz w3, 3f\n"
        "b 9f\n"
        ".p2align 6\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "9:\n"
        "2:\n"
        "umull x7, w6, w3\n"
        "lsr x7, x7, #23\n"
        "msub w3, w7, w5, w3\n"
        "madd x4, x4, x5, x3\n"
        "mov x3, x7\n"
        "cbnz w3, 2b\n"
        "3:\n"
        "cmp x4, x0\n"
        "csinc x1, x1, x1, ne\n"
        "add x0, x0, #1\n"
        "cmp x0, x2\n"
        "b.le 1b\n"
        "mov %x[out], x1\n"
        : [out] "=r"(out) : : CLOB);
    return out;
}
__attribute__((noinline)) static uint64_t k16(void) {
    uint64_t out;
    __asm__ volatile(
        "mov x0, #1\n"
        "mov w1, #0\n"
        "mov x2, #0x8480\n"
        "movk x2, #0x1e, lsl #16\n"
        "mov x5, #10\n"
        "mov x6, #0xcccd\n"
        "movk x6, #0xc, lsl #16\n"
        "1:\n"
        "mov x3, x0\n"
        "mov w4, #0\n"
        "cbz w3, 3f\n"
        "b 9f\n"
        ".p2align 6\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "9:\n"
        "2:\n"
        "umull x7, w6, w3\n"
        "cmp w3, #9\n"
        "lsr x7, x7, #23\n"
        "msub w3, w7, w5, w3\n"
        "madd x4, x4, x5, x3\n"
        "mov x3, x7\n"
        "b.hi 2b\n"
        "3:\n"
        "cmp x4, x0\n"
        "csinc x1, x1, x1, ne\n"
        "add x0, x0, #1\n"
        "cmp x0, x2\n"
        "b.le 1b\n"
        "mov %x[out], x1\n"
        : [out] "=r"(out) : : CLOB);
    return out;
}
__attribute__((noinline)) static uint64_t k17(void) {
    uint64_t out;
    __asm__ volatile(
        "mov x0, #1\n"
        "mov w1, #0\n"
        "mov x2, #0x8480\n"
        "movk x2, #0x1e, lsl #16\n"
        "mov w5, #0xcccd\n"
        "movk w5, #0xcccc, lsl #16\n"
        "mov x9, #10\n"
        "1:\n"
        "mov x3, x0\n"
        "mov w4, #0\n"
        "cbz w3, 3f\n"
        "b 9f\n"
        ".p2align 6\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "nop\n"
        "9:\n"
        "2:\n"
        "mov w6, w3\n"
        "umull x3, w3, w5\n"
        "cmp w6, #9\n"
        "lsr x3, x3, #35\n"
        "msub w7, w3, w9, w6\n"
        "madd x4, x4, x9, x7\n"
        "b.hi 2b\n"
        "3:\n"
        "cmp x4, x0\n"
        "csinc x1, x1, x1, ne\n"
        "add x0, x0, #1\n"
        "cmp x0, x2\n"
        "b.le 1b\n"
        "mov %x[out], x1\n"
        : [out] "=r"(out) : : CLOB);
    return out;
}
uint64_t (*const kern[])(void) = {k0, k1, k2, k3, k4, k5, k6, k7, k8, k9, k10, k11, k12, k13, k14, k15, k16, k17};
static const char *const names[] = {"cur@0", "oldtest@0", "hoist@0", "cinc@0", "all@0", "llvm@0", "cur@20", "oldtest@20", "hoist@20", "cinc@20", "all@20", "llvm@20", "cur@44", "oldtest@44", "hoist@44", "cinc@44", "all@44", "llvm@44"};

#ifndef UB_CHECK
#define REPS 25
static int cmp(const void *a, const void *b) {
    double x = *(const double *)a, y = *(const double *)b;
    return x < y ? -1 : x > y;
}
int main(void) {
    enum { N = sizeof(kern) / sizeof(kern[0]) };
    static double t[N][REPS];
    uint64_t res[N];
    for (int r = 0; r < REPS; r++) {
        for (int k = 0; k < N; k++) {
            int i = (k + r) % N;
            double a = now();
            res[i] = kern[i]();
            t[i][r] = now() - a;
        }
    }
    for (int i = 0; i < N; i++) {
        qsort(t[i], REPS, sizeof(double), cmp);
        printf("%-20s min %9.0f med %9.0f result %llu\n", names[i], t[i][0], t[i][REPS / 2], (unsigned long long)res[i]);
    }
    return 0;
}
#endif
