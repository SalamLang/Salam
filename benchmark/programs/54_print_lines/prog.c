#include <stdio.h>

int main(void)
{
    for (int i = 0; i < 250000; i++) {
        puts("salam benchmark line");
        printf("%d\n", i);
        printf("%.2f\n", i + 0.25);
        printf("item %d of %s\n", i, "many");
    }
    return 0;
}
