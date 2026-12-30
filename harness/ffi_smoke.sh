#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
clang -std=c11 -Wall -Wextra -Werror -pthread -Ibin harness/ffi_smoke.c \
    -Lbin -lverdict -Wl,-rpath,"$PWD/bin" -o bin/ffi_smoke
bin/ffi_smoke
