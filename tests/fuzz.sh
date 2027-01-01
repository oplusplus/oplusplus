#!/bin/bash
# Random programs: tests/fuzz.sh LUA OPP..., with a reference lua and one or more builds of O++ (absolute paths).
# Those in LuaJIT mode are compared with the LUAJIT in the environment, or else with the first build.
# Those in O++ are also written in Lua 5.5, which the reference runs.
# Those in Luau are compared with the LUAU in the environment, version 0.751, or else with the first build.
# COUNT programs of each kind, from number SEED on, JOBS at once; what differs stays in out/fuzz. Needs python3.
[ $# -ge 2 ] || { echo "usage: [SEED=n] [COUNT=n] tests/fuzz.sh LUA OPP..."; exit 2; }
root=$(cd "$(dirname "$0")/.."; pwd); export root; mkdir -p "$root/out/fuzz"
seed=${SEED:-$RANDOM$RANDOM}; count=${COUNT:-300}
one() { # kind, number, interpreters
  kind=$1 n=$2 ref=$3 mode=; shift 3; case $kind in ffi|carray|big|mixed|made|sums) mode=--luajit; ref=${LUAJIT:-$1};; luau*) mode=--luau; ref=${LUAU:-$1};; joins|keys|patterns|clears|objects|constructors|closures|copies|descend|stacks|nested|order|ccalls) if [ $((n % 2)) = 1 ]; then mode=--luajit ref=${LUAJIT:-$1}; fi;; moves) case $((n % 3)) in 1) mode=--luajit ref=${LUAJIT:-$1};; 2) mode=--luau ref=${LUAU:-$1};; esac;; esac; w=$(mktemp -d); cd "$w" || exit; f=$kind-$n.lua
  python3 "$root/tests/fuzz/$kind.py" "$n" >"$f" || { echo "$kind broken"; exit; }
  # A traceback ends at C code whose name depends on how the interpreter itself was written.
  # How deep a stack overflow is differs a little.
  # One that never ends may take all memory: it gets 2 GB, and is then as one that takes too long.
  run() { (ulimit -v 2097152; exec -a lua timeout "$1" "$2" $([ "$2" = "${LUAJIT:-}" ] || [ "$2" = "${LUAU:-}" ] && echo $4 || echo $mode) "$f") >"$3" 2>&1; echo "exit $?" >>"$3"; sed -i -E "s|^\S*/?$(basename "$2"): |lua: |; s/\[C\]: in (\?|function 'xpcall')$/[C]/; s/skipping [0-9]{6,} levels/skipping levels/" "$3"; }
  if [ $kind = opp ]; then cp "$f" opp; python3 "$root/tests/fuzz/opp.py" "$n" plain >"$f"; fi
  run 5 "$ref" want
  if [ $kind = opp ]; then mv opp "$f"; mode=--opp; fi
  if [ "$(tail -1 want)" = "exit 124" ] || grep -aqE 'arena_out_of_memory|not enough memory' want; then echo "$kind slow"; else
    result=same
    # LuaJIT's compiler has mistakes of its own (notes/upstream.md): its interpreter decides.
    for b; do run 25 "$b" got; cmp -s want got || { [ "$ref" = "${LUAJIT:-}" ] && run 5 "$ref" want -joff && cmp -s want got; } || { result="DIFFERENT out/fuzz/$f with $b"; cp "$f" "$root/out/fuzz/"; }; done
    echo "$kind $result"
  fi
  rm -rf "$w"
}
export -f one
echo "random programs from seed $seed"
export ref=$1; shift; export builds="$*"
kinds=(general coroutines numbers inline methods format changes loops walks ffi carray big mixed made sums recurse varargs classes joins keys patterns clears objects constructors closures copies descend stacks nested order ccalls moves opp luausyntax luau luaunest luaubits luaumath luauvec)
results=$(for kind in "${kinds[@]}"; do for ((i = 0; i < count; i++)); do echo $kind $((seed + i)); done; done |
  xargs -P ${JOBS:-6} -L 1 bash -c 'one "$0" "$1" "$ref" $builds' | sort | uniq -c)
echo "$results"
[ "$(grep -oE '[0-9]+ [a-z]+ (same|slow)$' <<<"$results" | awk '{n += $1} END {print n + 0}')" = $((count * ${#kinds[@]})) ]
