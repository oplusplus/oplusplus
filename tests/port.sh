#!/bin/bash
# port.sh LUA_SOURCE_DIR: the checks for Windows and Macs, run there with what cross.sh made. Needs clang, git and bash.
# What only depends on Lua itself is left to run.sh; these are about calls, files, memory and signals.
cd "$(dirname "$0")/.."; root=$PWD; src=$(cd "${1:?usage: tests/port.sh LUA_SOURCE_DIR}" && pwd); bad=0; W=$(mktemp -d); skip=
c="native/sys.c native/capi.c native/lua/lauxlib.c"; exe=; os=macos; null='"/dev/null"'
case $(uname) in
  Darwin) libs="-lm"; lua="-DLUA_USE_POSIX -DLUA_USE_DLOPEN" ;;
  *) os=windows; exe=.exe; skip='/closing a file while using it/,/^end/{/^end/!d}'; lua=; null='"NUL"'
     # Microsoft's part of the C library goes into the program, as not every PC has it; the rest is in Windows itself.
     libs="-fms-runtime-lib=static -fuse-ld=lld -Wl,/STACK:8388608,/NODEFAULTLIB:msvcrt.lib,/NODEFAULTLIB:libucrt.lib,/DEFAULTLIB:ucrt.lib -lkernel32 -lsynchronization -lbcrypt -lws2_32 -llegacy_stdio_definitions" ;;
esac
arch=$(cat out/cross/$os.flags); flags="-O2 $arch -std=gnu11 -Wall"
for b in opp opp-eager; do clang $flags out/cross/$os-$b.o $c -o out/$b$exe $libs || exit 1; done
# The names of our own functions, 2 MB. Those that C modules look for stay.
[ $os != macos ] || strip -x out/opp out/opp-eager || exit 1
cp -r "$src" "$W/lua"; (cd "$W/lua" && clang -O2 $arch -std=gnu99 $lua $(ls ./*.c | grep -vE '/(onelua|ltests)\.c$') -o "$root/out/lua$exe" $([ $os = macos ] && echo -lm)) || exit 1
fail() { echo "FAIL $*"; bad=1; }
[ $os = macos ] || ! grep -aqi 'vcruntime140' out/opp.exe || fail "opp.exe needs vcruntime140.dll"

(cd "$src/testes" && cp -r . "$W/src"); (cd "$W/src" && for f in *.lua; do
  # Not all of them are UTF-8, neither system has /dev/full, and Windows no /dev/zero.
  LC_ALL=C sed -f "$root/tests/deviations.sed" -e "s#\"/dev/null\"#$null#" -e '/io.output("\/dev\/full")/,/f:close/d' -e "$skip" "$f" > x && mv x "$f" || exit 1; done) || exit 1
for b in opp opp-eager; do n=0; for t in "$W"/src/*.lua; do
  t=$(basename "$t" .lua); case $t in heavy|all|main) continue ;; esac
  rm -rf "${W:?}/run"; cp -r "$W/src" "$W/run"
  (cd "$W/run" && "$root/out/$b$exe" -e "_port=true _soft=true _nomsg=true" $t.lua </dev/null >log 2>&1) && n=$((n + 1)) || { fail "$t with $b"; tail -5 "$W/run/log"; }
done; echo "$b: $n of Lua's own tests pass"; done
for f in tests/text.lua tests/jit.lua tests/calls.lua bench/*.lua; do
  "out/lua$exe" $f > "$W/want" 2>&1
  for b in opp opp-eager; do "out/$b$exe" $f > "$W/got" 2>&1; cmp -s "$W/want" "$W/got" || { fail "$f with $b"; diff "$W/want" "$W/got" | head -5; }; done
done
# These print what the C library's `sin` and `%a` make of numbers, so only the two builds have to agree.
for f in tests/numbers.lua tests/loops.lua tests/far.lua; do "out/opp$exe" $f > "$W/want" 2>&1 || fail $f; "out/opp-eager$exe" $f 2>&1 | cmp - "$W/want" || fail "$f with opp-eager"; done
for t in luajit bit buffer syntax callbacks loops51 nans; do for b in opp opp-eager; do
  "out/$b$exe" --luajit tests/$t.lua 2>&1 | tr -d '\r' > "$W/got"; w=tests/$t.txt; cmp -s $w "$W/got" || { fail "$t.lua in LuaJIT mode with $b"; diff $w "$W/got" | head -20; }; done; done
tests/tools.sh out/opp$exe out/opp-eager$exe || bad=1
JOBS=3 tests/sandbox.sh out/opp$exe out/opp-eager$exe || bad=1
python=$(command -v python || command -v python3)
# Without room for machine code O++ only interprets, and nothing above would show it.
cat > "$W/on.lua" <<'L'
local function f(n) if n < 2 then return n end return f(n - 1) + f(n - 2) end
local function go() local t, s = os.clock(), 0 for i = 1, 2e7 do s = s + i % 7 end f(30) return os.clock() - t end
local on = go() assert(jit.status(), "no machine code") jit.off() jit.off(go) jit.off(f)
print(("a loop and calls: %.0f ms, interpreted %.0f"):format(on * 1000, go() * 1000))
L
"out/opp$exe" --luajit "$W/on.lua" || fail "machine code"
for b in opp opp-eager; do "$python" tests/alone.py "out/$b$exe" 10 || fail "random programs with $b"; done
# Random C functions, called through the FFI.
for s in 1 2 3 4 $RANDOM $RANDOM; do
  mkdir "$W/abi$s"; "$python" tests/abi.py $s "$W/abi$s" && clang -O1 -w $arch -shared $([ $os = macos ] || echo -fuse-ld=lld) "$W/abi$s/abi.c" -o "$W/abi$s/abi.dll" || bad=1
  for b in opp opp-eager; do "out/$b$exe" --luajit "$W/abi$s/abi.lua" "$W/abi$s/abi.dll" > "$W/got" 2>&1 || { fail "abi.py $s with $b"; head -5 "$W/got"; }; done
done
for b in opp opp-eager; do "out/$b$exe" -m 64 tests/limit.lua || fail "limit.lua with $b"; done

loops=("while true do end" "local s = 0.5 while true do s = s + math.sin(s) end" "local function f(n) if n > 0 then return f(n - 1) + 1 end return 0 end while true do f(50) end")
[ $os = macos ] || clang $arch -D_CRT_SECURE_NO_WARNINGS tests/ctrlc.c -o out/ctrlc.exe || exit 1
for b in opp opp-eager; do for l in "${loops[@]}"; do
  echo "print(pcall(function() $l end))" > "$W/loop.lua"
  if [ $os = macos ]; then out/$b "$W/loop.lua" > "$W/got" 2>&1 & sleep 1; kill -INT $!; sleep 1; kill -9 $! 2>/dev/null; wait $! 2>/dev/null
  else out/ctrlc.exe "$(cygpath -w "$root/out/$b.exe")" "$(cygpath -w "$W/loop.lua")" > "$W/got" 2>&1; fi
  grep -q '^false.*interrupted!' "$W/got" || { fail "$b does not stop in: $l"; cat "$W/got"; }
done; done
if [ $os = macos ]; then
  clang -O1 -Wall -bundle -undefined dynamic_lookup -Inative/lua tests/cmod.c -o "$W/cmod.so" || bad=1
  export LUA_CPATH="$W/?.so"; out/lua tests/cmod.lua > "$W/want" 2>&1
  for b in opp opp-eager; do out/$b tests/cmod.lua 2>&1 | cmp - "$W/want" && echo "C modules are as in C Lua" || fail "cmod.lua with $b"; done
fi
[ $bad = 0 ] && echo "all passed"; exit $bad
