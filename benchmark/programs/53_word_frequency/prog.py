def main():
    words = 200000
    draws = 3000000
    vocab = []
    for i in range(words):
        vocab.append("word" + str(i))
    m = {}
    x = 1
    for _ in range(draws):
        x = (x * 48271) % 2147483647
        a = x % words
        x = (x * 48271) % 2147483647
        b = x % words
        w = vocab[a if a < b else b]
        m[w] = m.get(w, 0) + 1
    best = squares = 0
    for c in m.values():
        if c > best:
            best = c
        squares += c * c
    print(len(m))
    print(best)
    print(squares)


main()
