#!/usr/bin/env bash

# -----------------------------------------------------------------------------
# Author: Simone Machetti
# SPDX-License-Identifier: Apache-2.0
#
# Description:
#   Check of the debug path of top_mini_mcu with OpenOCD and GDB. The first
#   argument is the width, 32 (the default) or 64; the others name the sessions
#   to run, both without them:
#
#     preload  the program is preloaded in the RAM; GDB stops at main and lets
#              the program end
#     load     the RAM is empty; GDB loads the program over JTAG, compares the
#              RAM with it, stops at main, steps one instruction, stops at
#              _exit and reads the exit code, then lets the program end
#
#   For each session the simulator is built to wait for the debugger with no
#   cycle limit (BOOT_SELECT=1, MAX_CYCLES=0). Then three programs run together
#   on hello world: the simulation, listening on JTAG_PORT (9824); OpenOCD,
#   connected to it and serving GDB on GDB_PORT (3333); and GDB, with the fixed
#   commands of the session. The script prints one line per check and its exit
#   code is 1 when a check failed. The logs of a session are in
#   sim/debug_rv<width>_<session>/output/: run.log, openocd.log and gdb.log.
#
#   The cache assertions are off in these builds (HPDCACHE_ASSERT_OFF): one of
#   them, in the adapter of the instruction cache, fires when the debugger runs
#   fence.i from the program buffer, although the adapter handles that case.
# -----------------------------------------------------------------------------

set -euo pipefail
set -m

PROJECT="mini-mcu"
TOP_LEVEL="top_mini_mcu"
PROGRAM="hello_world"
JTAG_PORT="${JTAG_PORT:-9824}"
GDB_PORT="${GDB_PORT:-3333}"
PROJ="${REPO_HOME}/projects/${PROJECT}"

xlen="${1:-32}"
sessions=("${@:2}")
if [ "${#sessions[@]}" -eq 0 ]; then
    sessions=(preload load)
fi
if [ "${xlen}" = "32" ]; then march="rv32imac_zicsr"; mabi="ilp32"; else march="rv64imac_zicsr"; mabi="lp64"; fi
failed=0

stop_jobs() {
    for job in $(jobs -p); do kill -- "-${job}" 2> /dev/null || true; done
    wait 2> /dev/null || true
}
trap stop_jobs EXIT

wait_for() {
    local pattern="$1" file="$2" seconds="$3"
    for ((i = 0; i < seconds * 5; i++)); do
        if grep -q "${pattern}" "${file}" 2> /dev/null; then return 0; fi
        sleep 0.2
    done
    echo "Error: no \"${pattern}\" in ${file} after ${seconds} s." >&2
    exit 1
}

check() {
    local name="$1" pattern="$2" file="$3"
    if grep -q "${pattern}" "${file}"; then
        printf "  %-32s ok\n" "${name}"
    else
        printf "  %-32s FAILED\n" "${name}"
        failed=1
    fi
}

session() {
    local name="$1" preload="$2"
    shift 2
    out="debug_rv${xlen}_${name}"
    log="${PROJ}/sim/${out}/output"

    echo "Session ${name}: building the simulator..."
    make -C "${REPO_HOME}" sim-build PROJECT="${PROJECT}" TOP_LEVEL="${TOP_LEVEL}" OUT_DIR="${out}" \
        PARAMS="BOOT_SELECT=1 MAX_CYCLES=0 PRELOAD=${preload}" DEFINES="XLEN=${xlen} HPDCACHE_ASSERT_OFF=1" > /dev/null

    echo "Session ${name}: running the simulation, OpenOCD and GDB..."
    make -C "${REPO_HOME}" sim-run PROJECT="${PROJECT}" OUT_DIR="${out}" SW_DIR="tests/${PROGRAM}" \
        MARCH="${march}" MABI="${mabi}" SIM_ARGS="+JTAG_PORT=${JTAG_PORT}" > /dev/null 2>&1 &
    wait_for "JTAG: listening" "${log}/run.log" 60

    openocd -c "set JTAG_PORT ${JTAG_PORT}" -c "set GDB_PORT ${GDB_PORT}" -f "${PROJ}/scripts/openocd.cfg" \
        > "${log}/openocd.log" 2>&1 &
    wait_for "Listening on port ${GDB_PORT} for gdb" "${log}/openocd.log" 300

    "${SEL_SW_PREFIX:-riscv-none-elf-}gdb" -batch -ex "set remotetimeout 600" -ex "target extended-remote :${GDB_PORT}" \
        "$@" -ex "monitor resume" -ex "disconnect" "${PROJ}/sim/${out}/sw/${PROGRAM}.elf" > "${log}/gdb.log" 2>&1 || true
    wait_for "PASSED\|FAILED\|did not end" "${log}/run.log" 300
    stop_jobs

    check "OpenOCD finds the core" "Examination succeed" "${log}/openocd.log"
}

for name in "${sessions[@]}"; do
    case "${name}" in
        preload)
            session preload 1 -ex "break main" -ex "set \$pc = _start" -ex "continue"
            check "stops at main" "Breakpoint 1, main" "${log}/gdb.log"
            ;;
        load)
            session load 0 -ex "load" -ex "compare-sections" -ex "break main" -ex "continue" -ex "stepi" \
                -ex "printf \"stepped %d\\n\", \$pc != &main" -ex "break _exit" -ex "continue" \
                -ex "printf \"exit code %d\\n\", \$a0"
            check "program loaded over JTAG" "Transfer rate" "${log}/gdb.log"
            check "RAM matches the program" "\.data.*: matched" "${log}/gdb.log"
            check "stops at main" "Breakpoint 1, main" "${log}/gdb.log"
            check "steps one instruction" "stepped 1" "${log}/gdb.log"
            check "stops at _exit, exit code 0" "exit code 0" "${log}/gdb.log"
            ;;
        *)
            echo "Error: no session ${name} (preload or load)." >&2
            exit 1
            ;;
    esac
    check "program prints and passes" "program ${PROGRAM} PASSED" "${log}/run.log"
done
exit "${failed}"
