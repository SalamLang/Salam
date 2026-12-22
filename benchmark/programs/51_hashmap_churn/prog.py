def key_at(i):
    return (i * 48271) % 2147483647


def main():
    n = 1000000
    m = {}
    for i in range(1, n + 1):
        m[key_at(i)] = i % 1000
    total = 0
    nxt = n + 1
    for _ in range(3):
        for i in range(1, n + 1):
            k = key_at(i)
            v = m.get(k)
            if v is not None:
                m[k] = v + 1
        for i in range(2, n + 1, 2):
            m.pop(key_at(i), None)
        for i in range(2, n + 1, 2):
            m[key_at(i)] = i % 1000
        for _ in range(n // 4):
            m[key_at(nxt)] = 1
            m.pop(key_at(nxt - n // 4), None)
            nxt += 1
        for v in m.values():
            total += v
    print(len(m))
    print(total)


main()
