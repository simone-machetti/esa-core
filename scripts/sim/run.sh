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

cd "${SIM}/output"

exec "${SIM}/build/simv" "${run_args[@]}" "$@" \
    | tee "${SIM}/output/run.log"
