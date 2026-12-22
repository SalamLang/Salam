def main():
    n = 5000000
    a = [(i * 48271) % 1000003 for i in range(n)]
    seq = strided = scattered = 0
    for _ in range(4):
        for x in a:
            seq += x
        for s in range(16):
            for i in range(s, n, 16):
                strided += a[i]
        for i in range(n):
            scattered += a[((i + 1) * 48271) % n]
        for i in range(n // 2):
            a[i] = (a[i] + a[n - 1 - i]) % 1000003
    print(seq)
    print(strided)
    print(scattered)


main()
