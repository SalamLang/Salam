def main():
    isum = 0
    fsum = 0.0
    for i in range(1000000):
        isum += int(str(i * 7919 - 500000))
        fsum += float(repr(i / 64.0))
    print(isum)
    print(f"{fsum:.2f}")


main()
