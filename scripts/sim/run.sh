#!/usr/bin/env bash

# -----------------------------------------------------------------------------
# Author: Simone Machetti
# SPDX-License-Identifier: Apache-2.0
# -----------------------------------------------------------------------------

set -euo pipefail

PROJ="${REPO_HOME}/projects/${SEL_PROJECT}"
SIM="${PROJ}/sim/${SEL_OUT_DIR}"

g_flags=()
if [ "${SEL_PARAMS}" != "none" ]; then
    for param in ${SEL_PARAMS}; do
        g_flags+=("-G${param}")
    done
fi

d_flags=()
if [ "${SEL_DEFINES}" != "none" ]; then
    for define in ${SEL_DEFINES}; do
        d_flags+=("-D${define}")
    done
fi

inc_flags=()
while IFS= read -r d; do
    inc_flags+=(-I"$d")
done < <(find "${PROJ}/rtl" -type d | sort)

vlt_files=()
while IFS= read -r f; do
    vlt_files+=("$f")
done < <(find "${PROJ}/rtl" -name "*.vlt" | sort)

src_files=()
while IFS= read -r f; do
    src_files+=("$f")
done < <(python3 "${REPO_HOME}/scripts/sim/sources.py" "${PROJ}/rtl")

run_args=()
if [ "${SEL_SW}" != "none" ]; then
    run_args+=("+SW_DIR=${SIM}/sw" "+SW=${SEL_SW}")
fi

trace_flags=()
if [ "${SEL_VCD:-0}" = "1" ]; then
    trace_flags=(--trace --trace-max-array 0 --trace-max-width 0 --output-split 20000 -DVCD)
fi

verilator \
    -sv \
    --build-jobs "${SEL_BUILD_JOBS}" \
    --binary \
    --timing \
    "${trace_flags[@]}" \
    -Wall \
    -Wno-fatal \
    -DCLK_PERIOD_NS="${SEL_CLK_PERIOD_NS}" \
    "${g_flags[@]}" \
    "${d_flags[@]}" \
    "${inc_flags[@]}" \
    "${vlt_files[@]}" \
    "${src_files[@]}" \
    --top-module "${SEL_TB}" \
    "${PROJ}/tb/${SEL_TB}.sv" \
    -Mdir "${SIM}/build/obj_dir" \
    -o "${SIM}/build/simv" \
    | tee "${SIM}/output/compile.log"

cd "${SIM}/output"

exec "${SIM}/build/simv" "${run_args[@]}" "$@" \
    | tee "${SIM}/output/run.log"
