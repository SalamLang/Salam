def wrap32(x):
    return (x + 2**31) % 2**32 - 2**31


def main():
    n = 2000000
    m = {}
    for i in range(n):
        m[i] = i * 3
    print("put:", len(m))

    total = 0
    for i in range(n):
        total += m.get(i, 0)
    print("get_hit:", wrap32(total))

    miss = 0
    for i in range(n):
        miss += m.get(i + n, 0)
    print("get_miss:", wrap32(miss))

    hc = 0
    for i in range(n):
        if i in m:
            hc += 1
    print("has:", hc)

    upd = {}
    for i in range(n):
        upd[i] = i
    for i in range(n):
        upd[i] = i + 1
    print("update:", len(upd), upd[10])

    rm = {}
    for i in range(n):
        rm[i] = i
    for i in range(n):
        if i % 2 == 0:
            del rm[i]
    print("remove:", len(rm))

    itc = 0
    for v in m.values():
        itc += v
    print("iter:", wrap32(itc))


main()
