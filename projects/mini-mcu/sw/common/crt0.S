// -----------------------------------------------------------------------------
// Author: Simone Machetti
// SPDX-License-Identifier: Apache-2.0
//
// Description:
//   Startup code and trap entry of a bare-metal program. _start is the first
//   instruction of the image, where the boot ROM jumps: it sets the global and
//   stack pointers, sets the trap address, clears .bss, enables the FPU when
//   the program is built for one, initializes the UART and calls main; the
//   value main returns is the exit code. There is no copy of .data, since the
//   image is preloaded in the RAM. The core has one trap entry (direct mode):
//   it restores the global and stack pointers and passes the cause, the address
//   and the value of the trap to trap_handler, which does not return.
// -----------------------------------------------------------------------------

    .section .text.init
    .globl   _start
_start:
    .option push
    .option norelax
    la      gp, __global_pointer$
    .option pop
    la      sp, _stack_top
    la      t0, trap_entry
    csrw    mtvec, t0
    la      t0, _bss_start
    la      t1, _bss_end
1:
    bgeu    t0, t1, 2f
    sw      zero, 0(t0)
    addi    t0, t0, 4
    j       1b
2:
#ifdef __riscv_flen
    li      t0, 0x6000
    csrs    mstatus, t0
    csrw    fcsr, zero
#endif
    call    uart_init
    li      a0, 0
    li      a1, 0
    call    main
    tail    exit

    .balign 4
trap_entry:
    .option push
    .option norelax
    la      gp, __global_pointer$
    .option pop
    la      sp, _stack_top
    csrr    a0, mcause
    csrr    a1, mepc
    csrr    a2, mtval
    tail    trap_handler
