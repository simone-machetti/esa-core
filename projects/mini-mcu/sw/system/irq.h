// -----------------------------------------------------------------------------
// Author: Simone Machetti
// SPDX-License-Identifier: Apache-2.0
//
// Description:
//   Interrupts of the core. The core has one trap entry, so the table of
//   handlers is in software: the entry calls irq_dispatch, which calls the
//   handler registered for the cause of the interrupt. A handler is a plain C
//   function; it runs with the interrupts off, must remove the reason of its
//   interrupt before it returns, and must not use floating point.
//
//     irq_register  sets the handler of a cause and enables that interrupt; a
//                   null handler disables it
//     irq_enable    lets the core take the enabled interrupts
//     irq_disable   stops the core from taking interrupts
//     irq_dispatch  called by the trap entry; an interrupt without a handler
//                   prints its cause and ends the program with exit code 1
//
//   Causes: IRQ_SOFTWARE and IRQ_TIMER come from the CLINT, IRQ_EXTERNAL from
//   the PLIC, which has its own table of sources (drivers/plic.h).
// -----------------------------------------------------------------------------

#ifndef IRQ_H
#define IRQ_H

#define IRQ_SOFTWARE 3
#define IRQ_TIMER    7
#define IRQ_EXTERNAL 11

typedef void (*irq_handler_t)(void);

void irq_register(unsigned cause, irq_handler_t handler);
void irq_enable(void);
void irq_disable(void);
void irq_dispatch(unsigned long cause);

#endif
