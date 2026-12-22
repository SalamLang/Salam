def wrap32(x):
    return (x + 2**31) % 2**32 - 2**31


def main():
    n = 300000
    keys = []
    miss = []
    for i in range(n):
        keys.append("key_" + str(i))
        miss.append("miss_" + str(i))

    m = {}
    for i in range(n):
        m[keys[i]] = i
    print("put:", len(m))

    total = 0
    for k in keys:
        total += m.get(k, 0)
    print("get:", wrap32(total))

    mc = 0
    for k in miss:
        mc += m.get(k, 0)
    print("miss:", wrap32(mc))

    hc = 0
    for k in keys:
        if k in m:
            hc += 1
    print("has:", hc)


main()
