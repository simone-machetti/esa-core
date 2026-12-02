// -----------------------------------------------------------------------------
// Author: Simone Machetti
// SPDX-License-Identifier: Apache-2.0
//
// Description:
//   Test of the PLIC, with the transmit interrupt of the UART as source. The
//   interrupt is not taken while the threshold masks its priority or while the
//   source is disabled, stays pending meanwhile, and is taken once when it is
//   let through. The handler turns the interrupt off in the UART and returns to
//   the program. The exit code is the number of errors.
// -----------------------------------------------------------------------------

#include <stdio.h>
#include "top_mini_mcu_pkg.h"
#include "plic.h"
#include "uart.h"

#define PRIORITY 3
#define WAIT     200

static volatile int count;

static void uart_handler(void)
{
    uart_irq(0);
    count++;
}

static void wait(void)
{
    for (volatile int i = 0; i < WAIT; i++);
}

int main(void)
{
    int errors = 0;

    plic_init();
    plic_enable(UART_IRQ, PRIORITY, uart_handler);
    irq_enable();

    plic_threshold(PRIORITY);
    uart_irq(UART_IRQ_TX);
    wait();
    errors += (count != 0) + !(plic_pending() & (1U << UART_IRQ));

    plic_threshold(PRIORITY - 1);
    wait();
    errors += (count != 1) + ((plic_pending() & (1U << UART_IRQ)) != 0);

    plic_disable(UART_IRQ);
    uart_irq(UART_IRQ_TX);
    wait();
    errors += (count != 1);

    plic_enable(UART_IRQ, PRIORITY, uart_handler);
    wait();
    errors += (count != 2);

    printf("plic: interrupts %d, errors %d\n", count, errors);
    return errors;
}
