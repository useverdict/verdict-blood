#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
LIB_PATH=${LIB_PATH:-"$PWD/bin/libverdict.$( [ "$(uname -s)" = Darwin ] && printf dylib || printf so )"}
HEADER_DIR=${HEADER_DIR:-"$PWD/bin"}
smoke_dir=$(mktemp -d)
trap 'rm -rf "$smoke_dir"' EXIT HUP INT TERM
clang -std=c11 -Wall -Wextra -Werror -pthread -I"$HEADER_DIR" harness/ffi_smoke.c \
    "$LIB_PATH" -lsqlite3 -lm -Wl,-rpath,"$(dirname "$LIB_PATH")" -o "$smoke_dir/ffi_smoke"
"$smoke_dir/ffi_smoke"

LIB_PATH="$LIB_PATH" python3 harness/ffi_smoke.py
python3 - <<'PY'
from pathlib import Path

guide = Path("BINDING_GUIDE.md").read_text().split("## 5.", 1)[1]
example = guide.split("```python\n", 1)[1].split("\n```", 1)[0]
if example.strip() != Path("harness/ffi_smoke.py").read_text().strip():
    raise SystemExit("Python binding guide example differs from the smoke test")
PY
