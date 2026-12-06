/* Minimal RV32I bare-metal startup for FuseRV (4 KB IMEM / 4 KB DMEM Harvard map) */
    .section .text.start
    .globl _start
_start:
    /* Set 16-byte aligned stack pointer near top of 4 KB DMEM (0x00000FC0) */
    lui  sp, 1
    addi sp, sp, -64
    jal  ra, main
    /* Write halt sentinel 1 to 0x000000FC on return from main() */
    addi t0, x0, 252
    addi t1, x0, 1
    sw   t1, 0(t0)
halt_spin:
    jal  x0, halt_spin
