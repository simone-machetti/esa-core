// -----------------------------------------------------------------------------
// Author: Simone Machetti
// SPDX-License-Identifier: Apache-2.0
//
// Description:
//   Traps of the core: what happens after the trap entry of crt0.S, which
//   calls trap_handler for an exception and irq_dispatch for an interrupt.
//
//   An exception does not return. The default trap_handler prints the cause,
//   the address and the value of the trap and ends the program with exit code
//   1; it is weak, so a program can define its own.
//
//   An interrupt returns to the program. The core has one trap entry, so the
//   table of handlers is in software: irq_dispatch calls the handler
//   registered for the cause of the interrupt. A handler is a plain C function;
//   it runs with the interrupts off, must remove the reason of its interrupt
//   before it returns, and must not use floating point.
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

#ifndef TRAP_H
#define TRAP_H

#define IRQ_SOFTWARE 3
#define IRQ_TIMER    7
#define IRQ_EXTERNAL 11

typedef void (*irq_handler_t)(void);

void trap_handler(unsigned long cause, unsigned long epc, unsigned long tval);
void irq_register(unsigned cause, irq_handler_t handler);
void irq_enable(void);
void irq_disable(void);
void irq_dispatch(unsigned long cause);

#endif
