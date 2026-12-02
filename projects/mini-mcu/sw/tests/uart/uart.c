// -----------------------------------------------------------------------------
// Author: Simone Machetti
// SPDX-License-Identifier: Apache-2.0
//
// Description:
//   Test of the UART in loopback: every character sent comes back, first read
//   by polling, then read by the handler of the receive interrupt, which goes
//   through the PLIC. Nothing is printed while the loopback is on, since the
//   output pin is held idle. The exit code is the number of errors.
// -----------------------------------------------------------------------------

#include <stdio.h>
#include "top_mini_mcu_pkg.h"
#include "plic.h"
#include "uart.h"

#define WAIT 2000

static const char    text[] = "Mini-MCU";
static volatile char received;
static volatile int  count;

static void uart_handler(void)
{
    received = uart_getc();
    count++;
}

int main(void)
{
    int errors = 0;

    uart_flush();
    uart_loopback(1);

    for (int i = 0; text[i]; i++) {
        uart_putc(text[i]);
        errors += (uart_getc() != text[i]);
    }

    plic_init();
    plic_enable(UART_IRQ, 1, uart_handler);
    uart_irq(UART_IRQ_RX);
    irq_enable();

    for (int i = 0; text[i]; i++) {
        uart_putc(text[i]);
        for (volatile int j = 0; j < WAIT && count == i; j++);
        errors += (count != i + 1) + (received != text[i]);
    }

    uart_irq(0);
    uart_flush();
    uart_loopback(0);

    printf("uart: characters received by interrupt %d, errors %d\n", count, errors);
    return errors;
}
