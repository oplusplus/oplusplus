#!/bin/bash
# eager.sh DIR: a copy of the source in the new folder DIR that compiles all code to machine code the first time it runs,
# for a processor without FMA and BMI2, and whose small area for that is often full. It collects garbage all the time, in tiny steps, and checks each collection.
cd "$(dirname "$0")/.."; mkdir -p "$1"
cp -r lua native cli cabi web workspace.blood "$1"; mkdir -p "$1/tests"; cp -r tests/encode "$1/tests"
sed -i -E 's/^(p[a-z]+ const JIT_HEAT[A-Z_]*: u32) = [0-9]+$/\1 = 1/' "$1/lua/jit.blood"
sed -i -E 's/^(p[a-z]+ const ((MORE|WEB)_ROUNDS: u64|WEB_FIRST: u64|(HOT|WEB)_EXIT: u32)) = [0-9]+$/\1 = 3/' "$1/lua/loops.blood"
sed -i -E 's/^(pub const WEB_PURSE: i64) = .*/\1 = 1 << 40/' "$1/lua/loops.blood"
sed -i -E 's/^(priv const (WEB|SOME)_CALLS: u32|priv const WEB_WRONG: u32) = [0-9]+$/\1 = 1/' "$1/lua/loops.blood"
sed -i 's/^pub const CALLS: u32 = 63$/pub const CALLS: u32 = 1/' "$1/lua/run.blood"
[ "$(cat "$1/lua/loops.blood" "$1/lua/run.blood" | grep -cE '^(priv const (WEB_CALLS|SOME_CALLS|WEB_WRONG)|pub const CALLS): u32 = 1$')" = 4 ] || { echo "FAIL: a constant for functions has changed its form"; exit 1; }
[ "$(grep -cE '^p[a-z]+ const ((MORE|WEB)_ROUNDS: u64|WEB_FIRST: u64|(HOT|WEB)_EXIT: u32) = 3$|^pub const WEB_PURSE: i64 = 1 << 40$' "$1/lua/loops.blood")" = 6 ] || { echo "FAIL: a constant for loops has changed its form"; exit 1; }
sed -i 's/^pub const JIT_AREA: u64 = 1 << 25$/pub const JIT_AREA: u64 = 1 << 18/' "$1/lua/jit.blood"
[ "$(grep -cE '^p[a-z]+ const (JIT_HEAT(_LATER)?: u32 = 1|JIT_AREA: u64 = 1 << 18)$' "$1/lua/jit.blood")" = 3 ] || { echo "FAIL: no JIT_HEAT or JIT_AREA to change"; exit 1; }
sed -i -E 's/^(priv const GC_SMALL: u64) = .*/\1 = 0/; s/^(priv const GC_MIN: u64) = .*/\1 = 1 << 14/; s/^(priv const GC_STEP: u64) = .*/\1 = 1 << 9/; s/^(pub const GC_PIECE: u64) = .*/\1 = 8/; s/^(priv const GC_CHECK: bool) = .*/\1 = true/' "$1/lua/gc.blood"
[ "$(grep -cE '^p[a-z]+ const GC_(SMALL: u64 = 0|MIN: u64 = 1 << 14|STEP: u64 = 1 << 9|PIECE: u64 = 8|CHECK: bool = true)$' "$1/lua/gc.blood")" = 5 ] || { echo "FAIL: a GC constant has changed its form"; exit 1; }
sed -i 's/^priv const OLD_CPU: bool = false$/priv const OLD_CPU: bool = true/' "$1/lua/jit.blood"
grep -q '^priv const OLD_CPU: bool = true$' "$1/lua/jit.blood" || { echo "FAIL: no OLD_CPU to change"; exit 1; }
# Code that lua/arm.blood gives up is a mistake in it.
sed -i 's/^priv const LOUD: bool = false$/priv const LOUD: bool = true/' "$1/lua/arm.blood"
grep -q '^priv const LOUD: bool = true$' "$1/lua/arm.blood" || { echo "FAIL: no LOUD to change"; exit 1; }
