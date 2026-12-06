# fir_filter.s - Embedded RV32I Benchmark Kernel
    addi   x1, x0, 1024          # [0x000] 40000093  # x1 = x[] base 0x00000400
    addi   x2, x0, 1280          # [0x004] 50000113  # x2 = h[] base 0x00000500
    addi   x3, x0, 1536          # [0x008] 60000193  # x3 = y[] base 0x00000600
    lui    x5, 0x00010           # [0x00c] 000102b7  # x[0]
    addi   x5, x5, 512           # [0x010] 20028293  # const=0x00010200
    sw     x5, 0(x1)             # [0x014] 0050a023
    lui    x5, 0x12345           # [0x018] 123452b7  # x[1]
    addi   x5, x5, 1656          # [0x01c] 67828293  # const=0x12345678
    sw     x5, 4(x1)             # [0x020] 0050a223
    addi   x5, x0, -272          # [0x024] ef000293  # x[2]
    sw     x5, 8(x1)             # [0x028] 0050a423
    addi   x5, x0, 801           # [0x02c] 32100293  # x[3]
    sw     x5, 12(x1)            # [0x030] 0050a623
    lui    x5, 0x80000           # [0x034] 800002b7  # x[4]
    addi   x5, x5, 256           # [0x038] 10028293  # const=0x80000100
    sw     x5, 16(x1)            # [0x03c] 0050a823
    addi   x5, x0, 85            # [0x040] 05500293  # x[5]
    sw     x5, 20(x1)            # [0x044] 0050aa23
    lui    x5, 0x7fff0           # [0x048] 7fff02b7  # x[6]
    addi   x5, x5, 16            # [0x04c] 01028293  # const=0x7fff0010
    sw     x5, 24(x1)            # [0x050] 0050ac23
    lui    x5, 0xffff8           # [0x054] ffff82b7  # x[7]
    addi   x5, x5, 0             # [0x058] 00028293  # const=0xffff8000
    sw     x5, 28(x1)            # [0x05c] 0050ae23
    lui    x5, 0x00020           # [0x060] 000202b7  # x[8]
    addi   x5, x5, 1024          # [0x064] 40028293  # const=0x00020400
    sw     x5, 32(x1)            # [0x068] 0250a023
    lui    x5, 0x00002           # [0x06c] 000022b7  # x[9]
    addi   x5, x5, -1348         # [0x070] abc28293  # const=0x00001abc
    sw     x5, 36(x1)            # [0x074] 0250a223
    lui    x5, 0x00010           # [0x078] 000102b7  # h[0]
    addi   x5, x5, 3             # [0x07c] 00328293  # const=0x00010003
    sw     x5, 0(x2)             # [0x080] 00512023
    lui    x5, 0xffff0           # [0x084] ffff02b7  # h[1]
    addi   x5, x5, -5            # [0x088] ffb28293  # const=0xfffefffb
    sw     x5, 4(x2)             # [0x08c] 00512223
    lui    x5, 0x00008           # [0x090] 000082b7  # h[2]
    addi   x5, x5, 7             # [0x094] 00728293  # const=0x00008007
    sw     x5, 8(x2)             # [0x098] 00512423
    lui    x5, 0xffffc           # [0x09c] ffffc2b7  # h[3]
    addi   x5, x5, -9            # [0x0a0] ff728293  # const=0xffffbff7
    sw     x5, 12(x2)            # [0x0a4] 00512623
    lui    x5, 0x00010           # [0x0a8] 000102b7  # h[4]
    addi   x5, x5, 11            # [0x0ac] 00b28293  # const=0x0001000b
    sw     x5, 16(x2)            # [0x0b0] 00512823
    addi   x5, x0, -17           # [0x0b4] fef00293  # h[5]
    sw     x5, 20(x2)            # [0x0b8] 00512a23
    addi   x4, x0, 0             # [0x0bc] 00000213  # x4 = n_off = 0..16 (5 outputs)
    addi   x18, x0, 20           # [0x0c0] 01400913  # x18 = 5 * 4
    addi   x19, x0, 24           # [0x0c4] 01800993  # x19 = 6 * 4

outer_n:
    addi   x7, x0, 0             # [0x0c8] 00000393  # x7 = acc = 0
    addi   x6, x0, 0             # [0x0cc] 00000313  # x6 = k_off = 0..20 (6 taps)

inner_k:
    add    x8, x4, x6            # [0x0d0] 00620433  # x8 = n_off + k_off
    add    x15, x1, x8           # [0x0d4] 008087b3  # FUSE2: x15 = &x[n+k]
    lw     x15, 0(x15)           # [0x0d8] 0007a783  # FUSE2: x15 = x[n+k]
    add    x16, x2, x6           # [0x0dc] 00610833  # FUSE2: x16 = &h[k]
    lw     x16, 0(x16)           # [0x0e0] 00082803  # FUSE2: x16 = h[k]
    bge    x16, x0, mul_pos      # [0x0e4] 00085663  # make multiplicand x16 non-negative
    sub    x15, x0, x15          # [0x0e8] 40f007b3
    sub    x16, x0, x16          # [0x0ec] 41000833

mul_pos:
    addi   x17, x0, 0            # [0x0f0] 00000893  # x17 = prod = 0
    beq    x16, x0, mul_done     # [0x0f4] 00080e63

mul_loop:
    andi   x20, x16, 1           # [0x0f8] 00187a13
    beq    x20, x0, mul_skip     # [0x0fc] 000a0463
    add    x17, x17, x15         # [0x100] 00f888b3

mul_skip:
    slli   x15, x15, 1           # [0x104] 00179793
    srli   x16, x16, 1           # [0x108] 00185813
    bne    x16, x0, mul_loop     # [0x10c] fe0816e3

mul_done:
    add    x7, x7, x17           # [0x110] 011383b3  # acc += x[n+k] * h[k]
    addi   x6, x6, 4             # [0x114] 00430313
    blt    x6, x19, inner_k      # [0x118] fb334ce3
    add    x8, x3, x4            # [0x11c] 00418433  # &y[n]
    sw     x7, 0(x8)             # [0x120] 00742023  # store y[n]
    addi   x4, x4, 4             # [0x124] 00420213
    blt    x4, x18, outer_n      # [0x128] fb2240e3
    addi   x30, x0, 1            # [0x12c] 00100f13  # halt sentinel value = 1
    sw     x30, 252(x0)          # [0x130] 0fe02e23  # HALT: write 1 to 0x000000FC
