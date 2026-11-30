#!/usr/bin/env python3

# -----------------------------------------------------------------------------
# Author: Simone Machetti
# SPDX-License-Identifier: Apache-2.0
# -----------------------------------------------------------------------------

import os
import re
import sys

def literal(match):
    base = {"h": 16, "d": 10, "b": 2, "o": 8}[match.group(1).lower()]
    return str(int(match.group(2).replace("_", ""), base))

def main():
    source, header = sys.argv[1], sys.argv[2]
    text = re.sub(r"//.*", "", open(source).read())
    guard = os.path.basename(header).upper().replace(".", "_")
    values = {}
    defines = []

    for kind, name, expr in re.findall(r"localparam\s+([^=;]*?)\s*(\w+)\s*=\s*([^;]+);", text):
        expr = re.sub(r"\d*'s?([hHdDbBoO])([0-9a-fA-F_]+)", literal, expr)
        try:
            values[name] = int(eval(expr, {"__builtins__": {}}, values))
        except Exception:
            continue
        form = "0x{:08X}" if "logic" in kind else "{}"
        defines.append((name, form.format(values[name])))

    width = max(len(name) for name, _ in defines)
    lines = [f"#ifndef {guard}", f"#define {guard}", ""]
    lines += [f"#define {name:<{width}} {value}" for name, value in defines]
    open(header, "w").write("\n".join(lines + ["", "#endif", ""]))

if __name__ == "__main__":
    main()
