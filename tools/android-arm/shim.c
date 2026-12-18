#include <stdio.h>

extern int main(int argc, char **argv);

__attribute__((visibility("default"))) int salam_android_run(int argc, char **argv)
{
    int r = main(argc, argv);
    fflush(NULL);
    return r;
}
