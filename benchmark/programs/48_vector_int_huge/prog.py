def main():
    n = 5000000
    pushed = popped = final = 0
    for r in range(4):
        v = []
        for i in range(n):
            v.append(((i + r) * 48271) % 1000003)
        for x in v:
            pushed += x
        for i in range(len(v)):
            v[i] = (v[i] * 3 + 1) % 1000003
        for _ in range(n // 2):
            popped += v.pop()
        for i in range(n // 2):
            v.append(i % 1000)
        for x in v:
            final += x
    print(pushed)
    print(popped)
    print(final)


main()
