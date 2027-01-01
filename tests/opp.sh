#!/bin/bash
# opp.sh OPP...: files that end in .opp, and --opp, run Lua 5.5 as it is, whatever else asks for another language. And what only O++ has.
# That they have a mode of their own can't be seen from here: `blood test cli` looks at it.
all=(); for b; do all+=("$(realpath "$b")"); done; cd "$(dirname "$0")/opp"; top=$PWD dir=$(mktemp -d); trap 'rm -rf "$dir"' EXIT; bad=0
unset LUA_INIT LUA_INIT_5_5 LUA_PATH LUA_PATH_5_5 LUA_CPATH LUA_CPATH_5_5
fail() { echo "FAIL $*"; bad=1; }
# is WANT ARGS...: the output and exit code of a command.
is() { local want=$1 got; shift; got=$(timeout 60 "$@" 2>&1 < "${in:-/dev/null}"; echo "= $?"); [ "$got" = "$want" ] || { fail "$*"; diff <(echo "$want") <(echo "$got") | head -5; }; }
for b in "${all[@]}"; do
  w=$(mktemp -d -p "$dir"); cp -r ./* "$w"; cd "$w"
  for n in luajit luau lua5.1; do ln -s "$b" $n; done
  # The same text as .lua, as .opp and with --opp. The script's name is all that may differ.
  cp same.lua same.opp
  printf 'local t = nil\nlocal function f() return t.x end\nf()\n' > error.lua; printf 'local x = 1\nlocal y = x + + 2\n' > syntax.lua; echo 'error({})' > object.lua; echo 'os.exit(7)' > exit.lua
  echo 'goto a local x ::a:: print(x)' > jump.lua; : > empty.lua; printf '#!/usr/bin/env lua\n\nerror("here")' > line.lua
  for t in error syntax object exit jump empty line; do cp $t.lua $t.opp; done
  for t in same error syntax object exit jump empty line; do for o in "" -joff; do
    want=$(timeout 60 "$b" $o $t.lua a b 2>&1; echo "= $?")
    is "${want//$t.lua/$t.opp}" "$b" $o $t.opp a b
    is "$want" "$b" $o --opp $t.lua a b
    other=${want//$t.lua/$t.opp}; is "${other//"$b"/./luajit}" ./luajit $o $t.opp a b
    [ $t$o != same ] || [[ $want = *"to stderr"*"= 0" ]] || fail "same.lua does not get to its end: $want"
    [ $t != line ] || [[ $want = *"line.lua:3: here"* ]] || fail "$want"
    [ $t != syntax ] || [[ $want = *"syntax.lua:2: "*"= 1" ]] || fail "$want"
  done; done
  # A first line that asks for another language, after a byte order mark.
  for n in luajit luau lua5.1; do printf '\xef\xbb\xbf#!/usr/bin/env %s\nprint(_VERSION, debug.getinfo(1, "l").currentline, ...)\n' $n > hint.opp; cp hint.opp hint.lua; cp hint.opp hint.luau
    for c in "$b hint.opp" "./$n hint.opp" "$b -- hint.opp" "$b --opp hint.lua" "$b --opp hint.luau" "./$n --opp hint.lua"; do is $'Lua 5.5\t2\ta.luau\n= 0' $c a.luau; done
    in=hint.lua is $'Lua 5.5\t2\n= 0' "$b" --opp -
  done
  in=hint.lua is $'Lua 5.1\t2\n= 0' "$b" -
  # Other options for a language win over the name, which only counts for the script.
  echo 'print(_VERSION, jit ~= nil)' > v.opp; cp v.opp v.lua; cp v.opp v.luau
  for e in opp lua luau; do is $'Lua 5.1\tfalse\n= 0' "$b" --lua51 v.$e; is $'Lua 5.1\ttrue\n= 0' "$b" --luajit v.$e; is $'Luau\tfalse\n= 0' "$b" --luau v.$e; done
  is $'Lua 5.5\tfalse\n= 0' "$b" v.lua v.opp; is $'Luau\tfalse\n= 0' "$b" v.luau; is $'Lua 5.1\ttrue\n= 0' ./luajit v.lua v.opp; is $'Luau\tfalse\n= 0' "$b" --lua51 --luau v.lua
  # All that runs before the script has its language too.
  echo 'print(_VERSION)' > init.lua
  LUA_INIT=@init.lua is $'Lua 5.5\nLua 5.5\nLua 5.5\nLua 5.5\tfalse\n= 0' ./luajit -l init -e 'print(_VERSION)' v.opp
  LUA_INIT_5_5='print("5.5")' LUA_INIT='print("old")' is $'5.5\nLua 5.5\tfalse\n= 0' ./luau v.opp
  LUA_INIT='print("no")' is $'Lua 5.5\tfalse\n= 0' "$b" -E v.opp
  is $'Hello, O++!\n= 0' "$b" --opp -e 'print("Hello, O++!")'
  is $'-e\tv.opp\tx\n= 0' "$b" -e 'print(arg[-2], arg[0], arg[1]) os.exit()' v.opp x
  is $'3\tnil\n= 0' "$b" --opp -e 'print(7 // 2, jit)'
  # O++'s own syntax, which Lua 5.5 refuses.
  for t in expressions statements library; do for o in "" -joff; do is "$(cat $t.txt; echo '= 0')" "$b" $o $t.opp; done; done
  for t in 'x = nil ?? 1' 'x = y?.z' 'y?.z = 1' 'x = y -> y' 'x = || -> 1' 'x = |y| -> y' 'function f(a = 1) end'; do
    is '= 0' "$b" --opp -e "$t"; for m in "" --lua51 --luau; do "$b" $m -e "$t" 2>/dev/null && fail "$b $m takes $t"; done
  done
  for t in 'x = 1 x += 1' 'for i = 1, 2 do continue end'; do is '= 0' "$b" --opp -e "$t"; for m in "" --lua51; do "$b" $m -e "$t" 2>/dev/null && fail "$b $m takes $t"; done; done
  # Small programs in Lua, and the same in O++.
  for t in examples/*.lua; do for o in "" -joff; do
    diff <("$b" "$t" 2>&1) <("$b" $o "${t%.lua}.opp" 2>&1) || fail "$b $o ${t%.lua}.opp differs from $t"
  done; done
  # Modules are found in the program's folder, wherever it is started and whatever its name.
  cp -r modules 'we;ird?'; mkdir -p other
  for o in "" -joff; do
    is "$(cat modules.txt; echo '= 0')" "$b" $o modules/main.opp a b
    is "$(cat modules.txt; echo '= 0')" "$b" $o 'we;ird?/main.opp' a b
    is "$(cat modules.txt; echo '= 0')" "$b" $o "$PWD/modules/main.opp" a b
    LUA_PATH='/none/?.lua' is "$(cat modules.txt; echo '= 0')" "$b" $o modules/main.opp a b
    cd modules; is "$(cat ../modules.txt; echo '= 0')" "$b" $o main.opp a b; in=main.opp is "$(cat ../modules.txt; echo '= 0')" "$b" $o --opp - a b; cd ..
    cd other; is "$(cat ../modules.txt; echo '= 0')" "$b" $o ../modules/main.opp a b; is $'false\n= 0' "$b" $o --opp -e 'print((pcall(require, "lib.text")))'; cd ..
  done
  cd modules; is $'1+2\n= 0' "$b" --opp -e 'print(require("lib.text").list { 1, 2 })'; is $'4\n= 0' "$b" -e 'print(#package.searchers)'
  for m in "" --lua51 --luajit; do "$b" $m -e 'require("lib.text")' 2>/dev/null && fail "$b $m finds .opp files"; done; cd ..
  # Nor does its library have what O++ adds.
  none='for _, n in pairs { "map", "filter", "reduce", "find", "keys", "values", "merge" } do assert(not table[n], n) end for _, n in pairs { "split", "trim", "starts_with", "ends_with" } do assert(not string[n], n) end for _, n in pairs { "clamp", "round", "sign", "lerp" } do assert(not math[n], n) end'
  for m in "" --lua51 --luajit; do is '= 0' "$b" $m -e "$none"; done; "$b" --opp -e "$none" 2>/dev/null && fail "$b --opp has no library"
  # Two languages are refused before anything runs.
  for c in "--opp --lua51" "--opp --luajit" "--opp --luau" "--lua51 --opp" "--luajit --opp" "--luau --opp"; do
    got=$(LUA_INIT='print("ran")' timeout 60 "$b" $c -e 'print("ran")' v.opp 2>&1); [ $? = 1 ] && [[ $got = *"'${c#* }' cannot be combined with '${c% *}'"* && $got != *ran$'\n'* ]] || fail "$c: $got"
  done
  # As without the name luajit, O++ has none of LuaJIT's options.
  for c in "$b --opp -jon v.lua" "./luajit -jon v.opp" "./luajit -j flush v.opp"; do got=$($c 2>&1); [ $? = 1 ] && [[ $got = *"unrecognized option '-j"* ]] || fail "$c: $got"; done
  cd "$top"
done
[ $bad = 0 ] && echo "O++ is Lua 5.5 and its own syntax"; exit $bad
