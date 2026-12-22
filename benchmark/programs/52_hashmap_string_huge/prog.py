def main():
    n = 1000000
    keys = []
    miss = []
    for i in range(n):
        x = str(((i + 1) * 48271) % 2147483647)
        keys.append("key_" + x)
        miss.append("miss_" + x)
    m = {}
    for i in range(n):
        m[keys[i]] = i
    total = hits = 0
    for _ in range(2):
        for k in keys:
            v = m.get(k)
            if v is not None:
                total += v
        for k in miss:
            if k in m:
                hits += 1
    print(len(m))
    print(total)
    print(hits)


main()
