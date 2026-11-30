#!/usr/bin/env bash

# -----------------------------------------------------------------------------
# Author: Simone Machetti
# SPDX-License-Identifier: Apache-2.0
# -----------------------------------------------------------------------------

set -euo pipefail

PROJ="${REPO_HOME}/projects/${SEL_PROJECT}"
OUT="${PROJ}/sim/${SEL_OUT_DIR}/sw"

mkdir -p "${OUT}"

if [ "${SEL_SW_PKG}" != "none" ]; then
    for pkg in ${SEL_SW_PKG}; do
        python3 "${REPO_HOME}/scripts/sw/pkg2h.py" "${PROJ}/rtl/${pkg}.sv" "${OUT}/${pkg}.h"
    done
fi

build() {
    local name="$1" lib_flags="$2"
    shift 2

    local src_files=() inc_flags=(-I"${OUT}")
    for d in "$@"; do
        inc_flags+=(-I"$d")
        while IFS= read -r f; do
            src_files+=("$f")
        done < <(find "$d" -maxdepth 1 \( -name "*.c" -o -name "*.S" \) | sort)
    done

    "${SEL_SW_PREFIX}gcc" -E -P -x c "${inc_flags[@]}" "$1/link.ld" -o "${OUT}/${name}.ld"

    "${SEL_SW_PREFIX}gcc" \
        -march="${SEL_MARCH}" \
        -mabi="${SEL_MABI}" \
        ${SEL_SW_CFLAGS} \
        ${lib_flags} \
        -static \
        -ffunction-sections \
        -fdata-sections \
        -Wl,--gc-sections \
        -Wl,--no-warn-rwx-segments \
        "${inc_flags[@]}" \
        -T "${OUT}/${name}.ld" \
        "${src_files[@]}" \
        -o "${OUT}/${name}.elf"

    "${SEL_SW_PREFIX}objdump" -d "${OUT}/${name}.elf" > "${OUT}/${name}.dump"
    "${SEL_SW_PREFIX}objcopy" -O binary "${OUT}/${name}.elf" "${OUT}/${name}.bin"
}

if [ ! -d "${PROJ}/sw/tests/${SEL_SW}" ]; then
    echo "Error: no program ${PROJ}/sw/tests/${SEL_SW} (set SW)." >&2
    exit 1
fi

build "${SEL_SW}" "-nostartfiles --specs=nano.specs" "${PROJ}/sw/common" "${PROJ}/sw/tests/${SEL_SW}"

if [ -d "${PROJ}/sw/boot_rom" ]; then
    build boot_rom "-nostdlib" "${PROJ}/sw/boot_rom"
fi
