# bsearch.s - Embedded RV32I Benchmark Kernel
    addi   x1, x0, 1024          # [0x000] 40000093  # x1 = arr base 0x00000400 (32 elements)
    addi   x2, x0, 1280          # [0x004] 50000113  # x2 = keys base 0x00000500 (8 lookup keys)
    addi   x3, x0, 1536          # [0x008] 60000193  # x3 = res base 0x00000600 (8 found indices)
    lui    x5, 0xfffff           # [0x00c] fffff2b7  # arr[0]
    addi   x5, x5, -904          # [0x010] c7828293  # const=0xffffec78
    sw     x5, 0(x1)             # [0x014] 0050a023
    addi   x5, x0, -1200         # [0x018] b5000293  # arr[1]
    sw     x5, 4(x1)             # [0x01c] 0050a223
    addi   x5, x0, -300          # [0x020] ed400293  # arr[2]
    sw     x5, 8(x1)             # [0x024] 0050a423
    addi   x5, x0, -45           # [0x028] fd300293  # arr[3]
    sw     x5, 12(x1)            # [0x02c] 0050a623
    addi   x5, x0, -12           # [0x030] ff400293  # arr[4]
    sw     x5, 16(x1)            # [0x034] 0050a823
    addi   x5, x0, -1            # [0x038] fff00293  # arr[5]
    sw     x5, 20(x1)            # [0x03c] 0050aa23
    addi   x5, x0, 0             # [0x040] 00000293  # arr[6]
    sw     x5, 24(x1)            # [0x044] 0050ac23
    addi   x5, x0, 3             # [0x048] 00300293  # arr[7]
    sw     x5, 28(x1)            # [0x04c] 0050ae23
    addi   x5, x0, 7             # [0x050] 00700293  # arr[8]
    sw     x5, 32(x1)            # [0x054] 0250a023
    addi   x5, x0, 15            # [0x058] 00f00293  # arr[9]
    sw     x5, 36(x1)            # [0x05c] 0250a223
    addi   x5, x0, 28            # [0x060] 01c00293  # arr[10]
    sw     x5, 40(x1)            # [0x064] 0250a423
    addi   x5, x0, 64            # [0x068] 04000293  # arr[11]
    sw     x5, 44(x1)            # [0x06c] 0250a623
    addi   x5, x0, 105           # [0x070] 06900293  # arr[12]
    sw     x5, 48(x1)            # [0x074] 0250a823
    addi   x5, x0, 250           # [0x078] 0fa00293  # arr[13]
    sw     x5, 52(x1)            # [0x07c] 0250aa23
    addi   x5, x0, 512           # [0x080] 20000293  # arr[14]
    sw     x5, 56(x1)            # [0x084] 0250ac23
    addi   x5, x0, 1024          # [0x088] 40000293  # arr[15]
    sw     x5, 60(x1)            # [0x08c] 0250ae23
    lui    x5, 0x00001           # [0x090] 000012b7  # arr[16]
    addi   x5, x5, -2048         # [0x094] 80028293  # const=0x00000800
    sw     x5, 64(x1)            # [0x098] 0450a023
    lui    x5, 0x00001           # [0x09c] 000012b7  # arr[17]
    addi   x5, x5, 0             # [0x0a0] 00028293  # const=0x00001000
    sw     x5, 68(x1)            # [0x0a4] 0450a223
    lui    x5, 0x00002           # [0x0a8] 000022b7  # arr[18]
    addi   x5, x5, 0             # [0x0ac] 00028293  # const=0x00002000
    sw     x5, 72(x1)            # [0x0b0] 0450a423
    lui    x5, 0x00004           # [0x0b4] 000042b7  # arr[19]
    addi   x5, x5, 0             # [0x0b8] 00028293  # const=0x00004000
    sw     x5, 76(x1)            # [0x0bc] 0450a623
    lui    x5, 0x00008           # [0x0c0] 000082b7  # arr[20]
    addi   x5, x5, -1            # [0x0c4] fff28293  # const=0x00007fff
    sw     x5, 80(x1)            # [0x0c8] 0450a823
    lui    x5, 0x00008           # [0x0cc] 000082b7  # arr[21]
    addi   x5, x5, 0             # [0x0d0] 00028293  # const=0x00008000
    sw     x5, 84(x1)            # [0x0d4] 0450aa23
    lui    x5, 0x00010           # [0x0d8] 000102b7  # arr[22]
    addi   x5, x5, 0             # [0x0dc] 00028293  # const=0x00010000
    sw     x5, 88(x1)            # [0x0e0] 0450ac23
    lui    x5, 0x00020           # [0x0e4] 000202b7  # arr[23]
    addi   x5, x5, 0             # [0x0e8] 00028293  # const=0x00020000
    sw     x5, 92(x1)            # [0x0ec] 0450ae23
    lui    x5, 0x00040           # [0x0f0] 000402b7  # arr[24]
    addi   x5, x5, 0             # [0x0f4] 00028293  # const=0x00040000
    sw     x5, 96(x1)            # [0x0f8] 0650a023
    lui    x5, 0x00080           # [0x0fc] 000802b7  # arr[25]
    addi   x5, x5, 0             # [0x100] 00028293  # const=0x00080000
    sw     x5, 100(x1)           # [0x104] 0650a223
    lui    x5, 0x000f4           # [0x108] 000f42b7  # arr[26]
    addi   x5, x5, 576           # [0x10c] 24028293  # const=0x000f4240
    sw     x5, 104(x1)           # [0x110] 0650a423
    lui    x5, 0x01000           # [0x114] 010002b7  # arr[27]
    addi   x5, x5, 0             # [0x118] 00028293  # const=0x01000000
    sw     x5, 108(x1)           # [0x11c] 0650a623
    lui    x5, 0x08000           # [0x120] 080002b7  # arr[28]
    addi   x5, x5, 0             # [0x124] 00028293  # const=0x08000000
    sw     x5, 112(x1)           # [0x128] 0650a823
    lui    x5, 0x12345           # [0x12c] 123452b7  # arr[29]
    addi   x5, x5, 1656          # [0x130] 67828293  # const=0x12345678
    sw     x5, 116(x1)           # [0x134] 0650aa23
    lui    x5, 0x40000           # [0x138] 400002b7  # arr[30]
    addi   x5, x5, 0             # [0x13c] 00028293  # const=0x40000000
    sw     x5, 120(x1)           # [0x140] 0650ac23
    lui    x5, 0x80000           # [0x144] 800002b7  # arr[31]
    addi   x5, x5, -1            # [0x148] fff28293  # const=0x7fffffff
    sw     x5, 124(x1)           # [0x14c] 0650ae23
    lui    x5, 0xfffff           # [0x150] fffff2b7  # key[0]
    addi   x5, x5, -904          # [0x154] c7828293  # const=0xffffec78
    sw     x5, 0(x2)             # [0x158] 00512023
    lui    x5, 0x80000           # [0x15c] 800002b7  # key[1]
    addi   x5, x5, -1            # [0x160] fff28293  # const=0x7fffffff
    sw     x5, 4(x2)             # [0x164] 00512223
    addi   x5, x0, 250           # [0x168] 0fa00293  # key[2]
    sw     x5, 8(x2)             # [0x16c] 00512423
    lui    x5, 0x00008           # [0x170] 000082b7  # key[3]
    addi   x5, x5, 0             # [0x174] 00028293  # const=0x00008000
    sw     x5, 12(x2)            # [0x178] 00512623
    lui    x5, 0xffffe           # [0x17c] ffffe2b7  # key[4]
    addi   x5, x5, -1808         # [0x180] 8f028293  # const=0xffffd8f0
    sw     x5, 16(x2)            # [0x184] 00512823
    lui    x5, 0x70000           # [0x188] 700002b7  # key[5]
    addi   x5, x5, 0             # [0x18c] 00028293  # const=0x70000000
    sw     x5, 20(x2)            # [0x190] 00512a23
    addi   x5, x0, 100           # [0x194] 06400293  # key[6]
    sw     x5, 24(x2)            # [0x198] 00512c23
    lui    x5, 0x12345           # [0x19c] 123452b7  # key[7]
    addi   x5, x5, 1656          # [0x1a0] 67828293  # const=0x12345678
    sw     x5, 28(x2)            # [0x1a4] 00512e23
    addi   x4, x0, 0             # [0x1a8] 00000213  # x4 = k_idx = 0..7
    addi   x20, x0, 8            # [0x1ac] 00800a13  # x20 = num_keys = 8

key_loop:
    slli   x15, x4, 2            # [0x1b0] 00221793
    add    x16, x2, x15          # [0x1b4] 00f10833  # FUSE2: &keys[k]
    lw     x16, 0(x16)           # [0x1b8] 00082803  # FUSE2: x16 = target key
    addi   x6, x0, 0             # [0x1bc] 00000313  # x6 = lo = 0
    addi   x7, x0, 31            # [0x1c0] 01f00393  # x7 = hi = 31
    addi   x17, x0, -1           # [0x1c4] fff00893  # x17 = result = -1

bs_loop:
    blt    x7, x6, bs_done       # [0x1c8] 0263ca63  # exit if hi < lo
    add    x8, x6, x7            # [0x1cc] 00730433
    srai   x8, x8, 1             # [0x1d0] 40145413  # x8 = mid = (lo + hi) >> 1
    slli   x9, x8, 2             # [0x1d4] 00241493
    add    x10, x1, x9           # [0x1d8] 00908533  # FUSE2: &arr[mid]
    lw     x10, 0(x10)           # [0x1dc] 00052503  # FUSE2: x10 = arr[mid]
    beq    x10, x16, bs_found    # [0x1e0] 01050c63
    blt    x10, x16, bs_go_right # [0x1e4] 01054663
    addi   x7, x8, -1            # [0x1e8] fff40393  # hi = mid - 1
    jal    x0, bs_loop           # [0x1ec] fddff06f

bs_go_right:
    addi   x6, x8, 1             # [0x1f0] 00140313  # lo = mid + 1
    jal    x0, bs_loop           # [0x1f4] fd5ff06f

bs_found:
    addi   x17, x8, 0            # [0x1f8] 00040893  # found = mid

bs_done:
    slli   x15, x4, 2            # [0x1fc] 00221793
    add    x18, x3, x15          # [0x200] 00f18933
    sw     x17, 0(x18)           # [0x204] 01192023  # res[k] = index or -1
    addi   x4, x4, 1             # [0x208] 00120213
    blt    x4, x20, key_loop     # [0x20c] fb4242e3
    addi   x30, x0, 1            # [0x210] 00100f13  # halt sentinel value = 1
    sw     x30, 252(x0)          # [0x214] 0fe02e23  # HALT: write 1 to 0x000000FC
