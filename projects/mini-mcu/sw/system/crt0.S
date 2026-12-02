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
//   image is preloaded in the RAM.
//
//   The core has one trap entry (direct mode), which tells the two kinds of
//   trap apart from mcause. An interrupt saves the registers a C function may
//   change on the stack of the interrupted program, calls irq_dispatch with the
//   cause, restores them and returns with mret; the floating-point registers
//   are not saved, so a handler must not use them. An exception restores the
//   global and stack pointers and passes the cause, the address and the value
//   of the trap to trap_handler, which does not return.
// -----------------------------------------------------------------------------

#if __riscv_xlen == 64
#define REG_S    sd
#define REG_L    ld
#define REG_SIZE 8
#else
#define REG_S    sw
#define REG_L    lw
#define REG_SIZE 4
#endif

    .macro  frame op
    .set    offset, 0
    .irp    reg, ra, t0, t1, t2, t3, t4, t5, t6, a0, a1, a2, a3, a4, a5, a6, a7
    \op     \reg, offset(sp)
    .set    offset, offset + REG_SIZE
    .endr
    .endm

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
    csrw    mscratch, t0
    csrr    t0, mcause
    bgez    t0, 1f
    csrr    t0, mscratch
    addi    sp, sp, -16 * REG_SIZE
    frame   REG_S
    csrr    a0, mcause
    call    irq_dispatch
    frame   REG_L
    addi    sp, sp, 16 * REG_SIZE
    mret
1:
    .option push
    .option norelax
    la      gp, __global_pointer$
    .option pop
    la      sp, _stack_top
    csrr    a0, mcause
    csrr    a1, mepc
    csrr    a2, mtval
    tail    trap_handler
