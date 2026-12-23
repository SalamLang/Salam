#include <cstdio>
#include <iostream>

int main()
{
    std::ios::sync_with_stdio(false);
    std::cout.setf(std::ios::fixed);
    std::cout.precision(2);
    for (int i = 0; i < 250000; i++) {
        std::cout << "salam benchmark line\n";
        std::cout << i << '\n';
        std::cout << i + 0.25 << '\n';
        std::cout << "item " << i << " of " << "many" << '\n';
    }
    return 0;
}
