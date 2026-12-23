import sys


def main():
    w = sys.stdout.write
    for i in range(1000000):
        w("x=")
        w(str(i))
        w("; ")
    w("\n")


main()
