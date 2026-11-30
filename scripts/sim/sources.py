#!/usr/bin/env python3

# -----------------------------------------------------------------------------
# Author: Simone Machetti
# SPDX-License-Identifier: Apache-2.0
# -----------------------------------------------------------------------------

import os
import re
import sys

def strip_comments(text):
    return re.sub(r"//.*", "", re.sub(r"/\*.*?\*/", "", text, flags=re.S))

def main():
    root = sys.argv[1]
    files = sorted(os.path.join(d, f) for d, _, names in os.walk(root)
                   for f in names if f.endswith((".sv", ".v")))
    text = {f: strip_comments(open(f, errors="replace").read()) for f in files}

    package = {}
    for f in files:
        for name in re.findall(r"^\s*package\s+(\w+)", text[f], re.M):
            package[name] = f

    deps = {}
    for f in set(package.values()):
        used = set(re.findall(r"\b(\w+)::", text[f])) | set(re.findall(r"\bimport\s+(\w+)", text[f]))
        deps[f] = sorted(package[n] for n in used if n in package and package[n] != f)

    ordered = []

    def visit(f):
        if f not in ordered:
            for d in deps[f]:
                visit(d)
            ordered.append(f)

    for f in sorted(deps):
        visit(f)

    print("\n".join(ordered + [f for f in files if f not in deps]))

if __name__ == "__main__":
    main()
