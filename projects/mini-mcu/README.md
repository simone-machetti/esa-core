# Mini-MCU

Mini-MCU is a small RISC-V microcontroller for explorations. It is a complete system that runs bare-metal programs in simulation, so that a change to the CPU core, or to anything around it, can be measured on real code and then taken through the ASIC flow.

This project plugs into the repository-level EDA flow. See the [root README](../../README.md) for the `make` targets, their generic parameters, and the typical pipeline. This document covers the parts specific to `mini-mcu`.

## Quick start

```bash
source ../../sourceme.sh   # or: source sourceme.sh from the repository root

make sim PROJECT=mini-mcu TOP_LEVEL=top_mini_mcu OUT_DIR=sim_hello SW_DIR=tests/hello_world
```

`mini-mcu` is selected with `PROJECT=mini-mcu` on every `make` command. The run builds the program, compiles the simulator and prints what the program sends over the UART, then a `PASSED` or `FAILED` line. Results go to `sim/sim_hello/`: the logs and the instruction trace in `output/`, the program and its disassembly in `sw/`.

## Design

`top_mini_mcu` is made of five subsystems around an AXI4 crossbar:

| Subsystem              | Content                                                                                        |
| ---------------------- | ---------------------------------------------------------------------------------------------- |
| `cpu_subsystem`        | The core, `top_esa_core`, and its instruction and data caches                                  |
| `bus_subsystem`        | The AXI4 crossbar, with the core and the debug module as masters                               |
| `memory_subsystem`     | The boot ROM and the RAM, with an adapter that resolves the atomic accesses of the A extension |
| `peripheral_subsystem` | The timer and software interrupts (CLINT), the interrupt controller (PLIC) and the UART        |
| `debug_subsystem`      | The RISC-V debug module behind JTAG                                                            |

The core is the block under exploration and the only one meant for synthesis; today it is the pipeline of the OpenHW CVA6, kept in its own repository. The rest exists to run and debug programs on it. Every component that is not ours is vendored unmodified, the hardware under [rtl/vendor/](rtl/vendor/) and the software under [sw/vendor/](sw/vendor/), one folder and one manifest per repository; `make vendor PROJECT=mini-mcu` fetches them again with [scripts/vendor.py](scripts/vendor.py).

After reset the core starts in the boot ROM, which either jumps to the program in the RAM or waits for the debugger. The memory map is in [rtl/top_mini_mcu_pkg.sv](rtl/top_mini_mcu_pkg.sv), the only place the hardware and the software take it from:

| Region   | Base          | Size    |
| -------- | ------------- | ------- |
| Debug    | `0x0000_0000` | 4 KiB   |
| Boot ROM | `0x0001_0000` | 4 KiB   |
| CLINT    | `0x0200_0000` | 768 KiB |
| PLIC     | `0x0C00_0000` | 64 MiB  |
| UART     | `0x1000_0000` | 4 KiB   |
| RAM      | `0x8000_0000` | 16 MiB  |

## Top-level modules

| Top-level      | Testbench         | Description                             |
| -------------- | ----------------- | --------------------------------------- |
| `top_mini_mcu` | `tb_top_mini_mcu` | The whole system, for simulation        |
| `top_esa_core` | none yet          | The core alone, the block to synthesize |

## Configuration

The core is configured with preprocessor defines, passed as `DEFINES="KEY=VAL ..."` to `make sim` and `make syn`:

| Define       | Default | Meaning                                            |
| ------------ | ------- | -------------------------------------------------- |
| `XLEN`       | `32`    | Width of the core: `32` or `64`                    |
| `DUAL_ISSUE` | `0`     | `1` issues up to two instructions per cycle        |
| `FPU`        | `0`     | `1` adds the FPU: F at 32 bits, F and D at 64 bits |
| `CVXIF`      | `0`     | `1` enables the coprocessor interface              |

The program must be compiled for the same instruction set, with `MARCH` and `MABI`:

| `XLEN` | `FPU` | `MARCH`                    | `MABI`   |
| ------ | ----- | -------------------------- | -------- |
| `32`   | `0`   | `rv32imac_zicsr` (default) | `ilp32`  |
| `32`   | `1`   | `rv32imafc_zicsr`          | `ilp32f` |
| `64`   | `0`   | `rv64imac_zicsr`           | `lp64`   |
| `64`   | `1`   | `rv64imafdc_zicsr`         | `lp64d`  |

For example, the 64-bit dual-issue system:

```bash
make sim PROJECT=mini-mcu TOP_LEVEL=top_mini_mcu OUT_DIR=sim_hello64 SW_DIR=tests/hello_world \
    DEFINES="XLEN=64 DUAL_ISSUE=1" MARCH=rv64imac_zicsr MABI=lp64
```

## Testbenches

`tb_top_mini_mcu` loads the boot ROM and the program into the memories, prints every character the program sends over the UART, and ends the run when the program exits: `PASSED` for exit code 0, an error for any other code. Its parameters are passed as `PARAMS="KEY=VAL ..."`:

| Parameter     | Default   | Meaning                                                          |
| ------------- | --------- | ---------------------------------------------------------------- |
| `MAX_CYCLES`  | `1000000` | Clock cycles after which the run is stopped as failed            |
| `BOOT_SELECT` | `0`       | Boot ROM entry: `0` jumps to the RAM, `1` waits for the debugger |

With `VCD=1` the run dumps `activity.vcd`, limited to the core. Every run also writes `trace_hart_0.dasm`, the cycle and address of each instruction the core completes. The bench has no gate-level branch yet.

## Software

| Folder                | Content                                                                                                                                             |
| --------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------- |
| `sw/system/`          | Startup code and trap entry, the default exception handler and the interrupt table, C library hooks, linker script and the header of the memory map |
| `sw/drivers/`         | One driver per peripheral: `uart`, `clint`, `plic`                                                                                                  |
| `sw/boot_rom/`        | The boot ROM code                                                                                                                                   |
| `sw/tests/<program>/` | One folder per program of ours                                                                                                                      |
| `sw/vendor/`          | Vendored software: the RISC-V ISA tests                                                                                                             |

A program is plain C with a `main`: `printf` goes to the UART and the value `main` returns is the exit code of the run. To add one, put its sources in a new folder under `sw/tests/` and select it with `SW_DIR=tests/<program>`. `SW` picks single files out of a folder that holds several programs, as the ISA tests do. The system and the drivers are compiled into every program; what a program does not use is dropped at link time.

The constants of the memory map reach the C code through `sw/system/top_mini_mcu_pkg.h`. It is generated from [rtl/top_mini_mcu_pkg.sv](rtl/top_mini_mcu_pkg.sv) by [scripts/pkg2h.py](scripts/pkg2h.py), which `make sw-pkg` runs and every build runs first: do not edit it by hand, and commit it when the package changes.

To try several programs on the same hardware, build the simulator once and run each program on it:

```bash
make sim-build PROJECT=mini-mcu TOP_LEVEL=top_mini_mcu OUT_DIR=sim_sw
make sim-run   PROJECT=mini-mcu OUT_DIR=sim_sw SW_DIR=tests/hello_world
```

### Interrupts

The core has a single trap entry, so the table of handlers is in software, on two levels:

| Level                                                               | Table              | Filled with    | Header                      |
| ------------------------------------------------------------------- | ------------------ | -------------- | --------------------------- |
| Cause of the interrupt: software and timer (CLINT), external (PLIC) | in `sw/system/`    | `irq_register` | [trap.h](sw/system/trap.h)  |
| Source of an external interrupt: the UART is source `UART_IRQ`      | in the PLIC driver | `plic_enable`  | [plic.h](sw/drivers/plic.h) |

A handler is a plain C function. It runs with the interrupts off, must remove the reason of its interrupt in the peripheral before it returns, and must not use floating point: the trap entry saves the integer registers only. An exception does not return: the default handler prints its cause and ends the program with exit code 1.

Three things to know about the peripherals:

- **Timer:** its compare register is 0 after reset, so the timer interrupt is already active. Set a time, or `CLINT_TIMER_OFF`, before enabling it.
- **UART:** the driver uses divisor 2, one bit every 32 clock cycles. At divisor 1 the receiver of this UART has no clock; it can only send.
- **Access time:** a peripheral register is slower to reach than the RAM: about 12 clock cycles for a read and 7 for a write, measured in a loop where a RAM read takes 5.

### Peripheral tests

One program per peripheral, each self-checking, with the number of errors as exit code:

| Program       | Checks                                                                                                                                                 |
| ------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `tests/clint` | the timer interrupt, taken once and at its time, and the software interrupt                                                                            |
| `tests/plic`  | an external interrupt through the PLIC: masked by the threshold, held pending, taken once when let through, and not taken while its source is disabled |
| `tests/uart`  | the UART in loopback: characters received by polling and by the receive interrupt                                                                      |

## ISA tests

The official RISC-V ISA tests ([riscv-tests](https://github.com/riscv-software-src/riscv-tests)) are vendored unmodified under `sw/vendor/riscv_tests/`. They are built and run like any other program. The tests are written with a handful of macros that each target defines in its environment; ours, [riscv_test.h](sw/vendor/riscv_test_env/mini_mcu/riscv_test.h), maps them onto our startup code, so a test is our `main` and ends through our `exit`, with the number of the failing check as exit code.

The environment sits beside the upstream ones in `sw/vendor/riscv_test_env/`. Vendoring recreates that folder, so the file is added by a patch, [sw/vendor/patches/riscv_test_env/](sw/vendor/patches/riscv_test_env/): to change it, edit the patch, or edit the file and write the patch again from it, then run `make vendor`.

A test needs two folders on its include path, the environment and the check macros. One test, by hand:

```bash
make sim PROJECT=mini-mcu TOP_LEVEL=top_mini_mcu OUT_DIR=sim_add SW_DIR=vendor/riscv_tests/isa/rv32ui SW=add \
    SW_INCLUDES="vendor/riscv_test_env/mini_mcu vendor/riscv_tests/isa/macros/scalar"
```

[scripts/isa_tests.sh](scripts/isa_tests.sh) runs every test that applies on the eight configurations of the core (32 and 64 bits, single and dual issue, with and without the FPU), about 1,100 runs in four minutes:

```bash
bash projects/mini-mcu/scripts/isa_tests.sh              # every configuration
bash projects/mini-mcu/scripts/isa_tests.sh rv32_single  # one or more of them
```

It builds each simulator once, runs the tests on it, and prints a table of the tests passed over the tests run, per configuration and group, followed by the failed tests. The logs are in `sim/isa_<configuration>/output/`.

| Group                          | Covers                                          | Runs on                            |
| ------------------------------ | ----------------------------------------------- | ---------------------------------- |
| `ui`                           | Base integer instructions                       | every configuration                |
| `um`                           | Multiply and divide                             | every configuration                |
| `ua`                           | Atomics                                         | every configuration                |
| `uc`                           | Compressed instructions                         | every configuration                |
| `uzba`, `uzbb`, `uzbc`, `uzbs` | Bit manipulation                                | every configuration                |
| `mi`                           | Machine mode: CSRs, traps, illegal instructions | every configuration                |
| `uf`                           | Single-precision floating point                 | configurations with the FPU        |
| `ud`                           | Double-precision floating point                 | 64-bit configurations with the FPU |

Three tests are not vendored, because they need what the core does not have: `ui/ma_data` (misaligned data accesses, on which the core traps), `mi/breakpoint` (the debug trigger registers) and `mi/pmpaddr` (physical memory protection). The supervisor-mode tests are left out for the same reason: the core has machine mode only. To bring one back, remove it from the exclusions of [sw/vendor/riscv_tests.vendor.hjson](sw/vendor/riscv_tests.vendor.hjson) and run `make vendor`; the script runs every test it finds.

## Experiments (automation scripts)

_None yet._ Add sweeps, generators, floorplans and pin plans under [scripts/](scripts/), run directly with `bash` / `python`.
