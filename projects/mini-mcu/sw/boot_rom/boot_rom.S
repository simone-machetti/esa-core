// -----------------------------------------------------------------------------
// Author: Simone Machetti
// SPDX-License-Identifier: Apache-2.0
//
// Description:
//   Boot ROM of top_mini_mcu, the code the core runs after reset. It has the
//   two entries of the memory map, selected by the boot-select pin: the one at
//   BOOT_ADDR_RAM jumps to the program at the start of the RAM, the one at
//   BOOT_ADDR_DEBUG waits for the debugger to take over.
// -----------------------------------------------------------------------------

#include "top_mini_mcu_pkg.h"

    .section .text
    .globl   _start
_start:
    li      t0, RAM_BASE
    jr      t0

    .org    BOOT_ADDR_DEBUG - BOOT_ADDR_RAM
1:
    wfi
    j       1b
