#!/usr/bin/env python3
import struct
import sys

from unicorn import Uc, UcError, UC_ARCH_RISCV, UC_MODE_RISCV32, UC_MODE_RISCV64, UC_HOOK_CODE
from unicorn import UC_PROT_ALL
from unicorn.riscv_const import UC_RISCV_REG_PC, UC_RISCV_REG_SP, UC_RISCV_REG_MSTATUS


def load(path):
    data = open(path, "rb").read()
    if data[:4] != b"\x7fELF":
        raise SystemExit("not an ELF file")
    is64 = data[4] == 2
    if is64:
        entry, phoff = struct.unpack_from("<QQ", data, 24)
        phentsize, phnum = struct.unpack_from("<HH", data, 54)
    else:
        entry, phoff = struct.unpack_from("<II", data, 24)[0], struct.unpack_from("<I", data, 28)[0]
        phentsize, phnum = struct.unpack_from("<HH", data, 42)
    segs = []
    for i in range(phnum):
        off = phoff + i * phentsize
        if is64:
            ptype, flags, poff, vaddr, paddr, filesz, memsz, align = struct.unpack_from("<IIQQQQQQ", data, off)
        else:
            ptype, poff, vaddr, paddr, filesz, memsz, flags, align = struct.unpack_from("<IIIIIIII", data, off)
        if ptype == 1:
            segs.append((vaddr, data[poff:poff + filesz], memsz))
    return is64, entry, segs


class Board:
    def __init__(self, kind):
        self.kind = kind
        self.out = bytearray()
        self.ticks = 0
        self.regs = {}
        self.done = None

    def uart_putc(self, value):
        self.out.append(value & 255)
        sys.stdout.buffer.write(bytes([value & 255]))
        sys.stdout.buffer.flush()

    def read(self, uc, offset, size, user, base):
        if self.kind == "esp32c3":
            if base == 0x60000000:
                if offset == 0x1C:
                    return 0
                return 0
            if base == 0x60023000:
                if offset == 0x04:
                    return 1 << 29
                if offset == 0x44:
                    self.ticks += 16000
                    return self.ticks & 0xFFFFFFFF
                if offset == 0x40:
                    return (self.ticks >> 32) & 0xFFFFF
                return 0
            if base == 0x60004000:
                return self.regs.get((base, offset), 0)
            return self.regs.get((base, offset), 0)
        if offset == 5:
            return 0x60
        return 0

    def write(self, uc, offset, size, value, user, base):
        if self.kind == "esp32c3":
            if base == 0x60000000 and offset == 0:
                self.uart_putc(value)
                return
            self.regs[(base, offset)] = value
            return
        if base == 0x10000000 and offset == 0:
            self.uart_putc(value)
            return
        if base == 0x100000:
            self.done = value & 0xFFFF
            uc.emu_stop()


def main():
    if len(sys.argv) < 3:
        raise SystemExit("usage: run_elf.py esp32c3|virt IMAGE.elf [max-instructions]")
    kind = sys.argv[1]
    is64, entry, segs = load(sys.argv[2])
    limit = int(sys.argv[3]) if len(sys.argv) > 3 else 200_000_000
    uc = Uc(UC_ARCH_RISCV, UC_MODE_RISCV64 if is64 else UC_MODE_RISCV32)
    board = Board(kind)
    regions = {
        "esp32c3": [(0x60000000, 0x1000), (0x60004000, 0x1000), (0x60008000, 0x1000), (0x60009000, 0x1000), (0x6001F000, 0x1000), (0x60020000, 0x1000), (0x60023000, 0x1000)],
        "virt": [(0x10000000, 0x1000), (0x100000, 0x1000)],
    }[kind]
    for base, size in regions:
        uc.mmio_map(base, size,
                    lambda uc_, off, sz, user, b=base: board.read(uc_, off, sz, user, b), None,
                    lambda uc_, off, sz, val, user, b=base: board.write(uc_, off, sz, val, user, b), None)
    ram = {
        "esp32c3": [(0x40380000, 0x20000), (0x3FCA0000, 0x40000)],
        "virt": [(0x80000000, 0x4000000)],
    }[kind]
    for base, size in ram:
        uc.mem_map(base, size, UC_PROT_ALL)
    for vaddr, blob, memsz in segs:
        uc.mem_write(vaddr, blob)
    uc.reg_write(UC_RISCV_REG_MSTATUS, 0x6000)
    try:
        uc.emu_start(entry, 0xFFFFFFFFFFFFFFFF if is64 else 0xFFFFFFFF, count=limit)
    except UcError as e:
        sys.stderr.write("\nemulator stopped: %s at pc=0x%x\n" % (e, uc.reg_read(UC_RISCV_REG_PC)))
        return 2
    if board.done is not None:
        return 0 if board.done == 0x5555 else 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
