#include <stdio.h>

int main(void)
{
    for (int i = 0; i < 1000000; i++) {
        fputs("x=", stdout);
        printf("%d", i);
        fputs("; ", stdout);
    }
    fputs("\n", stdout);
    return 0;
}
