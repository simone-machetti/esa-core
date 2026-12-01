/* -----------------------------------------------------------------------------
 * Author: Simone Machetti
 * SPDX-License-Identifier: Apache-2.0
 *
 * Description:
 *   Linker script of the boot ROM of top_mini_mcu. Its base and size come from
 *   the memory map (top_mini_mcu_pkg.h, generated from the hardware package);
 *   the flow runs the C preprocessor on this file.
 * -------------------------------------------------------------------------- */

#include "top_mini_mcu_pkg.h"

OUTPUT_ARCH(riscv)
ENTRY(_start)

MEMORY
{
    rom (rx) : ORIGIN = BOOT_ROM_BASE, LENGTH = BOOT_ROM_SIZE
}

SECTIONS
{
    .text : {
        *(.text .text.*)
    } > rom
}
