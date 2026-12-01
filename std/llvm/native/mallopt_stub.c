/*
 * Salam Programming Language (2018-2026)
 *
 *   +-------------------+
 *   |     S A L A M     |
 *   +-------------------+
 *
 * Designed by Seyyed Ali Mohammadiyeh and the Salam Team
 *
 * Repository: https://github.com/SalamLang/Salam
 *
 */

/*
 * Programs run with --jit are compiled for the default gnu triple and call
 * mallopt. A statically linked musl compiler has no such function, so the JIT
 * symbol table gets this one, which does nothing.
 */

int mallopt(int param, int value);

int mallopt(int param, int value)
{
    (void)param;
    (void)value;
    return 0;
}
