#!/bin/bash
# Luau's benchmarks: bench/luau.sh LUA LUAJIT [OPP], absolute paths. Wall time in ms, best of 3; the output has to match.
# These 32 are all that run in Lua 5.5 and LuaJIT as they are, and always do the same work. The others need Luau's own syntax or library.
# compat/luau.lua has what is left. The number is how often each runs. Downloads them to out/ the first time. Needs git.
[ $# -ge 2 ] || { echo "usage: bench/luau.sh LUA LUAJIT [OPP]"; exit 2; }
root=$(cd "$(dirname "$0")/.."; pwd); L=$1 J=$2 B=${3:-$root/out/opp}; d=$root/out/luau-bench; h=658989e5a686c2983fc47bbf28c20a4733aef232
[ "$(git -C "$d" rev-parse HEAD 2>/dev/null)" = $h ] || { git init -q "$d" && git -C "$d" fetch -q --depth 1 https://github.com/luau-lang/luau $h && git -C "$d" checkout -q FETCH_HEAD || exit 1; }
cd "$d/bench/tests" || exit; w=$(mktemp -d); trap 'rm -rf "$w"' EXIT; export LUA_INIT=@$root/bench/compat/luau.lua
time_it() { local m=999999 s e out=$1; shift; for _ in 1 2 3; do s=$(date +%s%N); "$@" > "$out" 2>&1 < /dev/null || echo "FAILED: $*" >\&2; e=$((($(date +%s%N) - s) / 1000000)); [ $e -lt $m ] && m=$e; done; echo $m; }
while read -r f n; do
  b=${f##*/}; [ -z "$ONLY" ] || [[ " $ONLY " = *" $b "* ]] || continue
  l=$(time_it "$w/1" "$L" $f.lua $n); o=$(time_it "$w/2" "$B" $f.lua $n); j=$(time_it "$w/3" "$J" $f.lua $n); m=$(time_it "$w/4" "$B" --luajit $f.lua $n)
  cmp -s "$w/1" "$w/2" && cmp -s "$w/3" "$w/4" || echo "OUTPUT DIFFERS: $b"
  printf "%-22s lua %6d   opp %6d   luajit %6d   opp --luajit %6d\n" $b $l $o $j $m
done <<'P'
sunspider/3d-cube 59
sunspider/3d-morph 65
sunspider/3d-raytrace 53
shootout/ack 11
zefbench/air 1
shootout/binary-trees 20
zefbench/basic 1
zefbench/cdx 1
vibemark67/compiler-physics 3
sunspider/controlflow-recursive 132
sunspider/fannkuch 18
shootout/fannkuch-redux 38
shootout/fixpoint-fact 8
shootout/heapsort 23
life 6
vibemark67/http 1
vibemark67/luau_interp 6
shootout/mandel 7
sunspider/math-partial-sums 111
matrixmult 27
shootout/n-body 17
shootout/qt 8
shootout/queen 296
vibemark67/raytrace 1
vibemark67/regex 2
zefbench/richards 1
shootout/scimark 7
sieve 6
shootout/spectral-norm 38
tictactoe 3
trig 18
vibemark67/typeset 3
P
