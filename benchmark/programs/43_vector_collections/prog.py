def wrap32(x):
    return (x + 2**31) % 2**32 - 2**31


def main():
    n = 5000000
    v = []
    for i in range(n):
        v.append(i)
    print("push:", len(v))

    total = 0
    for i in range(n):
        total += v[i]
    print("get:", wrap32(total))

    s2 = 0
    for x in v:
        s2 += x
    print("iter:", wrap32(s2))

    w = v.copy()
    print("clone:", len(w))

    e = []
    e.extend(v)
    print("extend:", len(e))

    sl = v[1000:101000]
    print("slice:", len(sl))

    m = []
    for i in range(200000):
        m.insert(len(m), i)
    print("insert_end:", len(m))

    r = []
    for i in range(20000):
        r.append(i)
    for _ in range(5000):
        del r[0]
    print("remove_front:", len(r))


main()
