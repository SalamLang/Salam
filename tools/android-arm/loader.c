/*
 * Loads an Android library the way an app does, with dlopen, and runs the
 * program in it. With LOADER_NO_CRT it brings its own entry point, because
 * Android 4.0 cannot start the position-independent programs an NDK makes.
 */
#include <dlfcn.h>
#include <stdio.h>

int main(int argc, char **argv)
{
    if (argc < 2) {
        fprintf(stderr, "usage: loader LIB [--load-only]\n");
        return 2;
    }
    void *h = dlopen(argv[1], RTLD_NOW);
    if (h == NULL) {
        fprintf(stderr, "loader: %s\n", dlerror());
        return 125;
    }
    if (argc > 2) {
        return 0;
    }
    int (*run)(int, char **) = (int (*)(int, char **))dlsym(h, "salam_android_run");
    if (run == NULL) {
        fprintf(stderr, "loader: no salam_android_run in %s\n", argv[1]);
        return 126;
    }
    return run(1, argv + 1);
}

#ifdef LOADER_NO_CRT
typedef void (*hook)(void);
extern void __libc_init(void *raw, hook onexit, int (*entry)(int, char **), void *structors);

static hook g_none[2] = {(hook)-1, 0};
static hook *g_structors[3] = {g_none, g_none, g_none};

__attribute__((used)) static void loader_start(void *raw)
{
    __libc_init(raw, 0, main, g_structors);
}

__asm__(".text\n.arm\n.globl _start\n_start:\n    mov r0, sp\n    bic sp, sp, #7\n    blx loader_start\n");
#endif
