// -----------------------------------------------------------------------------
// Author: Simone Machetti
// SPDX-License-Identifier: Apache-2.0
//
// Description:
//   Driver of the CLINT of top_mini_mcu: the timer and the software interrupt
//   of the core. The time counts the ticks of the real-time clock. The time of
//   the timer interrupt is 0 after reset, so that interrupt is already active:
//   set a time, or CLINT_TIMER_OFF, before enabling it. The registers are read
//   and written 32 bits at a time, at 32 and at 64 bits. A function that writes
//   reads the register back before it returns, so the write has reached the
//   CLINT by then and a handler can return right after removing its interrupt.
//
//     clint_time          current time, 64 bits
//     clint_timer_set     time of the timer interrupt (IRQ_TIMER): it stays
//                         active from that time until a later one is set;
//                         CLINT_TIMER_OFF sets none
//     clint_software_set  raises (1) or clears (0) the software interrupt
//                         (IRQ_SOFTWARE)
// -----------------------------------------------------------------------------

#ifndef CLINT_H
#define CLINT_H

#include <stdint.h>

#define CLINT_TIMER_OFF UINT64_MAX

uint64_t clint_time(void);
void     clint_timer_set(uint64_t time);
void     clint_software_set(int on);

#endif
