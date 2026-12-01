#!/usr/bin/env bash
# Host test: Zygote JNI table vs platform declarations (see test_main.cpp).
#   run.sh            current selection        run.sh old    previous behaviour (all enabled)
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"; INJ="$(cd "$HERE/../../src/injector" && pwd)"
OUT="${OUT:-$(mktemp -d "${TMPDIR:-/tmp}/jni_sigs_host.XXXXXX")}"; CXX="${CXX:-clang++}"
# The committed tables must be what the generator writes.
mkdir -p "$OUT/gen" && cp "$INJ/gen_jni_hooks.py" "$OUT/gen/" && (cd "$OUT/gen" && python3 -I gen_jni_hooks.py)
for f in jni_hooks.hpp jni_sigs.hpp; do cmp -s "$OUT/gen/$f" "$INJ/$f" || { echo "FAIL $f differs from gen_jni_hooks.py output"; exit 1; }; done
extra=(); [ "${1:-}" = old ] && extra=(-DJNI_VARIANTS_ALL_ENABLED)
"$CXX" -std=c++20 -O1 -Wall -fsanitize=address,undefined -I"$INJ" "${extra[@]}" "$HERE/test_main.cpp" -o "$OUT/t"
ASAN_OPTIONS=detect_leaks=0 "$OUT/t" "$HERE/platforms.txt"
