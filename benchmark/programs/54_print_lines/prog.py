import sys


def main():
    w = sys.stdout.write
    for i in range(250000):
        w("salam benchmark line\n")
        w(f"{i}\n")
        w(f"{i + 0.25}\n")
        w(f"item {i} of many\n")


main()
