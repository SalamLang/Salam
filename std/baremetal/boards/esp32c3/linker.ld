ENTRY(_start)

MEMORY
{
    IRAM (rx) : ORIGIN = 0x40380000, LENGTH = 128K
    DRAM (rw) : ORIGIN = 0x3FCA0000, LENGTH = 256K
}

SECTIONS
{
    .text : ALIGN(4)
    {
        KEEP(*(.text.boot))
        *(.text .text.*)
    } > IRAM

    .rodata : ALIGN(4)
    {
        *(.rodata .rodata.*)
        *(.srodata .srodata.*)
    } > DRAM

    .data : ALIGN(4)
    {
        *(.data .data.*)
        PROVIDE(__global_pointer$ = . + 0x800);
        *(.sdata .sdata.*)
    } > DRAM

    .bss (NOLOAD) : ALIGN(4)
    {
        __bss_start = .;
        *(.sbss .sbss.*)
        *(COMMON)
        *(.bss .bss.*)
        . = ALIGN(16);
        __bss_end = .;
    } > DRAM

    stack_top = ORIGIN(DRAM) + LENGTH(DRAM);
    ASSERT(__bss_end + 16K <= stack_top, "no room for the stack")

    /DISCARD/ :
    {
        *(.comment)
        *(.note*)
        *(.eh_frame*)
        *(.riscv.attributes)
    }
}
