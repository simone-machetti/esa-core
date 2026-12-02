// -----------------------------------------------------------------------------
// Author: Simone Machetti
// SPDX-License-Identifier: Apache-2.0
//
// Description:
//   Driver of the UART of top_mini_mcu, a 16550 with its registers 4 bytes
//   apart. See uart.h.
// -----------------------------------------------------------------------------

#include <stdint.h>
#include "top_mini_mcu_pkg.h"
#include "uart.h"

#define UART_REG(offset) (*(volatile uint8_t *)(uintptr_t)(UART_BASE + (offset)))

#define UART_RBR UART_REG(0x00)
#define UART_THR UART_REG(0x00)
#define UART_DLL UART_REG(0x00)
#define UART_IER UART_REG(0x04)
#define UART_DLM UART_REG(0x04)
#define UART_LCR UART_REG(0x0C)
#define UART_MCR UART_REG(0x10)
#define UART_LSR UART_REG(0x14)

#define UART_LCR_8N1  0x03
#define UART_LCR_DLAB 0x80
#define UART_MCR_LOOP 0x10
#define UART_LSR_DR   0x01
#define UART_LSR_THRE 0x20
#define UART_LSR_TEMT 0x40

void uart_init(void)
{
    UART_LCR = UART_LCR_DLAB;
    UART_DLL = 2;
    UART_DLM = 0;
    UART_LCR = UART_LCR_8N1;
}

void uart_putc(char c)
{
    while (!(UART_LSR & UART_LSR_THRE));
    UART_THR = c;
}

void uart_flush(void)
{
    while (!(UART_LSR & UART_LSR_TEMT));
}

int uart_rx_ready(void)
{
    return UART_LSR & UART_LSR_DR;
}

char uart_getc(void)
{
    while (!uart_rx_ready());
    return UART_RBR;
}

void uart_irq(unsigned mask)
{
    UART_IER = mask;
}

void uart_loopback(int on)
{
    UART_MCR = on ? UART_MCR_LOOP : 0;
}
