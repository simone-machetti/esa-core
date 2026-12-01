# Mini-MCU

Mini-MCU is a small RISC-V microcontroller for explorations. It is a complete system that runs bare-metal programs in simulation, so that a change to the CPU core, or to anything around it, can be measured on real code and then taken through the ASIC flow.

This project plugs into the repository-level EDA flow. See the [root README](../../README.md) for the `make` targets, their generic parameters, and the typical pipeline. This document covers the parts specific to `mini-mcu`.

## Quick start

```bash
source ../../sourceme.sh   # or: source sourceme.sh from the repository root

make sim PROJECT=mini-mcu TOP_LEVEL=top_mini_mcu OUT_DIR=sim_hello SW=hello_world SW_PKG=top_mini_mcu_pkg
```

`mini-mcu` is selected with `PROJECT=mini-mcu` on every `make` command. The run builds the program, compiles the simulator and prints what the program sends over the UART, then a `PASSED` or `FAILED` line. Results go to `sim/sim_hello/`: the logs and the instruction trace in `output/`, the program and its disassembly in `sw/`.

## Design

`top_mini_mcu` is made of five subsystems around an AXI4 crossbar:

| Subsystem              | Content                                                                                 |
| ---------------------- | --------------------------------------------------------------------------------------- |
| `cpu_subsystem`        | The core, `top_esa_core`, and its instruction and data caches                           |
| `bus_subsystem`        | The AXI4 crossbar, with the core and the debug module as masters                        |
| `memory_subsystem`     | The boot ROM and the RAM                                                                |
| `peripheral_subsystem` | The timer and software interrupts (CLINT), the interrupt controller (PLIC) and the UART |
| `debug_subsystem`      | The RISC-V debug module behind JTAG                                                     |

The core is the block under exploration and the only one meant for synthesis; today it is the pipeline of the OpenHW CVA6, kept in its own repository. The rest exists to run and debug programs on it. Every component that is not ours is vendored unmodified under [rtl/vendor/](rtl/vendor/), one folder and one manifest per repository; `make vendor PROJECT=mini-mcu` fetches them again.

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
make sim PROJECT=mini-mcu TOP_LEVEL=top_mini_mcu OUT_DIR=sim_hello64 SW=hello_world SW_PKG=top_mini_mcu_pkg \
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

| Folder                | Content                                                                    |
| --------------------- | -------------------------------------------------------------------------- |
| `sw/common/`          | Startup code, trap handler, C library hooks, UART driver and linker script |
| `sw/boot_rom/`        | The boot ROM code                                                          |
| `sw/tests/<program>/` | One folder per program; `SW=<program>` selects it                          |

A program is plain C with a `main`: `printf` goes to the UART and the value `main` returns is the exit code of the run. To add one, put its sources in a new folder under `sw/tests/`. The constants of the memory map reach the C code through `top_mini_mcu_pkg.h`, which the flow generates from the hardware package named by `SW_PKG`.

## Experiments (automation scripts)

_None yet._ Add sweeps, generators, floorplans and pin plans under [scripts/](scripts/), run directly with `bash` / `python`.
