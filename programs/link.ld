/* Harvard Linker Script: 4 KB IMEM at 0x00000000, 4 KB DMEM (stack top 0x00000FC0) */
OUTPUT_ARCH("riscv")
ENTRY(_start)

MEMORY
{
    IMEM (rx)  : ORIGIN = 0x00000000, LENGTH = 4K
    DMEM (rw)  : ORIGIN = 0x00000100, LENGTH = 3840
}

SECTIONS
{
    .text : {
        *(.text.start)
        *(.text*)
    } > IMEM

    /DISCARD/ : {
        *(.eh_frame*)
        *(.comment*)
        *(.riscv.attributes*)
        *(.note*)
    }
}
