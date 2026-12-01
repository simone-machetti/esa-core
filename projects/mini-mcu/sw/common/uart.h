// -----------------------------------------------------------------------------
// Author: Simone Machetti
// SPDX-License-Identifier: Apache-2.0
//
// Description:
//   Driver of the UART of top_mini_mcu, transmit side only.
//
//     uart_init   8 data bits, no parity, 1 stop bit, minimum divisor (one bit
//                 lasts 16 clock cycles)
//     uart_putc   waits for the transmitter to be free and sends a character
//     uart_flush  waits until every character has left the transmitter
// -----------------------------------------------------------------------------

#ifndef UART_H
#define UART_H

void uart_init(void);
void uart_putc(char c);
void uart_flush(void);

#endif
