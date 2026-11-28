# sort.s - RV32I Benchmark Program
    addi   x1, x0, 9             # [0x000] 00900093  # arr[0] = 9
    sw     x1, 0(x0)             # [0x004] 00102023  # dmem[0x00] = 9
    addi   x1, x0, 3             # [0x008] 00300093  # arr[1] = 3
    sw     x1, 4(x0)             # [0x00c] 00102223  # dmem[0x04] = 3
    addi   x1, x0, 5             # [0x010] 00500093  # arr[2] = 5
    sw     x1, 8(x0)             # [0x014] 00102423  # dmem[0x08] = 5
    addi   x1, x0, 3             # [0x018] 00300093  # arr[3] = 3
    sw     x1, 12(x0)            # [0x01c] 00102623  # dmem[0x0c] = 3
    addi   x1, x0, 8             # [0x020] 00800093  # arr[4] = 8
    sw     x1, 16(x0)            # [0x024] 00102823  # dmem[0x10] = 8
    addi   x1, x0, 1             # [0x028] 00100093  # arr[5] = 1
    sw     x1, 20(x0)            # [0x02c] 00102a23  # dmem[0x14] = 1
    addi   x1, x0, 5             # [0x030] 00500093  # arr[6] = 5
    sw     x1, 24(x0)            # [0x034] 00102c23  # dmem[0x18] = 5
    addi   x1, x0, 0             # [0x038] 00000093  # arr[7] = 0
    sw     x1, 28(x0)            # [0x03c] 00102e23  # dmem[0x1c] = 0
    addi   x1, x0, 7             # [0x040] 00700093  # arr[8] = 7
    sw     x1, 32(x0)            # [0x044] 02102023  # dmem[0x20] = 7
    addi   x1, x0, 2             # [0x048] 00200093  # arr[9] = 2
    sw     x1, 36(x0)            # [0x04c] 02102223  # dmem[0x24] = 2
    addi   x2, x0, 36            # [0x050] 02400113  # x2 = limit = 36 ((N-1)*4)
    addi   x3, x0, 0             # [0x054] 00000193  # x3 = i_bytes = 0

outer_loop:
    bge    x3, x2, sort_done     # [0x058] 0421d063  # if i_bytes >= 36 done
    sub    x4, x2, x3            # [0x05c] 40310233  # x4 = inner_limit = 36 - i_bytes
    addi   x5, x0, 0             # [0x060] 00000293  # x5 = j_bytes = 0

inner_loop:
    bge    x5, x4, inner_done    # [0x064] 0242d663  # if j_bytes >= inner_limit
    lw     x6, 0(x5)             # [0x068] 0002a303  # x6 = a = arr[j]
    lw     x7, 4(x5)             # [0x06c] 0042a383  # x7 = b = arr[j+1]
    bge    x7, x6, no_swap       # [0x070] 0063d863  # if b >= a keep order
    addi   x8, x6, 0             # [0x074] 00030413  # tmp = a
    addi   x6, x7, 0             # [0x078] 00038313  # a = b
    addi   x7, x8, 0             # [0x07c] 00040393  # b = tmp

no_swap:
    sw     x6, 0(x5)             # [0x080] 0062a023  # arr[j] = min(a, b) (silent if no swap!)
    sw     x7, 4(x5)             # [0x084] 0072a223  # arr[j+1] = max(a, b) (silent if no swap!)
    addi   x5, x5, 4             # [0x088] 00428293  # j_bytes += 4
    jal    x0, inner_loop        # [0x08c] fd9ff06f  # next j

inner_done:
    addi   x3, x3, 4             # [0x090] 00418193  # i_bytes += 4
    jal    x0, outer_loop        # [0x094] fc5ff06f  # next i

sort_done:
    addi   x1, x0, 1             # [0x098] 00100093  # x1 = 1
    sw     x1, 252(x0)           # [0x09c] 0e102e23  # HALT: write 1 to 0x000000FC
