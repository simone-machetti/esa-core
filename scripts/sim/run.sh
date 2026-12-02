#!/usr/bin/env bash

# -----------------------------------------------------------------------------
# Author: Simone Machetti
# SPDX-License-Identifier: Apache-2.0
# -----------------------------------------------------------------------------

set -euo pipefail

SIM="${REPO_HOME}/projects/${SEL_PROJECT}/sim/${SEL_OUT_DIR}"

run_args=()
if [ "${SEL_SW_DIR}" != "none" ]; then
    run_args+=("+SW_BUILD_DIR=${SIM}/sw" "+SW=${SEL_SW_NAME}")
fi

if [ "${SEL_SIM_ARGS}" != "none" ]; then
    for arg in ${SEL_SIM_ARGS}; do
        run_args+=("${arg}")
    done
fi

cd "${SIM}/output"

exec "${SIM}/build/simv" "${run_args[@]}" "$@" \
    | tee "${SIM}/output/run.log"
