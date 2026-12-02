// -----------------------------------------------------------------------------
// Author: Simone Machetti
// SPDX-License-Identifier: Apache-2.0
//
// Description:
//   Driver of the UART of top_mini_mcu, a 16550. Its interrupt is source
//   UART_IRQ of the PLIC.
//
//     uart_init      8 data bits, no parity, 1 stop bit, divisor 2 (one bit
//                    lasts 32 clock cycles): the receiver has no clock at
//                    divisor 1
//     uart_putc      waits for the transmitter to be free and sends a character
//     uart_flush     waits until every character has left the transmitter
//     uart_rx_ready  1 when a received character is waiting
//     uart_getc      waits for a character and returns it
//     uart_irq       interrupts the UART raises: UART_IRQ_RX when a character
//                    has been received (uart_getc removes its reason),
//                    UART_IRQ_TX when the transmitter is free (uart_putc or
//                    turning it off removes it), both, or 0 for none
//     uart_loopback  1 connects the transmitter to the receiver inside the
//                    UART and holds the output pin idle; 0 is normal operation
// -----------------------------------------------------------------------------

#ifndef UART_H
#define UART_H

#define UART_IRQ_RX 0x1
#define UART_IRQ_TX 0x2

void uart_init(void);
void uart_putc(char c);
void uart_flush(void);
int  uart_rx_ready(void);
char uart_getc(void);
void uart_irq(unsigned mask);
void uart_loopback(int on);

#endif
