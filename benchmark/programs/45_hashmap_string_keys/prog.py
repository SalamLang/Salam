def wrap32(x):
    return (x + 2**31) % 2**32 - 2**31


def main():
    n = 300000
    m = {}
    for i in range(n):
        m["key_" + str(i)] = i
    print("put:", len(m))

    total = 0
    for i in range(n):
        total += m.get("key_" + str(i), 0)
    print("get:", wrap32(total))

    mc = 0
    for i in range(n):
        mc += m.get("miss_" + str(i), 0)
    print("miss:", wrap32(mc))

    hc = 0
    for i in range(n):
        if "key_" + str(i) in m:
            hc += 1
    print("has:", hc)


main()
