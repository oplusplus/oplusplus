#!/bin/bash
# open.sh ARCHIVE: unpacks a release's archive on the system that it is for, as a user would, and tries what is in it. Needs clang, except on Windows.
set -e; cd "$(dirname "$0")/.."; root=$PWD; a=$(cd "$(dirname "$1")" && pwd)/$(basename "$1"); W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; bad=0
v=$(sed -n 's/^priv const VERSION: str = .*O++ \([^,]*\),.*/\1/p' cli/main.blood); fail() { echo "FAIL $*"; bad=1; }
sum=$(cut -d' ' -f1 "$a.sha256"); got=$( (sha256sum "$a" 2>/dev/null || shasum -a 256 "$a") | cut -d' ' -f1); [ "$sum" = "$got" ] || fail checksum
cd "$W"; case $a in *.zip) powershell -NoProfile -Command "Expand-Archive -Path '$(cygpath -w "$a")' -DestinationPath '$(cygpath -w "$W")'" ;; *) tar xf "$a" ;; esac
d=$W/$(basename "$a" | sed -E 's/\.(zip|tar\.xz)$//'); o=$d/opp; [ -f "$o" ] || o=$d/opp.exe; find "$d" -type f | sed "s#$W/##"; cd "$root"
"$o" -v | grep -F "O++ $v," || fail version
[ "$(uname -sm)" = "Linux aarch64" ] && arm=.arm64 || arm=
for t in luajit bit buffer syntax callbacks loops51 nans; do w=tests/$t.txt; [ -n "$arm" ] && [ -f tests/$t$arm.txt ] && w=tests/$t$arm.txt
  "$o" --luajit tests/$t.lua 2>&1 | tr -d '\r' | cmp - $w && echo "$t ok" || fail $t; done
"$o" tests/bytecode.lua || fail bytecode; "$o" -m 64 tests/limit.lua || fail limit
"$o" --luajit -e 'assert(jit.status()) local t, s = os.clock(), 0 for i = 1, 1e8 do s = s + i % 7 end t = os.clock() - t print(("%s %s, a loop: %.0f ms"):format(jit.os, jit.arch, t * 1000)) assert(t < 1)' || fail "machine code"
if [ -d "$d/include" ]; then
  [ "$(uname)" = Darwin ] && so="-bundle -undefined dynamic_lookup" || so="-shared -fPIC"
  clang -O1 $so -I"$d/include" tests/cmod.c -o "$W/cmod.so" || fail "cmod.c"; export LUA_CPATH="$W/?.so"
  "$o" tests/cmod.lua > "$W/1" 2>&1 && "$o" -joff tests/cmod.lua > "$W/2" 2>&1 && cmp "$W/1" "$W/2" && echo "C module ok" || fail "C module"
fi
if [ -f "$d/libopp.so" ]; then mkdir "$W/tests" "$W/out"; cp tests/cabi.c "$W/tests/"; cp "$d/opp.h" "$W/out/"; clang "$W/tests/cabi.c" -o "$W/cabi" -L"$d" -lopp -Wl,-rpath,"$d" && "$W/cabi" && echo "C library ok" || fail "C library"; fi
[ $bad = 0 ] && echo "all passed"; exit $bad
