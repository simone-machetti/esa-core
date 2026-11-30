// -----------------------------------------------------------------------------
// Author: Simone Machetti
// SPDX-License-Identifier: Apache-2.0
//
// Description:
//   Hooks the C library (newlib-nano) needs on bare metal. _write sends the
//   characters to the UART, whatever the file. _sbrk grows the heap from the
//   end of the program towards the stack. _exit waits for the UART to finish
//   and writes the exit code to tohost, shifted left by one with bit 0 set,
//   which ends the simulation. The others are the minimum for standard output
//   to work as a terminal.
// -----------------------------------------------------------------------------

#include <stddef.h>
#include <stdint.h>
#include <sys/stat.h>
#include "uart.h"

extern char              _heap_start;
extern volatile uint32_t tohost;

int _write(int fd, const char *buf, size_t len)
{
    for (size_t i = 0; i < len; i++) {
        uart_putc(buf[i]);
    }
    return len;
}

void *_sbrk(ptrdiff_t incr)
{
    static char *heap = &_heap_start;
    char        *prev = heap;

    if (heap + incr > (char *)__builtin_frame_address(0)) {
        return (void *)-1;
    }
    heap += incr;
    return prev;
}

void _exit(int code)
{
    uart_flush();
    tohost = ((uint32_t)code << 1) | 1;
    while (1);
}

int _fstat(int fd, struct stat *st)
{
    st->st_mode = S_IFCHR;
    return 0;
}

int _isatty(int fd)
{
    return 1;
}

int _close(int fd)
{
    return -1;
}

int _lseek(int fd, int offset, int whence)
{
    return 0;
}

int _read(int fd, char *buf, size_t len)
{
    return 0;
}
