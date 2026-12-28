#!/bin/bash
# Larger programs, to see whether an optimization helps more than the benchmarks. Some were tuned for since. Do not tune for
# them alone, and keep them out of bench/*.lua, which bench/pgo.sh trains with. Needs out/real, which tests/real.sh makes.
# bench/programs.sh ROUNDS "COMMAND"...: median ms of each, with SPREAD=1 also the middle half of the times as a part of it, e.g. bench/programs.sh 9 "$PWD/out/opp --luajit" "$(which luajit)"
cd "$(dirname "$0")/.." || exit; root=$PWD; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
rounds=$1; shift; [ $# -ge 1 ] || { echo 'usage: bench/programs.sh ROUNDS "COMMAND"...'; exit 2; }
cp -r out/real/fennel "$W/" && mkdir "$W/bin" && ln -s "$root/out/opp" "$W/bin/lua" && PATH=$W/bin:$PATH make -s -C "$W/fennel" fennel.lua LUA=lua || exit
export LUA_INIT="@$root/tests/lfs.lua" LUA_PATH="$W/fennel/?.lua"
for p in luacheck/src serpent/src inspect penlight/lua moses rxlua lustache/src middleclass semver argparse/src; do LUA_PATH="$LUA_PATH;$p/?.lua;$p/?/init.lua"; done
cd out/real || exit; bad=0
for f in "$root"/bench/programs/*.lua; do
  n=$(basename "$f" .lua); rm -f "$W"/t.*
  for ((r = 0; r < rounds; r++)); do for ((k = 0; k < $#; k++)); do
    i=$(((k + r) % $# + 1)); s=$(date +%s%N); ${!i} "$f" >"$W/out" 2>&1 || { echo "FAIL $n: ${!i}"; bad=1; }
    echo $((($(date +%s%N) - s) / 10000)) >>"$W/t.$i"
    # Lua 5.5 writes floats another way.
    sed -i 's/\.0$//' "$W/out"; [ $r$k = 00 ] && cp "$W/out" "$W/want"; cmp -s "$W/out" "$W/want" || { echo "OUTPUT DIFFERS $n: ${!i}"; bad=1; }
  done; done
  printf '%-14s' "$n"; for ((i = 1; i <= $#; i++)); do sort -n "$W/t.$i" | awk -v s="$SPREAD" '{v[NR]=$1} END{m=v[int((NR+1)/2)]; printf " %8.1f", m/100; if (s) printf " (%2.0f%%)", (v[int((3*NR+3)/4)]-v[int((NR+3)/4)])/m*100}'; done; echo
done; exit $bad
