# sparse_stream.s - Embedded RV32I Benchmark Kernel
    addi   x1, x0, 1024          # [0x000] 40000093  # x1 = buf[] base 0x00000400 (32 resident words)
    addi   x2, x0, 1280          # [0x004] 50000113  # x2 = in[]  base 0x00000500 (32 incoming frame words)
    addi   x20, x0, 32           # [0x008] 02000a13  # x20 = 32 channels
    addi   x4, x0, 0             # [0x00c] 00000213  # x4 = i = 0

init_loop:
    slli   x5, x4, 4             # [0x010] 00421293
    addi   x5, x5, 1000          # [0x014] 3e828293  # val = 1000 + i*16
    slli   x6, x4, 2             # [0x018] 00221313
    add    x7, x1, x6            # [0x01c] 006083b3
    sw     x5, 0(x7)             # [0x020] 0053a023  # buf[i] = val
    add    x8, x2, x6            # [0x024] 00610433
    sw     x5, 0(x8)             # [0x028] 00542023  # in[i]  = val
    addi   x4, x4, 1             # [0x02c] 00120213
    blt    x4, x20, init_loop    # [0x030] ff4240e3
    addi   x9, x0, 0             # [0x034] 00000493  # x9 = pass = 0..9
    addi   x21, x0, 10           # [0x038] 00a00a93  # x21 = 10 passes

pass_loop:
    addi   x4, x0, 0             # [0x03c] 00000213  # i = 0

delta_loop:
    andi   x11, x4, 7            # [0x040] 00727593  # mutate only channels where (i & 7) == (pass & 7) -> 4/32 changed
    andi   x12, x9, 7            # [0x044] 0074f613
    bne    x11, x12, skip_delta  # [0x048] 00c59e63
    slli   x6, x4, 2             # [0x04c] 00221313
    add    x8, x2, x6            # [0x050] 00610433  # FUSE2: &in[i]
    lw     x8, 0(x8)             # [0x054] 00042403  # FUSE2: in[i]
    xori   x8, x8, 23            # [0x058] 01744413  # flip bits on active anomaly channel
    add    x13, x2, x6           # [0x05c] 006106b3
    sw     x8, 0(x13)            # [0x060] 0086a023

skip_delta:
    addi   x4, x4, 1             # [0x064] 00120213
    blt    x4, x20, delta_loop   # [0x068] fd424ce3
    addi   x4, x0, 0             # [0x06c] 00000213  # i = 0

copy_loop:
    slli   x6, x4, 2             # [0x070] 00221313
    add    x8, x2, x6            # [0x074] 00610433  # FUSE2: &in[i]
    lw     x8, 0(x8)             # [0x078] 00042403  # FUSE2: x8 = in[i]
    add    x7, x1, x6            # [0x07c] 006083b3
    sw     x8, 0(x7)             # [0x080] 0083a023  # unconditional buffer update (silent if unchanged)
    addi   x4, x4, 1             # [0x084] 00120213
    blt    x4, x20, copy_loop    # [0x088] ff4244e3
    addi   x9, x9, 1             # [0x08c] 00148493
    blt    x9, x21, pass_loop    # [0x090] fb54c6e3
    addi   x4, x0, 0             # [0x094] 00000213
    addi   x14, x0, 0            # [0x098] 00000713  # x14 = checksum

sum_loop:
    slli   x6, x4, 2             # [0x09c] 00221313
    add    x7, x1, x6            # [0x0a0] 006083b3  # FUSE2: &buf[i]
    lw     x7, 0(x7)             # [0x0a4] 0003a383  # FUSE2: buf[i]
    add    x14, x14, x7          # [0x0a8] 00770733
    addi   x4, x4, 1             # [0x0ac] 00120213
    blt    x4, x20, sum_loop     # [0x0b0] ff4246e3
    addi   x15, x0, 1792         # [0x0b4] 70000793  # 0x00000700
    sw     x14, 0(x15)           # [0x0b8] 00e7a023  # store checksum to 0x00000700
    addi   x30, x0, 1            # [0x0bc] 00100f13  # halt sentinel value = 1
    sw     x30, 252(x0)          # [0x0c0] 0fe02e23  # HALT: write 1 to 0x000000FC
