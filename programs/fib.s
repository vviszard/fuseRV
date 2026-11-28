# fib.s - RV32I Benchmark Program
    addi   x1, x0, 0             # [0x000] 00000093  # x1 = a = F[0] = 0
    addi   x2, x0, 1             # [0x004] 00100113  # x2 = b = F[1] = 1
    addi   x3, x0, 0             # [0x008] 00000193  # x3 = base addr = 0
    addi   x4, x0, 15            # [0x00c] 00f00213  # x4 = count = 15
    addi   x5, x0, 0             # [0x010] 00000293  # x5 = i = 0

fib_loop:
    sw     x1, 0(x3)             # [0x014] 0011a023  # dmem[addr] = a
    add    x6, x1, x2            # [0x018] 00208333  # x6 = next = a + b
    addi   x1, x2, 0             # [0x01c] 00010093  # a = b
    addi   x2, x6, 0             # [0x020] 00030113  # b = next
    addi   x3, x3, 4             # [0x024] 00418193  # addr += 4
    addi   x5, x5, 1             # [0x028] 00128293  # i++
    blt    x5, x4, fib_loop      # [0x02c] fe42c4e3  # while (i < 15)
    addi   x7, x0, 1             # [0x030] 00100393  # x7 = 1
    sw     x7, 252(x0)           # [0x034] 0e702e23  # HALT: write 1 to 0x000000FC
