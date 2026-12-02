#!/usr/bin/env python3

# -----------------------------------------------------------------------------
# Author: Simone Machetti
# SPDX-License-Identifier: Apache-2.0
#
# Description:
#   Compares the trace of a simulation (trace.log, written by the testbench when
#   compiled with RVFI_ENABLE) with the one of Spike, the RISC-V reference
#   simulator. Runs Spike on the same program with the memory map of
#   top_mini_mcu, for as many instructions as the simulation, saves its commit
#   log as spike.log next to the trace, and compares the two instruction by
#   instruction, from the entry of the program to the write of tohost: address,
#   instruction, register written with its value, address of a memory access
#   and data of a store. Prints the first difference and exits with 1; exits
#   with 0 when the traces match. The comparison ends without an error at the
#   first read of a peripheral that returns a different value: the peripherals
#   of Spike are not ours and have no notion of our time, so the two runs are
#   not comparable from there on.
#
# Usage:
#   trace_compare.py <program.elf> <trace.log> <isa>
# -----------------------------------------------------------------------------

import itertools
import os
import re
import shutil
import struct
import subprocess
import sys
import threading
from pathlib import Path

PROJECT = Path(__file__).resolve().parents[1]

LINE    = re.compile(r"core\s+\d+: \d 0x([0-9a-f]+) \(0x([0-9a-f]+)\)(.*)")
ECALL   = 0x73
MARGIN  = 64
TIMEOUT = 60

def memory_map():
    text = (PROJECT / "sw/system/top_mini_mcu_pkg.h").read_text()
    return {name: int(value, 0) for name, value in re.findall(r"#define (\w+) +(\w+)", text)}

def entry(elf):
    header = Path(elf).read_bytes()[:32]
    return struct.unpack_from("<Q" if header[4] == 2 else "<I", header, 24)[0]

def run_spike(elf, isa, log, ram_base, ram_size, lines):
    if shutil.which("spike") is None:
        sys.exit("Error: spike not found (add it to PATH).")
    command = ["spike", f"--isa={isa}", "--priv=m", "--pmpregions=0", "--triggers=0",
               f"-m0x{ram_base:x}:0x{ram_size:x}", "--log-commits"]
    read_fd, write_fd = os.pipe()
    spike = subprocess.Popen(command + [f"--log=/dev/fd/{write_fd}", str(elf)], pass_fds=[write_fd],
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    os.close(write_fd)
    timer = threading.Timer(TIMEOUT, spike.kill)
    timer.start()
    with open(read_fd) as pipe:
        log.write_text("".join(itertools.islice(pipe, lines)))
    timer.cancel()
    spike.kill()
    spike.wait()

def parse(path, start, tohost):
    items = []
    for line in Path(path).read_text().splitlines():
        match = LINE.match(line)
        if not match:
            continue
        pc, insn = int(match.group(1), 16), int(match.group(2), 16)
        if (not items and pc != start) or insn == ECALL:
            continue
        tokens = match.group(3).split()
        regs, mem = [], []
        while tokens:
            token = tokens.pop(0)
            if re.fullmatch(r"[xf]\d+", token):
                regs.append((token, int(tokens.pop(0), 16)))
            elif token == "mem":
                addr = int(tokens.pop(0), 16)
                data = int(tokens.pop(0), 16) if tokens and tokens[0].startswith("0x") else None
                mem.append((addr, data))
            elif token.startswith("c"):
                tokens.pop(0)
        stores = [addr for addr, data in mem if data is not None]
        mem    = [(addr, data) for addr, data in mem if data is not None or addr not in stores]
        items.append((pc, insn, sorted(regs), mem, line))
        if any(addr == tohost and data is not None for addr, data in mem):
            break
    return items

def main():
    if len(sys.argv) != 4:
        sys.exit("Usage: trace_compare.py <program.elf> <trace.log> <isa>")
    elf, trace, isa = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3]
    log = trace.with_name("spike.log")

    consts = memory_map()
    ram_base, ram_size = consts["RAM_BASE"], consts["RAM_SIZE"]
    tohost = ram_base + ram_size - 16

    sim = parse(trace, entry(elf), tohost)
    run_spike(elf, isa, log, ram_base, ram_size, len(trace.read_text().splitlines()) + MARGIN)
    spike = parse(log, entry(elf), tohost)

    for index, (a, b) in enumerate(zip(sim, spike)):
        if a[:4] != b[:4]:
            device = a[:2] == b[:2] and a[3] == b[3] and any(
                data is None and not ram_base <= addr < ram_base + ram_size for addr, data in a[3])
            if device:
                print(f"Traces match for {index} of {len(sim)} instructions, up to a device read that differs:")
            else:
                print(f"Traces differ at instruction {index + 1}:")
            print(f"  simulation: {a[4]}")
            print(f"  spike:      {b[4]}")
            sys.exit(0 if device else 1)
    if len(sim) != len(spike):
        print(f"Traces differ in length: simulation {len(sim)}, spike {len(spike)} instructions.")
        sys.exit(1)
    print(f"Traces match: {len(sim)} instructions.")

if __name__ == "__main__":
    main()
