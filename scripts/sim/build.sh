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

gls_files=()
gls_flags=()
if [ -n "${SEL_GLS_FILELIST:-}" ]; then
    gls_files=("${SEL_GLS_FILELIST}")
    gls_flags=(-DPOST_SYN_SIM --x-initial fast --x-assign fast --output-split 20000
               -Wno-SPECIFYIGN -Wno-DECLFILENAME -Wno-UNUSEDSIGNAL -Wno-UNDRIVEN
               -f "${SEL_GLS_FILELIST}")
fi

src_files=()
while IFS= read -r f; do
    src_files+=("$f")
done < <(python3 "${REPO_HOME}/scripts/sim/sources.py" "${PROJ}/rtl" "${gls_files[@]}")

main_flags=(--binary)
if [ -f "${PROJ}/tb/${SEL_TB}.cpp" ]; then
    main_flags=(--cc --exe --build "${PROJ}/tb/${SEL_TB}.cpp")
fi

trace_flags=()
if [ "${SEL_VCD:-0}" = "1" ]; then
    trace_flags=(--trace --trace-max-array 0 --trace-max-width 0 --output-split 20000 -DVCD)
    if [ -n "${SEL_GLS_FILELIST:-}" ]; then
        trace_flags+=(--trace-underscore)
    fi
fi

verilator \
    -sv \
    --build-jobs "${SEL_BUILD_JOBS}" \
    "${main_flags[@]}" \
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
    "${gls_flags[@]}" \
    --top-module "${SEL_TB}" \
    "${PROJ}/tb/${SEL_TB}.sv" \
    -Mdir "${SIM}/build/obj_dir" \
    -o "${SIM}/build/simv" \
    | tee "${SIM}/output/compile.log"
