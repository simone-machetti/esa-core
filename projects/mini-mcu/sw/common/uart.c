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

#define UART_THR UART_REG(0x00)
#define UART_DLL UART_REG(0x00)
#define UART_DLM UART_REG(0x04)
#define UART_LCR UART_REG(0x0C)
#define UART_LSR UART_REG(0x14)

#define UART_LCR_8N1  0x03
#define UART_LCR_DLAB 0x80
#define UART_LSR_THRE 0x20
#define UART_LSR_TEMT 0x40

void uart_init(void)
{
    UART_LCR = UART_LCR_DLAB;
    UART_DLL = 1;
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
