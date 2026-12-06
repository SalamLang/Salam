.section .text.boot, "ax"
.global _start
.type _start, @function

_start:
.option push
.option norelax
    la gp, __global_pointer$
.option pop
    la sp, stack_top
    la t0, __bss_start
    la t1, __bss_end
1:
    bgeu t0, t1, 2f
    sw zero, 0(t0)
    addi t0, t0, 4
    j 1b
2:
    call salam_rt_board_init
    call main
3:
    wfi
    j 3b

.size _start, . - _start
