#!/bin/bash
# Every check: tests/run.sh LUA_SOURCE_DIR (a clone of https://github.com/lua/lua at febad3d2).
# Needs blood, clang, make, git and python3. Uses out/opp if it is there, so a PGO build gets tested too.
# Everything also runs on out/opp-eager, a build that compiles all code to machine code the first time it runs, and
# whose small area for that is often full. It collects garbage all the time, in tiny steps, and checks each collection.
# PARTS are the only ones to run, for several machines side by side: fixed (tests that are always the same), random (programs), and real (projects, and the interfaces for Blood and C).
set -o pipefail # a program that crashes after its last output has failed
cd "$(dirname "$0")/.."; root=$PWD; src=$(realpath "${1:?usage: tests/run.sh LUA_SOURCE_DIR}"); bad=0
export root W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
PARTS=${PARTS:-fixed random real}; for p in $PARTS; do case $p in fixed | random | real) ;; *) echo "no part $p"; exit 2 ;; esac; done
has() { [[ " $PARTS " = *" $1 "* ]]; }
mkdir -p out; export BLOOD_CPU=$([ "$(uname -m)" = x86_64 ] && echo x86-64-v2 || echo generic)
[ -x out/opp ] || blood build cli --export-rt -o out/opp || exit 1
tests/eager.sh "$W/eager" || exit 1
(cd "$W/eager" && blood build cli --export-rt -o "$root/out/opp-eager") || exit 1
if has real; then blood build cabi --emit cdylib --emit-header out/opp.h -o out/libopp.so || exit 1; fi
git -C "$src" archive HEAD | (mkdir "$W/ref" && tar x -C "$W/ref") && make -s -C "$W/ref" CC=clang CWARNS= MYCFLAGS='-std=c99 -DLUA_USE_LINUX' MYLIBS=-ldl MYLDFLAGS=-Wl,-E lua >/dev/null || exit 1

if has fixed; then
cp -r "$src/testes" "$W/src"; (cd "$W/src" && sed -i -f "$root/tests/deviations.sed" *.lua)
one() { # each test gets its own copy, as they write files. The build may have an option: opp:--opp
  b=$root/out/${1%%:*}; o=${1#${1%%:*}}; name=$2; log=$W/$1.$2; cp -r "$W/src" "$log"; cd "$log"
  # O++ also says which files in the program's folder it looked for.
  [ "$o" != :--opp ] || sed -i 's/^  assert(msg == expected)$/  assert(msg:sub(1, #expected) == expected)/' attrib.lua
  case $name in main) set -- main.lua;; all) set -- -e _U=true all.lua;; *) set -- -e "_port=true _soft=true _nomsg=true" "$name.lua";; esac
  timeout 120 "$b" ${o#:} "$@" </dev/null >"$log.log" 2>&1 && echo "pass $name" || { echo "FAIL $name with $b ${o#:}"; tail -5 "$log.log"; }
}
export -f one
for b in opp opp-eager opp:--opp; do for t in "$W"/src/*.lua; do t=$(basename "$t" .lua); [ $t = heavy ] || echo $b $t; done; done |
  xargs -P 6 -L 1 bash -c 'one "$@"' _ | sort > "$W/results"
n=$(grep -c ^pass "$W/results"); echo "Lua's own tests, twice and as O++: $n pass"; grep -v ^pass "$W/results" && bad=1
[ $n = $(($(ls "$W"/src/*.lua | grep -vc /heavy.lua) * 3)) ] || { echo "FAIL: not all of them ran"; bad=1; }
# What Lua 5.1.5 prints for lua51.lua is in lua51.txt, and for the others in .51.txt files.
ln -s "$root/out/opp" "$W/lua5.1"
for b in "out/opp --lua51" "out/opp-eager --lua51" "$W/lua5.1"; do for t in lua51 late late2 old old51; do timeout 60 $b tests/$t.lua 2>&1 | cmp - tests/$t$([ -f tests/$t.51.txt ] && echo .51).txt && echo "Lua 5.1 mode is as Lua 5.1" || { echo "FAIL $t.lua with $b"; bad=1; }; done; done
tests/ready.sh | cmp - lua/ready.blood && echo "the compiled library code is up to date" || { echo "FAIL ready.sh: run tests/ready.sh make"; bad=1; }
# What Luau 0.751 prints for each is in a .txt file. A file that ends in .luau is taken as such.
ln -s "$root/out/opp" "$W/luau"
for b in "../../out/opp" "../../out/opp -joff" "../../out/opp-eager --luau" "$W/luau"; do for t in tests/luau/*.luau; do t=$(basename $t .luau); (cd tests/luau; { timeout 60 $b $t.luau 2>&1 || echo "exit code $?"; } | cmp - $t.txt) && echo "$t is as in Luau" || { echo "FAIL $t.luau with $b"; bad=1; }; done; done
tests/opp.sh out/opp out/opp-eager || bad=1
tests/tools.sh out/opp out/opp-eager || bad=1
# What LuaJIT 2.1 prints for bit.lua is in bit.txt.
for b in out/opp out/opp-eager; do timeout 60 $b --lua51 tests/bit.lua 2>&1 | cmp - tests/bit.txt && echo "bit is as in LuaJIT" || { echo "FAIL bit.lua with $b"; bad=1; }; done
# What LuaJIT 2.1 prints for each is in a .txt file. On ARM64 Linux C's `char` has no sign.
[ "$(uname -sm)" = "Linux aarch64" ] && arm=.arm64 || arm=
ln -s "$root/out/opp" "$W/luajit"
for b in "out/opp --luajit" "out/opp-eager --luajit" "$W/luajit"; do for t in luajit bit ffi ffi2 cdata callbacks buffer syntax rules nans late late2 old old2; do timeout 60 $b tests/$t.lua 2>&1 | cmp - tests/$t$([ -f tests/$t$arm.txt ] && echo $arm).txt && echo "LuaJIT mode is as LuaJIT" || { echo "FAIL $t.lua with $b"; bad=1; }; done; done
for b in out/opp out/opp-eager; do timeout 60 $b --luajit tests/decode.lua || bad=1; done
for b in out/opp out/opp-eager; do timeout 60 $b --luajit tests/carray.lua || { echo "FAIL carray.lua with $b"; bad=1; }; done
for b in out/opp out/opp-eager; do timeout 60 $b --lua51 tests/lists51.lua || { echo "FAIL lists51.lua with $b"; bad=1; }; done
"$W/ref/lua" tests/loops.lua > "$W/want" 2>&1 || bad=1
for b in out/opp out/opp-eager; do timeout 60 $b tests/loops.lua 2>&1 | cmp - "$W/want" && echo "hot loops are as in C Lua" || { echo "FAIL loops.lua with $b"; bad=1; }; done
# What LuaJIT 2.1 prints for it is in loops51.txt.
for b in out/opp out/opp-eager; do for o in --luajit --lua51; do timeout 60 $b $o tests/loops51.lua 2>&1 | cmp - tests/loops51.txt && echo "hot loops are as in LuaJIT" || { echo "FAIL loops51.lua with $b $o"; bad=1; }; done; done
for t in ipairs builtins counts types hold swapped; do "$W/ref/lua" tests/$t.lua > "$W/want" 2>&1 || bad=1
for b in "out/opp" "out/opp -joff" "out/opp-eager"; do timeout 60 $b tests/$t.lua 2>&1 | cmp - "$W/want" && echo "$t is as in C Lua" || { echo "FAIL $t.lua with $b"; bad=1; }; done; done
for z in America/New_York Europe/Dublin Australia/Lord_Howe; do TZ=$z "$W/ref/lua" tests/shown.lua > "$W/want" 2>&1 || bad=1
for b in "out/opp" "out/opp -joff" "out/opp-eager"; do TZ=$z timeout 60 $b tests/shown.lua 2>&1 | cmp - "$W/want" && echo "shown is as in C Lua" || { echo "FAIL shown.lua with $b in $z"; bad=1; }; done; done
# A link's name counts for the options too, and what `require` gives may be nothing.
"$W/luajit" -O3 -jon -e 'assert(jit)' && out/opp -e 'function require() end' -l x -e 'assert(x == nil)' || { echo "FAIL options"; bad=1; }
# The interpreter alone says what is right: lists that end in nil have another length in LuaJIT.
for t in returns objects lookups heads chains bounds idx2 idx3 wrapup appends tighten marks order far layouts edges area funcs newlist crowded counts types swapped; do for m in "" --lua51 --luajit; do out/opp $m -joff tests/$t.lua > "$W/want" 2>&1 || bad=1
for b in out/opp out/opp-eager; do timeout 60 $b $m tests/$t.lua 2>&1 | cmp - "$W/want" && echo "$t are as in the interpreter" || { echo "FAIL $t.lua $m with $b"; bad=1; }; done; done; done
for t in chains bounds idx2 idx3 wrapup appends tighten marks; do out/opp --luau -joff tests/$t.lua > "$W/want" 2>&1 || bad=1
for b in out/opp out/opp-eager; do timeout 60 $b --luau tests/$t.lua 2>&1 | cmp - "$W/want" && echo "$t are as in the interpreter with --luau" || { echo "FAIL $t.lua --luau with $b"; bad=1; }; done; done
"$W/ref/lua" tests/numbers.lua > "$W/want" 2>&1 || bad=1
for b in out/opp out/opp-eager; do timeout 60 $b tests/numbers.lua 2>&1 | cmp - "$W/want" && echo "numbers are as in C Lua" || { echo "FAIL numbers.lua with $b"; bad=1; }; done
"$W/ref/lua" tests/text.lua > "$W/want" 2>&1 || bad=1
for b in out/opp out/opp-eager; do timeout 60 $b tests/text.lua 2>&1 | cmp - "$W/want" && echo "text files are as in C Lua" || { echo "FAIL text.lua with $b"; bad=1; }; done
for t in jit calls rounded; do "$W/ref/lua" tests/$t.lua > "$W/want" 2>&1 || bad=1
for b in out/opp out/opp-eager; do timeout 60 $b tests/$t.lua 2>&1 | cmp - "$W/want" && echo "$t is as in C Lua" || { echo "FAIL $t.lua with $b"; bad=1; }; done; done
# Random C functions, called through the FFI.
for s in 1 2 $RANDOM $RANDOM; do
  mkdir "$W/abi$s"; python3 tests/abi.py $s "$W/abi$s" && clang -O1 -w -shared -fPIC "$W/abi$s/abi.c" -o "$W/abi$s/abi.so" || bad=1
  for b in out/opp out/opp-eager; do timeout 60 $b --luajit "$W/abi$s/abi.lua" "$W/abi$s/abi.so" || { echo "FAIL abi.py $s with $b"; bad=1; }; done
done
# A module written in C, built for standard Lua.
clang -O1 -Wall -shared -fPIC -Inative/lua tests/cmod.c -o "$W/cmod.so" || bad=1
export LUA_CPATH="$W/?.so"
"$W/ref/lua" tests/cmod.lua > "$W/want" 2>&1 || bad=1
for b in "out/opp" "out/opp-eager" "out/opp --lua51" "out/opp-eager --lua51"; do timeout 60 $b tests/pointers.lua || { echo "FAIL pointers.lua with $b"; bad=1; }; done
for b in out/opp out/opp-eager; do timeout 60 $b tests/cmod.lua 2>&1 | cmp - "$W/want" && echo "C modules are as in C Lua" || { echo "FAIL cmod.lua with $b"; bad=1; }; done
unset LUA_CPATH
for b in out/opp out/opp-eager; do for m in "" --lua51 --luajit; do timeout 60 $b $m tests/bytecode.lua || { echo "FAIL bytecode.lua $m with $b"; bad=1; }; done; done
tests/interrupt.sh out/opp out/opp-eager || bad=1
tests/sandbox.sh out/opp out/opp-eager || bad=1
for b in out/opp out/opp-eager; do for t in memory gc peak restock queue; do timeout 60 $b tests/$t.lua || bad=1; done; timeout 60 $b -m 64 tests/limit.lua || bad=1; done
# Compiled loops look strings up with a hash of their own, `loop_text`. If it is not that of `hash_bytes`, all is right but 10 times slower.
cat > "$W/hash.lua" <<'E'
local text, sub = ("ACGTTGCAAC"):rep(3000), string.sub
local function best(k)
  local least = 1 / 0
  for r = 1, 7 do
    local seen, t = {}, os.clock()
    for i = 1, #text - k do local c = sub(text, i, i + k - 1) seen[c] = (seen[c] or 0) + 1 end
    least = math.min(least, os.clock() - t)
  end
  return least
end
best(4) best(6)
local short = best(4)
for _, k in ipairs { 5, 6, 8, 12, 18 } do local t = best(k) assert(t < short * 4, k .. " characters take " .. t / short .. " times as long as 4") end
E
timeout 60 out/opp "$W/hash.lua" && timeout 60 out/opp --luajit "$W/hash.lua" || { echo "FAIL the hash of loop_text"; bad=1; }
# A list that grows to 64 MB moves there: with a copy it is 98 MB at the most. And what the tool sets for that is gone again.
echo 'local l = {} for i = 1, 8e6 do l[i] = i end assert(os.getenv("GLIBC_TUNABLES") == nil)
local f = io.open("/proc/self/status") if f then local kb = tonumber(f:read("*a"):match("VmHWM:%s*(%d+)")) assert(kb < 85000, kb) end' > "$W/big.lua"
for b in out/opp out/opp-eager; do env -u GLIBC_TUNABLES timeout 60 $b --luajit "$W/big.lua" || { echo "FAIL a large list with $b"; bad=1; }; done
# Address space: none reserved, more than usual, and much code where little can be had.
for b in out/opp out/opp-eager; do
  echo 'assert(...) local f = assert(load(("local t = { a = 1, 2.5 } t.a = t.a + 1\n"):rep(150):gsub("^", "return function() ") .. " end")) for i = 1, 400 do f = assert(load(("function f(a) return { a, a + 1.5 } end\n"):rep(400))) end print("ok")' > "$W/res.lua"
  (ulimit -v 150000; timeout 60 $b --no-res "$W/res.lua" 1) && (ulimit -v 400000; timeout 60 $b "$W/res.lua" 1) && timeout 60 $b --res 600 "$W/res.lua" 1 || { echo "FAIL address space with $b"; bad=1; }
done
for f in bench/*.lua; do
  "$W/ref/lua" $f > "$W/want"
  for b in out/opp out/opp-eager; do timeout 60 $b $f 2>&1 | cmp -s - "$W/want" || { echo "FAIL $f with $b"; bad=1; }; done
done
fi
if has random; then
# Without reserved addresses, as on Windows, a store to a wrong place does harm sooner. Of these, 69064709 and others crashed once.
for b in out/opp out/opp-eager; do KINDS="clears keys objects" OPTS=--no-res JOBS=6 python3 tests/alone.py $b 120 69064700 || { echo "FAIL random programs without reserved addresses with $b"; bad=1; }; done
tests/fuzz.sh "$W/ref/lua" "$root/out/opp" "$root/out/opp-eager" || bad=1
fi
if has real; then
tests/real.sh "$W/ref/lua" "$root/out/opp" "$root/out/opp-eager" || bad=1
blood test lua || bad=1
blood test cli || bad=1
tests/encode.sh || bad=1
clang -Wall -Wextra tests/cabi.c -o "$W/cabi" -Lout -lopp -Wl,-rpath,"$root/out" && "$W/cabi" || bad=1
python3 tests/cabi.py || bad=1
fi
[ $bad = 0 ] && echo "all passed"; exit $bad
