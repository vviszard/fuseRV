# fusion.s - RV32I Benchmark Program
    lui    x1, 0x00000           # [0x000] 000000b7  # FUSE1: LUI x1, 0
    addi   x1, x1, 0             # [0x004] 00008093  # FUSE1: ADDI x1, x1, 0
    lui    x5, 0x00010           # [0x008] 000102b7  # FUSE1: load upper for const[0]=0x00010200
    addi   x5, x5, 512           # [0x00c] 20028293  # FUSE1: add lower -> x5=0x00010200
    sw     x5, 0(x1)             # [0x010] 0050a023  # dmem[0x00] = const[0]
    lui    x5, 0x00020           # [0x014] 000202b7  # FUSE1: load upper for const[1]=0x00020300
    addi   x5, x5, 768           # [0x018] 30028293  # FUSE1: add lower -> x5=0x00020300
    sw     x5, 4(x1)             # [0x01c] 0050a223  # dmem[0x04] = const[1]
    lui    x5, 0x00031           # [0x020] 000312b7  # FUSE1: load upper for const[2]=0x00030f00
    addi   x5, x5, -256          # [0x024] f0028293  # FUSE1: add lower -> x5=0x00030f00
    sw     x5, 8(x1)             # [0x028] 0050a423  # dmem[0x08] = const[2]
    lui    x5, 0x12345           # [0x02c] 123452b7  # FUSE1: load upper for const[3]=0x12345678
    addi   x5, x5, 1656          # [0x030] 67828293  # FUSE1: add lower -> x5=0x12345678
    sw     x5, 12(x1)            # [0x034] 0050a623  # dmem[0x0c] = const[3]
    lui    x5, 0x00002           # [0x038] 000022b7  # FUSE1: load upper for const[4]=0x00001abc
    addi   x5, x5, -1348         # [0x03c] abc28293  # FUSE1: add lower -> x5=0x00001abc
    sw     x5, 16(x1)            # [0x040] 0050a823  # dmem[0x10] = const[4]
    lui    x5, 0x80000           # [0x044] 800002b7  # FUSE1: load upper for const[5]=0x80000100
    addi   x5, x5, 256           # [0x048] 10028293  # FUSE1: add lower -> x5=0x80000100
    sw     x5, 20(x1)            # [0x04c] 0050aa23  # dmem[0x14] = const[5]
    lui    x5, 0x00040           # [0x050] 000402b7  # FUSE1: load upper for const[6]=0x00040010
    addi   x5, x5, 16            # [0x054] 01028293  # FUSE1: add lower -> x5=0x00040010
    sw     x5, 24(x1)            # [0x058] 0050ac23  # dmem[0x18] = const[6]
    lui    x5, 0x00051           # [0x05c] 000512b7  # FUSE1: load upper for const[7]=0x00050ffc
    addi   x5, x5, -4            # [0x060] ffc28293  # FUSE1: add lower -> x5=0x00050ffc
    sw     x5, 28(x1)            # [0x064] 0050ae23  # dmem[0x1c] = const[7]
    addi   x6, x0, 0             # [0x068] 00000313  # x6 = byte offset = 0
    addi   x7, x0, 32            # [0x06c] 02000393  # x7 = limit = 32
    addi   x8, x0, 0             # [0x070] 00000413  # x8 = sum = 0

accum_loop:
    add    x9, x1, x6            # [0x074] 006084b3  # FUSE2: x9 = base + offset
    lw     x9, 0(x9)             # [0x078] 0004a483  # FUSE2: x9 = dmem[x9 + 0]
    add    x8, x8, x9            # [0x07c] 00940433  # sum += loaded word
    addi   x6, x6, 4             # [0x080] 00430313  # offset += 4
    blt    x6, x7, accum_loop    # [0x084] fe7348e3  # while (offset < 32)
    sw     x8, 32(x1)            # [0x088] 0280a023  # dmem[0x20] = sum
    lui    x10, 0x00000          # [0x08c] 00000537  # FUSE1: LUI x10, 0
    addi   x10, x10, 252         # [0x090] 0fc50513  # FUSE1: ADDI x10, x10, 0xFC
    addi   x11, x0, 1            # [0x094] 00100593  # x11 = 1
    sw     x11, 0(x10)           # [0x098] 00b52023  # HALT: write 1 to 0x000000FC
