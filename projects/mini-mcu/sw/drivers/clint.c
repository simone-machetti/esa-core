// -----------------------------------------------------------------------------
// Author: Simone Machetti
// SPDX-License-Identifier: Apache-2.0
//
// Description:
//   Driver of the CLINT of top_mini_mcu. See clint.h.
// -----------------------------------------------------------------------------

#include "top_mini_mcu_pkg.h"
#include "clint.h"

#define CLINT_REG(offset) (*(volatile uint32_t *)(uintptr_t)(CLINT_BASE + (offset)))

#define CLINT_MSIP        CLINT_REG(0x0000)
#define CLINT_MTIMECMP_LO CLINT_REG(0x4000)
#define CLINT_MTIMECMP_HI CLINT_REG(0x4004)
#define CLINT_MTIME_LO    CLINT_REG(0xBFF8)
#define CLINT_MTIME_HI    CLINT_REG(0xBFFC)

uint64_t clint_time(void)
{
    uint32_t hi;
    uint32_t lo;

    do {
        hi = CLINT_MTIME_HI;
        lo = CLINT_MTIME_LO;
    } while (hi != CLINT_MTIME_HI);
    return ((uint64_t)hi << 32) | lo;
}

void clint_timer_set(uint64_t time)
{
    CLINT_MTIMECMP_HI = UINT32_MAX;
    CLINT_MTIMECMP_LO = (uint32_t)time;
    CLINT_MTIMECMP_HI = (uint32_t)(time >> 32);
    (void)CLINT_MTIMECMP_HI;
}

void clint_software_set(int on)
{
    CLINT_MSIP = on;
    (void)CLINT_MSIP;
}
