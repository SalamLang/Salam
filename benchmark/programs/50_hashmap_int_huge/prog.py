def key_at(i):
    return (i * 48271) % 2147483647


def main():
    n = 2000000
    m = {}
    for i in range(1, n + 1):
        m[key_at(i)] = i
    total = hits = 0
    for _ in range(2):
        for i in range(1, n + 1):
            v = m.get(key_at(i))
            if v is not None:
                total += v
        for i in range(1, 2 * n + 1):
            if key_at(i) in m:
                hits += 1
    print(len(m))
    print(total)
    print(hits)


main()
