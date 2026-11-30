// -----------------------------------------------------------------------------
// Author: Simone Machetti
// SPDX-License-Identifier: Apache-2.0
//
// Description:
//   Default trap handler: prints the cause, the address and the value of the
//   trap, and ends the program with exit code 1. It is weak, so a test can
//   define its own.
// -----------------------------------------------------------------------------

#include <stdio.h>
#include <stdlib.h>

__attribute__((weak)) void trap_handler(unsigned long cause, unsigned long epc, unsigned long tval)
{
    printf("trap: mcause 0x%lx, mepc 0x%lx, mtval 0x%lx\n", cause, epc, tval);
    exit(1);
}
