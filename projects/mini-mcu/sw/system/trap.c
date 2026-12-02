// -----------------------------------------------------------------------------
// Author: Simone Machetti
// SPDX-License-Identifier: Apache-2.0
//
// Description:
//   Default exception handler and table of the interrupt handlers of the core,
//   one per cause. See trap.h.
// -----------------------------------------------------------------------------

#include <stdio.h>
#include <stdlib.h>
#include "trap.h"

#define IRQ_NUM     16
#define MSTATUS_MIE 0x8UL

static irq_handler_t handlers[IRQ_NUM];

__attribute__((weak)) void trap_handler(unsigned long cause, unsigned long epc, unsigned long tval)
{
    printf("trap: mcause 0x%lx, mepc 0x%lx, mtval 0x%lx\n", cause, epc, tval);
    exit(1);
}

void irq_register(unsigned cause, irq_handler_t handler)
{
    handlers[cause] = handler;
    if (handler) {
        __asm__ volatile("csrs mie, %0" : : "r"(1UL << cause));
    } else {
        __asm__ volatile("csrc mie, %0" : : "r"(1UL << cause));
    }
}

void irq_enable(void)
{
    __asm__ volatile("csrs mstatus, %0" : : "r"(MSTATUS_MIE));
}

void irq_disable(void)
{
    __asm__ volatile("csrc mstatus, %0" : : "r"(MSTATUS_MIE));
}

void irq_dispatch(unsigned long cause)
{
    irq_handler_t handler = handlers[cause % IRQ_NUM];

    if (!handler) {
        printf("interrupt: mcause 0x%lx has no handler\n", cause);
        exit(1);
    }
    handler();
}
