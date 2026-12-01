// -----------------------------------------------------------------------------
// Author: Simone Machetti
// SPDX-License-Identifier: Apache-2.0
//
// Description:
//   Environment of the RISC-V ISA tests (sw/vendor/riscv_tests) for
//   top_mini_mcu: the macros every test is written with, mapped onto the
//   startup code of sw/common, so that a test is built and run like any other
//   program. It sits beside the environments of the upstream repository, and
//   is added to the vendored folder by a patch (sw/vendor/patches). The body of
//   the test is main. A test ends by calling exit with 0 when it passes, or
//   with the number of the failing check, which the tests keep in TESTNUM. The
//   tests use every register as data, the stack and global pointers included,
//   so both are restored before exit.
//
//   Before the body, mstatus is cleared and the mode macro of the test is
//   applied, which enables the FPU for the floating-point tests. A test that
//   defines mtvec_handler takes the traps; the others leave them to the handler
//   of sw/common. Linker relaxation is off, since it relies on the global
//   pointer, and compressed code is off unless a test turns it on, as in the
//   reference build of the tests.
// -----------------------------------------------------------------------------

#ifndef RISCV_TEST_H
#define RISCV_TEST_H

#include "../encoding.h"

#define TESTNUM gp

#define RVTEST_FP_ENABLE                                                       \
        li      a0, MSTATUS_FS & (MSTATUS_FS >> 1);                            \
        csrs    mstatus, a0;                                                   \
        csrwi   fcsr, 0

#define RVTEST_ENABLE_MACHINE                                                  \
        li      a0, MSTATUS_MPP;                                               \
        csrs    mstatus, a0

#define RVTEST_RV32U  .macro init; .endm
#define RVTEST_RV64U  .macro init; .endm
#define RVTEST_RV32UF .macro init; RVTEST_FP_ENABLE; .endm
#define RVTEST_RV64UF .macro init; RVTEST_FP_ENABLE; .endm
#define RVTEST_RV32M  .macro init; RVTEST_ENABLE_MACHINE; .endm
#define RVTEST_RV64M  .macro init; RVTEST_ENABLE_MACHINE; .endm

#define RVTEST_CODE_BEGIN                                                      \
        .option norelax;                                                       \
        .option norvc;                                                         \
        .weak   mtvec_handler;                                                 \
        .text;                                                                 \
        .balign 4;                                                             \
        .globl  main;                                                          \
main:                                                                          \
        la      t0, mtvec_handler;                                             \
        beqz    t0, 1f;                                                        \
        csrw    mtvec, t0;                                                     \
1:      csrwi   mstatus, 0;                                                    \
        init;                                                                  \
        li      TESTNUM, 0

#define RVTEST_CODE_END                                                        \
        unimp

#define RVTEST_EXIT                                                            \
        la      gp, __global_pointer$;                                         \
        la      sp, _stack_top;                                                \
        call    exit

#define RVTEST_PASS                                                            \
        li      a0, 0;                                                         \
        RVTEST_EXIT

#define RVTEST_FAIL                                                            \
        mv      a0, TESTNUM;                                                   \
        RVTEST_EXIT

#define RVTEST_DATA_BEGIN                                                      \
        .balign 16

#define RVTEST_DATA_END                                                        \
        .balign 16

#endif
