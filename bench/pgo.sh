#!/bin/bash
# Profile-guided build of the command-line tool: writes out/opp. `--lto full` makes it 15% smaller and also faster. Needs clang with compiler-rt, llvm-profdata and blood.
set -e
cd "$(dirname "$0")/.."; P=$PWD/out/prof; export BLOOD_CPU=$([ "$(uname -m)" = x86_64 ] && echo x86-64-v2 || echo generic); rm -rf "$P"; mkdir -p "$P"
blood build cli --export-rt --opt 3 --lto full --pgo generate="$P" -o out/opp-gen
ls bench/*.lua | LLVM_PROFILE_FILE="$P/%p.profraw" xargs -P 4 -n 1 out/opp-gen >/dev/null
# And only interpreted, as on other processors and where machine code is turned off.
mkdir "$P/int"; ls bench/*.lua | LLVM_PROFILE_FILE="$P/int/%p.profraw" xargs -P 4 -n 1 out/opp-gen -joff >/dev/null
# Starting in the other modes, often enough to count as code that matters.
for _ in $(seq 1 50); do for m in --lua51 --luajit; do LLVM_PROFILE_FILE="$P/%m.profraw" out/opp-gen $m -e ""; done; done
# With the same weight, the interpreter alone would make the usual case, with machine code, 2% slower.
profdata=$(clang -print-prog-name=llvm-profdata)
"$profdata" merge -o "$P/jit.profdata" "$P"/*.profraw; "$profdata" merge -o "$P/int.profdata" "$P"/int/*.profraw
"$profdata" merge -o out/opp.profdata -weighted-input=20,"$P/jit.profdata" "$P/int.profdata"
blood build cli --export-rt --opt 3 --lto full --pgo use=out/opp.profdata -o out/opp
rm -rf "$P" out/opp-gen
