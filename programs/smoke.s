# smoke.s - RV32I Benchmark Program
    addi   x1, x0, 15            # [0x000] 00f00093  # x1 = 15
    addi   x2, x0, -4            # [0x004] ffc00113  # x2 = -4 (0xFFFFFFFC)
    addi   x0, x0, 123           # [0x008] 07b00013  # attempt overwrite x0 via ADDI
    lui    x0, 0xabcde           # [0x00c] abcde037  # attempt overwrite x0 via LUI
    add    x0, x1, x2            # [0x010] 00208033  # attempt overwrite x0 via ADD
    add    x3, x0, x0            # [0x014] 000001b3  # x3 = x0 (must be 0)
    sw     x0, 0(x0)             # [0x018] 00002023  # dmem[0] = x0 (must be 0)
    slti   x5, x2, 0             # [0x01c] 00012293  # x5 = (-4 < 0) = 1
    slti   x6, x1, 10            # [0x020] 00a0a313  # x6 = (15 < 10) = 0
    sltiu  x7, x2, 10            # [0x024] 00a13393  # x7 = (0xFFFFFFFC < 10) = 0
    sltiu  x8, x1, -1            # [0x028] fff0b413  # x8 = (15 < 0xFFFFFFFF) = 1
    xori   x9, x1, -1            # [0x02c] fff0c493  # x9 = ~15 = 0xFFFFFFF0
    ori    x10, x1, 48           # [0x030] 0300e513  # x10 = 15 | 0x30 = 0x3F
    andi   x11, x10, 21          # [0x034] 01557593  # x11 = 0x3F & 0x15 = 0x15
    slli   x12, x1, 4            # [0x038] 00409613  # x12 = 15 << 4 = 0xF0
    srli   x13, x2, 4            # [0x03c] 00415693  # x13 = 0xFFFFFFFC >> 4 = 0x0FFFFFFF
    srai   x14, x2, 1            # [0x040] 40115713  # x14 = -4 >>> 1 = -2 (0xFFFFFFFE)
    add    x15, x1, x2           # [0x044] 002087b3  # x15 = 15 + (-4) = 11
    sub    x16, x2, x1           # [0x048] 40110833  # x16 = -4 - 15 = -19 (0xFFFFFFED)
    and    x17, x10, x11         # [0x04c] 00b578b3  # x17 = 0x3F & 0x15 = 0x15
    or     x18, x11, x12         # [0x050] 00c5e933  # x18 = 0x15 | 0xF0 = 0xF5
    xor    x19, x10, x11         # [0x054] 00b549b3  # x19 = 0x3F ^ 0x15 = 0x2A
    addi   x20, x0, 3            # [0x058] 00300a13  # x20 = 3 (shift amount)
    sll    x21, x1, x20          # [0x05c] 01409ab3  # x21 = 15 << 3 = 120 (0x78)
    srl    x22, x2, x20          # [0x060] 01415b33  # x22 = 0xFFFFFFFC >> 3 = 0x1FFFFFFF
    sra    x23, x2, x20          # [0x064] 41415bb3  # x23 = -4 >>> 3 = -1 (0xFFFFFFFF)
    slt    x24, x2, x1           # [0x068] 00112c33  # x24 = (-4 < 15) = 1
    sltu   x25, x2, x1           # [0x06c] 00113cb3  # x25 = (0xFFFFFFFC < 15) = 0
    sltu   x26, x1, x2           # [0x070] 0020bd33  # x26 = (15 < 0xFFFFFFFC) = 1
    lui    x27, 0x12345          # [0x074] 12345db7  # x27 = 0x12345000
    auipc  x28, 0x00001          # [0x078] 00001e17  # x28 = PC + 0x1000
    sw     x27, 16(x0)           # [0x07c] 01b02823  # dmem[0x10] = 0x12345000
    lw     x29, 16(x0)           # [0x080] 01002e83  # x29 = 0x12345000
    addi   x30, x0, 32           # [0x084] 02000f13  # x30 = 0x20
    sw     x15, -8(x30)          # [0x088] feff2c23  # dmem[0x18] = 11
    lw     x30, -8(x30)          # [0x08c] ff8f2f03  # x30 = 11
    addi   x31, x0, 0            # [0x090] 00000f93  # x31 = pass bitmask
    addi   x4, x0, 5             # [0x094] 00500213  # x4 = 5
    addi   x4, x0, 15            # [0x098] 00f00213  # x4 = 15 (matches x1)
    beq    x1, x2, branch_fail   # [0x09c] 08208263  # not taken: 15 != -4
    beq    x1, x4, beq_ok        # [0x0a0] 00408463  # taken: 15 == 15
    jal    x0, branch_fail       # [0x0a4] 07c0006f  # should be skipped

beq_ok:
    ori    x31, x31, 1           # [0x0a8] 001fef93  # bit0: BEQ pass
    bne    x1, x4, branch_fail   # [0x0ac] 06409a63  # not taken: 15 == 15
    bne    x1, x2, bne_ok        # [0x0b0] 00209463  # taken: 15 != -4
    jal    x0, branch_fail       # [0x0b4] 06c0006f  # should be skipped

bne_ok:
    ori    x31, x31, 2           # [0x0b8] 002fef93  # bit1: BNE pass
    blt    x1, x2, branch_fail   # [0x0bc] 0620c263  # not taken: 15 < -4 is false
    blt    x2, x1, blt_ok        # [0x0c0] 00114463  # taken: -4 < 15
    jal    x0, branch_fail       # [0x0c4] 05c0006f  # should be skipped

blt_ok:
    ori    x31, x31, 4           # [0x0c8] 004fef93  # bit2: BLT pass
    bge    x2, x1, branch_fail   # [0x0cc] 04115a63  # not taken: -4 >= 15 is false
    bge    x1, x4, bge_ok        # [0x0d0] 0040d463  # taken: 15 >= 15
    jal    x0, branch_fail       # [0x0d4] 04c0006f  # should be skipped

bge_ok:
    ori    x31, x31, 8           # [0x0d8] 008fef93  # bit3: BGE pass
    bltu   x2, x1, branch_fail   # [0x0dc] 04116263  # not taken: 0xFFFFFFFC < 15 is false
    bltu   x1, x2, bltu_ok       # [0x0e0] 0020e463  # taken: 15 < 0xFFFFFFFC
    jal    x0, branch_fail       # [0x0e4] 03c0006f  # should be skipped

bltu_ok:
    ori    x31, x31, 16          # [0x0e8] 010fef93  # bit4: BLTU pass
    bgeu   x1, x2, branch_fail   # [0x0ec] 0220fa63  # not taken: 15 >= 0xFFFFFFFC is false
    bgeu   x2, x1, bgeu_ok       # [0x0f0] 00117463  # taken: 0xFFFFFFFC >= 15
    jal    x0, branch_fail       # [0x0f4] 02c0006f  # should be skipped

bgeu_ok:
    ori    x31, x31, 32          # [0x0f8] 020fef93  # bit5: BGEU pass
    addi   x4, x0, 2             # [0x0fc] 00200213  # x4 = 2 loop counter

back_loop:
    addi   x4, x4, -1            # [0x100] fff20213  # x4--
    bne    x4, x0, back_loop     # [0x104] fe021ee3  # backward branch taken once
    ori    x31, x31, 64          # [0x108] 040fef93  # bit6: backward branch pass
    jal    x4, helper_fn         # [0x10c] 00c0026f  # x4 = return PC, jump to helper_fn
    ori    x31, x31, 128         # [0x110] 080fef93  # bit7: returned from JAL/JALR
    jal    x0, smoke_done        # [0x114] 0100006f  # jump to halt

helper_fn:
    addi   x4, x4, 1             # [0x118] 00120213  # x4 = return_pc | 1 (odd LSB)
    jalr   x4, 0(x4)             # [0x11c] 00020267  # JALR sets x4 = PC+4 and jumps to (x4 & ~1)

branch_fail:
    addi   x31, x0, -1           # [0x120] fff00f93  # failure marker (-1)

smoke_done:
    sw     x31, 4(x0)            # [0x124] 01f02223  # dmem[0x04] = x31 (must be 0xFF)
    sw     x28, 8(x0)            # [0x128] 01c02423  # dmem[0x08] = AUIPC result
    sw     x4, 12(x0)            # [0x12c] 00402623  # dmem[0x0C] = JALR link PC+4
    addi   x4, x0, 1             # [0x130] 00100213  # x4 = 1
    sw     x4, 252(x0)           # [0x134] 0e402e23  # HALT: write 1 to 0x000000FC
