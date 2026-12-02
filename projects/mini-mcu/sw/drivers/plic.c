// -----------------------------------------------------------------------------
// Author: Simone Machetti
// SPDX-License-Identifier: Apache-2.0
//
// Description:
//   Driver of the PLIC of top_mini_mcu. See plic.h.
// -----------------------------------------------------------------------------

#include "top_mini_mcu_pkg.h"
#include "plic.h"

#define PLIC_REG(offset) (*(volatile uint32_t *)(uintptr_t)(PLIC_BASE + (offset)))

#define PLIC_PRIORITY(source) PLIC_REG(4 * (source))
#define PLIC_PENDING          PLIC_REG(0x001000)
#define PLIC_ENABLE           PLIC_REG(0x002000)
#define PLIC_THRESHOLD        PLIC_REG(0x200000)
#define PLIC_CLAIM            PLIC_REG(0x200004)

static irq_handler_t handlers[PLIC_NUM_SOURCES + 1];

static void plic_dispatch(void)
{
    uint32_t source = PLIC_CLAIM;

    if (handlers[source]) {
        handlers[source]();
    }
    PLIC_CLAIM = source;
}

void plic_init(void)
{
    PLIC_THRESHOLD = 0;
    irq_register(IRQ_EXTERNAL, plic_dispatch);
}

void plic_enable(unsigned source, unsigned priority, irq_handler_t handler)
{
    handlers[source]      = handler;
    PLIC_PRIORITY(source) = priority;
    PLIC_ENABLE          |= 1U << source;
}

void plic_disable(unsigned source)
{
    PLIC_ENABLE &= ~(1U << source);
}

void plic_threshold(unsigned threshold)
{
    PLIC_THRESHOLD = threshold;
}

uint32_t plic_pending(void)
{
    return PLIC_PENDING;
}
