int zx_state(const char *s) {
    if (s == 0) return 0;
    return s[0] == 0 ? 1 : 2;
}

int zx_second(int n, const char *s) {
    return n * 10 + zx_state(s);
}
