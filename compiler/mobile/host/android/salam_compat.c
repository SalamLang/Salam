#include <stdlib.h>
#include <signal.h>
#include <string.h>
#include <errno.h>
#include <sys/mman.h>

extern int __cxa_atexit(void (*)(void *), void *, void *);
extern __sighandler_t bsd_signal(int, __sighandler_t);

__attribute__((visibility("hidden"))) void *__dso_handle = &__dso_handle;

__attribute__((visibility("hidden"))) double atof(const char *s) { return strtod(s, (char **)0); }
__attribute__((visibility("hidden"))) int sigemptyset(sigset_t *set) { memset(set, 0, sizeof(*set)); return 0; }
__attribute__((visibility("hidden"))) int atexit(void (*fn)(void)) { return __cxa_atexit((void (*)(void *))fn, 0, __dso_handle); }
__attribute__((visibility("hidden"))) __sighandler_t signal(int sig, __sighandler_t h) { return bsd_signal(sig, h); }
extern void *__salam_mmap(void *, size_t, int, int, int, long) __asm__("mmap");

__attribute__((visibility("hidden"))) void *mmap64(void *addr, size_t size, int prot, int flags, int fd, off64_t offset) {
    if (offset < 0 || offset > 0x7fffffff) { errno = EOVERFLOW; return MAP_FAILED; }
    return __salam_mmap(addr, size, prot, flags, fd, (long)offset);
}
