    .option norvc
    .text
    .globl _start
_start:
    addi x10, x0, 0
    addi x5, x0, 10
sum:
    add  x10, x10, x5
    addi x5, x5, -1
    bne  x5, x0, sum
    sw   x10, 0(x0)
    lw   x6, 0(x0)
    addi x11, x6, 1
    addi x7, x0, 56
    bne  x11, x7, failed
    addi x31, x0, 1
    ebreak
failed:
    ebreak
