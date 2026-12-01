/* -----------------------------------------------------------------------------
 * Author: Simone Machetti
 * SPDX-License-Identifier: Apache-2.0
 *
 * Description:
 *   Linker script of a bare-metal program for top_mini_mcu. Everything is in
 *   the RAM, whose base and size come from the memory map (top_mini_mcu_pkg.h,
 *   generated from the hardware package); the flow runs the C preprocessor on
 *   this file. The startup code is first, so the image starts with _start. The
 *   heap follows the program and grows up; the stack starts at the top and
 *   grows down. tohost is the last 16 bytes of the RAM: the testbench ends the
 *   run when the program writes there.
 * -------------------------------------------------------------------------- */

#include "top_mini_mcu_pkg.h"

OUTPUT_ARCH(riscv)
ENTRY(_start)

MEMORY
{
    ram (rwx) : ORIGIN = RAM_BASE, LENGTH = RAM_SIZE
}

SECTIONS
{
    .text : {
        KEEP(*(.text.init))
        *(.text .text.*)
    } > ram

    .rodata : ALIGN(8) {
        *(.rodata .rodata.*)
        *(.srodata .srodata.*)
    } > ram

    .data : ALIGN(8) {
        *(.data .data.*)
        __global_pointer$ = . + 0x800;
        *(.sdata .sdata.*)
    } > ram

    .bss (NOLOAD) : ALIGN(8) {
        _bss_start = .;
        *(.sbss .sbss.*)
        *(.bss .bss.*)
        *(COMMON)
        . = ALIGN(8);
        _bss_end = .;
    } > ram

    _heap_start = _bss_end;
    tohost      = ORIGIN(ram) + LENGTH(ram) - 16;
    _stack_top  = tohost;
}
