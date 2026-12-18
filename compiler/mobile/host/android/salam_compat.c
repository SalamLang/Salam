#include <stdarg.h>
#include <stdlib.h>
#include <signal.h>
#include <string.h>

extern int __cxa_atexit(void (*)(void *), void *, void *);
extern __sighandler_t bsd_signal(int, __sighandler_t);
extern int vfdprintf(int, const char *, va_list);

__attribute__((visibility("hidden"))) void *__dso_handle = &__dso_handle;

__attribute__((visibility("hidden"))) double atof(const char *s) { return strtod(s, (char **)0); }
__attribute__((visibility("hidden"))) int sigemptyset(sigset_t *set) { memset(set, 0, sizeof(*set)); return 0; }
__attribute__((visibility("hidden"))) int atexit(void (*fn)(void)) { return __cxa_atexit((void (*)(void *))fn, 0, __dso_handle); }
__attribute__((visibility("hidden"))) __sighandler_t signal(int sig, __sighandler_t h) { return bsd_signal(sig, h); }
__attribute__((visibility("hidden"))) int dprintf(int fd, const char *fmt, ...) {
    va_list ap;
    va_start(ap, fmt);
    int n = vfdprintf(fd, fmt, ap);
    va_end(ap);
    return n;
}
#include "salam_mmap64.c"
