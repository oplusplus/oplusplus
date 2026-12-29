#!/bin/bash
# LuaJIT's own benchmarks: bench/luajit.sh LUA LUAJIT [OPP], absolute paths. Wall time in ms, best of 3; the output has to match.
# Lua 5.5 and O++ get what 5.5 lacks from compat/lua55.lua; O++ runs in LuaJIT mode for the last two columns.
# Downloads them to out/ the first time (some have no clear licence, so they are not in this repository). Needs git.
[ $# -ge 2 ] || { echo "usage: bench/luajit.sh LUA LUAJIT [OPP]"; exit 2; }
root=$(cd "$(dirname "$0")/.."; pwd); L=$1 J=$2 B=${3:-$root/out/opp}; d=$root/out/luajit-bench; h=014708bceb70550a3ab8d539cff14d9085ca9cb8
[ "$(git -C "$d" rev-parse HEAD 2>/dev/null)" = $h ] || { git init -q "$d" && git -C "$d" fetch -q --depth 1 https://github.com/LuaJIT/LuaJIT-test-cleanup $h && git -C "$d" checkout -q FETCH_HEAD || exit 1; }
w=$d/results; mkdir -p "$w" && cd "$d/bench" || exit; I=@$root/bench/compat/lua55.lua
[ -s "$w/sums" ] || { "$J" fasta.lua 200000 > "$w/fasta"; for _ in $(seq 1000); do cat SUMCOL_1.txt; done > "$w/sums"; }
time_it() { local m=999999 s e out=$1; shift; for _ in 1 2 3; do s=$(date +%s%N); "$@" < "$in" > "$out" 2>&1 || echo "FAILED: $*" >\&2; e=$((($(date +%s%N) - s) / 1000000)); [ $e -lt $m ] && m=$e; done; echo $m; }
while read -r b a i; do
  [ -z "$ONLY" ] || [[ " $ONLY " = *" $b "* ]] || continue
  in=/dev/null; [ -z "$i" ] || in=$w/$i
  l=$(time_it "$w/$b.1" env LUA_INIT="$I" "$L" $b.lua $a); o=$(time_it "$w/$b.2" env LUA_INIT="$I" "$B" $b.lua $a)
  j=$(time_it "$w/$b.3" "$J" $b.lua $a); m=$(time_it "$w/$b.4" "$B" --luajit $b.lua $a)
  # One of them prints its own time.
  [ $b = series ] || { cmp -s "$w/$b.1" "$w/$b.2" && cmp -s "$w/$b.3" "$w/$b.4"; } || echo "OUTPUT DIFFERS: $b"
  printf "%-15s lua %6d   opp %6d   luajit %6d   opp --luajit %6d\n" $b $l $o $j $m
done <<'P'
array3d 200
binary-trees 14
chameneos 1e6
coroutine-ring 3e6
euler14-bit 3e6
fannkuch 10
fasta 1e6
k-nucleotide 200000 fasta
mandelbrot 1200
mandelbrot-bit 1200
md5 1000
meteor 2098
nbody 1e6
nsieve 8
nsieve-bit 8
nsieve-bit-fp 8
partialsums 3e6
pidigits-nogmp 1000
ray 4
recursive-ack 9
recursive-fib 36
revcomp 200000 fasta
scimark-fft 1000
scimark-lu 100
scimark-sor 1000
scimark-sparse 2000
series 2000
spectral-norm 700
sum-file 0 sums
P
