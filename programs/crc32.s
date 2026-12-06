# crc32.s - Embedded RV32I Benchmark Kernel
    addi   x1, x0, 1024          # [0x000] 40000093  # x1 = buffer base 0x00000400 (4 KB DMEM)
    lui    x2, 0x12345           # [0x004] 12345137  # buf[0]
    addi   x2, x2, 1656          # [0x008] 67810113  # const=0x12345678
    sw     x2, 0(x1)             # [0x00c] 0020a023  # dmem[0x400] = buf[0]
    lui    x2, 0x9abce           # [0x010] 9abce137  # buf[1]
    addi   x2, x2, -272          # [0x014] ef010113  # const=0x9abcdef0
    sw     x2, 4(x1)             # [0x018] 0020a223  # dmem[0x404] = buf[1]
    lui    x2, 0xcafec           # [0x01c] cafec137  # buf[2]
    addi   x2, x2, -1346         # [0x020] abe10113  # const=0xcafebabe
    sw     x2, 8(x1)             # [0x024] 0020a423  # dmem[0x408] = buf[2]
    lui    x2, 0xdeadc           # [0x028] deadc137  # buf[3]
    addi   x2, x2, -273          # [0x02c] eef10113  # const=0xdeadbeef
    sw     x2, 12(x1)            # [0x030] 0020a623  # dmem[0x40c] = buf[3]
    lui    x2, 0xa5a56           # [0x034] a5a56137  # buf[4]
    addi   x2, x2, -1446         # [0x038] a5a10113  # const=0xa5a55a5a
    sw     x2, 16(x1)            # [0x03c] 0020a823  # dmem[0x410] = buf[4]
    lui    x2, 0x0f1e3           # [0x040] 0f1e3137  # buf[5]
    addi   x2, x2, -708          # [0x044] d3c10113  # const=0x0f1e2d3c
    sw     x2, 20(x1)            # [0x048] 0020aa23  # dmem[0x414] = buf[5]
    lui    x2, 0x80000           # [0x04c] 80000137  # buf[6]
    addi   x2, x2, 1             # [0x050] 00110113  # const=0x80000001
    sw     x2, 24(x1)            # [0x054] 0020ac23  # dmem[0x418] = buf[6]
    lui    x2, 0x80000           # [0x058] 80000137  # buf[7]
    addi   x2, x2, -1            # [0x05c] fff10113  # const=0x7fffffff
    sw     x2, 28(x1)            # [0x060] 0020ae23  # dmem[0x41c] = buf[7]
    lui    x2, 0x01020           # [0x064] 01020137  # buf[8]
    addi   x2, x2, 772           # [0x068] 30410113  # const=0x01020304
    sw     x2, 32(x1)            # [0x06c] 0220a023  # dmem[0x420] = buf[8]
    lui    x2, 0xfedcc           # [0x070] fedcc137  # buf[9]
    addi   x2, x2, -1384         # [0x074] a9810113  # const=0xfedcba98
    sw     x2, 36(x1)            # [0x078] 0220a223  # dmem[0x424] = buf[9]
    lui    x2, 0x55aa3           # [0x07c] 55aa3137  # buf[10]
    addi   x2, x2, 972           # [0x080] 3cc10113  # const=0x55aa33cc
    sw     x2, 40(x1)            # [0x084] 0220a423  # dmem[0x428] = buf[10]
    lui    x2, 0x1357a           # [0x088] 1357a137  # buf[11]
    addi   x2, x2, -1057         # [0x08c] bdf10113  # const=0x13579bdf
    sw     x2, 44(x1)            # [0x090] 0220a623  # dmem[0x42c] = buf[11]
    lui    x2, 0x2468b           # [0x094] 2468b137  # buf[12]
    addi   x2, x2, -800          # [0x098] ce010113  # const=0x2468ace0
    sw     x2, 48(x1)            # [0x09c] 0220a823  # dmem[0x430] = buf[12]
    lui    x2, 0x89abd           # [0x0a0] 89abd137  # buf[13]
    addi   x2, x2, -529          # [0x0a4] def10113  # const=0x89abcdef
    sw     x2, 52(x1)            # [0x0a8] 0220aa23  # dmem[0x434] = buf[13]
    lui    x2, 0x11223           # [0x0ac] 11223137  # buf[14]
    addi   x2, x2, 836           # [0x0b0] 34410113  # const=0x11223344
    sw     x2, 56(x1)            # [0x0b4] 0220ac23  # dmem[0x438] = buf[14]
    lui    x2, 0x87654           # [0x0b8] 87654137  # buf[15]
    addi   x2, x2, 801           # [0x0bc] 32110113  # const=0x87654321
    sw     x2, 60(x1)            # [0x0c0] 0220ae23  # dmem[0x43c] = buf[15]
    lui    x4, 0xedb88           # [0x0c4] edb88237  # x4 = IEEE 802.3 reflected polynomial
    addi   x4, x4, 800           # [0x0c8] 32020213  # const=0xedb88320
    addi   x10, x0, -1           # [0x0cc] fff00513  # x10 = crc = 0xFFFFFFFF
    addi   x5, x0, 0             # [0x0d0] 00000293  # x5 = byte offset = 0
    addi   x6, x0, 64            # [0x0d4] 04000313  # x6 = buffer byte limit = 64

word_loop:
    add    x9, x1, x5            # [0x0d8] 005084b3  # FUSE2: x9 = &buf[i]
    lw     x9, 0(x9)             # [0x0dc] 0004a483  # FUSE2: x9 = buf[i]
    xor    x10, x10, x9          # [0x0e0] 00954533  # crc ^= buf[i]
    addi   x12, x0, 32           # [0x0e4] 02000613  # x12 = 32 bit iterations

bit_loop:
    andi   x11, x10, 1           # [0x0e8] 00157593  # x11 = crc & 1
    srli   x10, x10, 1           # [0x0ec] 00155513  # crc >>= 1 (logical)
    beq    x11, x0, skip_poly    # [0x0f0] 00058463  # if LSB == 0 skip polynomial XOR
    xor    x10, x10, x4          # [0x0f4] 00454533  # crc ^= 0xEDB88320

skip_poly:
    addi   x12, x12, -1          # [0x0f8] fff60613  # bit--
    bne    x12, x0, bit_loop     # [0x0fc] fe0616e3
    addi   x5, x5, 4             # [0x100] 00428293  # next word
    blt    x5, x6, word_loop     # [0x104] fc62cae3
    xori   x10, x10, -1          # [0x108] fff54513  # final CRC = ~crc
    sw     x10, 64(x1)           # [0x10c] 04a0a023  # store final CRC at 0x00000440
    addi   x30, x0, 1            # [0x110] 00100f13  # halt sentinel value = 1
    sw     x30, 252(x0)          # [0x114] 0fe02e23  # HALT: write 1 to 0x000000FC
