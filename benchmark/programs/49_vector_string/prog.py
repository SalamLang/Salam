def main():
    n = 1000000
    v = []
    for i in range(n):
        v.append("item_" + str(((i + 1) * 48271) % 2147483647))
    total = ends = has = rising = 0
    for _ in range(5):
        for i in range(len(v)):
            s = v[i]
            total += len(s)
            if s[-1] == "7":
                ends += 1
            if "99" in s:
                has += 1
            if i > 0 and v[i - 1] < s:
                rising += 1
    print(total)
    print(ends)
    print(has)
    print(rising)


main()
