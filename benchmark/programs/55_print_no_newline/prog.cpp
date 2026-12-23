#include <iostream>

int main()
{
    std::ios::sync_with_stdio(false);
    for (int i = 0; i < 1000000; i++)
        std::cout << "x=" << i << "; ";
    std::cout << '\n';
    return 0;
}
