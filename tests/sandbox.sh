#!/bin/bash
# sandbox.sh OPP...: what `--sandbox` takes away, in each language, and that nothing goes on after a limit. The cases run side by side.
# Macs have no `timeout`, and a bash without `wait -n`.
command -v timeout > /dev/null || timeout() { shift 2; perl -e 'alarm shift; exec @ARGV' "$@"; }
dir=$(mktemp -d); trap 'rm -rf "$dir"' EXIT; n=0; unset LUA_INIT LUA_INIT_5_5
# is WANT ARGS...: the output (standard error too) has WANT in it, and the exit code is 0, or 1 after a limit. SURVIVED must never be there.
is() {
  n=$((n + 1)); while [ "$(jobs -rp | wc -l)" -ge "${JOBS:-6}" ]; do wait -n 2> /dev/null || sleep 0.05; done
  (ulimit -v 8000000 2> /dev/null; want=$1; shift; got=$(timeout -k 1 50 "$@" 2>&1 < /dev/null); c=$?; got=${got//$'\r'/}
   case $want in "stopped"*) code=1 ;; *) code=0 ;; esac
   [[ $got = *"$want"* && $got != *SURVIVED* && $c = $code ]] || printf 'FAIL %s\n  wanted %s and %s, got %s: %s\n' "$*" "$code" "$want" "$c" "${got:0:300}" > "$dir/$n") &
}
steps='stopped by the sandbox: more than 10000000 steps' time='stopped by the sandbox: more than 10 seconds'
for b; do
  b=$(realpath "$b")
  # The names that are left.
  for m in "" --opp --lua51 --luajit --luau; do
    is "fine" "$b" --sandbox $m -e '
      for _, k in ipairs { "io", "package", "require", "debug", "dofile", "loadfile", "module", "jit", "ffi", "library", "jit_control", "ffi_library" } do assert(_G[k] == nil, k) end
      local n = 0 for k in pairs(os) do n = n + 1 end
      assert(n == 4 and os.time and os.clock and os.date and os.difftime)
      for _, k in ipairs { "string", "table", "math", "coroutine", "pcall", "print", "setmetatable", "tostring", "select" } do assert(_G[k], k) end
      assert(("x"):rep(3) == "xxx" and #table.concat({ 1, 2 }, ",") == 3) print("fine")'
    is "$steps" "$b" --sandbox $m -e 'while true do pcall(function() while true do end end) end print("SURVIVED")'
  done
  for m in "" --lua51 --luajit; do
    is "false" "$b" --sandbox $m -e 'local f = load(string.dump(function() return 1 end)) print(f ~= nil)'
    is "2" "$b" --sandbox $m -e 'print(load("return 1 + 1")())'
  done
  for m in --lua51 --luajit; do is "5 nil" "$b" --sandbox $m -e 'x = 5 local f = setfenv(function() return y end, { y = 5 }) print(f() .. " " .. tostring(getfenv(f).x)) assert(getfenv(1) == _G and getfenv(print).io == nil)'; done
  printf '#!/usr/bin/env luajit\nprint(jit, io, bit.band(6, 3))\n' > "$dir/line.lua"; is $'nil\tnil\t2' "$b" --sandbox "$dir/line.lua"
  is 'as an option' bash -c '"$@"; [ $? = 1 ]' _ "$b" --sandbox -e 'x = 1' "$dir/line.lua"
  printf 'local f = io.open(arg[1], "wb") f:write(string.dump(load "print(1)")) f:close()' > "$dir/w.lua"; "$b" "$dir/w.lua" "$dir/code.luac"
  is 'attempt to load a binary chunk' bash -c '"$@"; [ $? = 1 ]' _ "$b" --sandbox "$dir/code.luac"
  LUA_INIT='x = 1' is "nil" "$b" --sandbox -e 'print(x)'
  for o in "-l x" "--luajit -jon"; do is "cannot be combined with '--sandbox'" bash -c '"$@"; [ $? = 1 ]' _ "$b" --sandbox $o -e 'print("SURVIVED")'; done
  # Each text has its own steps, and the same program always needs the same.
  is "fine" "$b" --sandbox -e 'for i = 1, 4000000 do end' -e 'for i = 1, 4000000 do end print("fine")'
  is "fine" "$b" --steps 1000 -e 'for i = 1, 900 do end print("fine")'
  is "stopped by the sandbox: more than 1000 steps" "$b" --steps 1000 -e 'for i = 1, 1000 do end print("SURVIVED")'
  is "fine" "$b" --steps 60000000 -e 'for i = 1, 50000000 do end print("fine")'
  # Nothing that Lua calls goes on, wherever the limit comes.
  while read -r code; do is "$steps" "$b" --sandbox -e "$code print('SURVIVED')"; done <<'L'
while true do xpcall(function() while true do end end, function() while true do end end) end
while true do coroutine.wrap(function() pcall(function() while true do end end) end)() end
local co = coroutine.create(function() while true do coroutine.yield() end end) while true do coroutine.resume(co) end
do local x <close> = setmetatable({}, { __close = function() print("SURVIVED") end }) while true do end end
setmetatable({}, { __gc = function() while true do end end }) collectgarbage()
setmetatable({}, { __gc = function() print("SURVIVED") end }) while true do end
x = setmetatable({}, { __gc = function() while true do end end }) do return end
local function f() return f() end f()
local function f(n) if n > 0 then f(n - 1) end end while true do f(100) end
local t = setmetatable({}, { __index = function(t, k) return t[k - 1 + 1 > 0 and 0 or k] end, __add = function() while true do end end }) local x = t + 1
table.sort({ 1, 2, 3 }, function() while true do end end)
string.gsub("x", "x", function() while true do end end)
load(function() while true do end end)
for x in function() return 1 end do end
::a:: goto a
tostring(setmetatable({}, { __tostring = function() while true do end end }))
for _ in string.gmatch(("x"):rep(20000000), "x") do end
load(("x = 1 "):rep(2000000))
L
  for m in "" --lua51 --luau; do is "stopped by the sandbox: more than 200 nested calls" "$b" --sandbox $m -e 'local function f() return 1 + f() end while true do pcall(f) end'; done
  is "fine" "$b" --sandbox -e 'local function f(n) return n == 0 and 0 or 1 + f(n - 1) end assert(f(190) == 190) print("fine")'
  is "stopped by the sandbox: more than 262144 tables" "$b" --sandbox -m 1000 -e 'pcall(function() local t = {} for i = 1, 300000 do t[i] = {} end end) print("SURVIVED")'
  is "fine" "$b" --sandbox -e 'for i = 1, 1000000 do local t = { i } end print("fine")'
  for m in "" --lua51 --luau; do is "stopped by the sandbox: more memory than 64 MB" "$b" --sandbox $m -e 'pcall(function() local s = "x" while true do s = s .. s end end) print("SURVIVED")'; done
  is "stopped by the sandbox: more memory than 8 MB" "$b" --sandbox -m 8 -e 'pcall(string.rep, "x", 1 << 24) print("SURVIVED")'
  # Much work in one built-in function is many steps, and what it makes is the program's memory.
  while read -r code; do is "$steps" "$b" --sandbox -e "pcall(function() $code end) print('SURVIVED')"; done <<'L'
string.find(("a"):rep(200000), (".-"):rep(6) .. "b")
string.find(("a"):rep(1000000), "a-b")
string.find(("("):rep(1000000), "%b()")
table.move({}, 1, 1 << 60, 2)
table.insert(setmetatable({}, { __len = function() return 1 << 60 end }), 1, 1)
table.remove(setmetatable({}, { __len = function() return 1 << 60 end }), 1)
table.sort(setmetatable({}, { __len = function() return (1 << 31) - 2 end }))
local t = {} for i = 1, 1000000 do t[i] = i end while true do table.insert(t, 1, 0) table.remove(t, 1) end
load(os.date)
L
  while read -r code; do is "stopped by the sandbox: more memory than 64 MB" "$b" --sandbox -e "pcall(function() $code end) print('SURVIVED')"; done <<'L'
local s = ("x"):rep(20000000) load(function() return s end)
os.date(("%c"):rep(20000000))
local s = ("x"):rep(20000000) s:gsub("x*", ("%0"):rep(1000000))
L
  is "stopped by the sandbox: more than 1000 steps" "$b" --luau --steps 1000 -e 'pcall(string.split, ("a"):rep(100000), ("a"):rep(50000) .. "b") print("SURVIVED")'
  is "$time" "$b" --sandbox -e 'local s = ("x"):rep(20000000) while true do pcall(string.reverse, s) end'
  is "$steps" "$b" --sandbox -e 'pcall(string.find, ("x"):rep(20000000), "[" .. ("ab"):rep(100000) .. "]") while true do end'
  # No limit ends the compiler, so its time must not grow with the square of the source.
  while read -r code; do is "fine" "$b" --sandbox -e "local n = 200000 assert(load($code)) print('fine')"; done <<'L'
"local x if x then " .. ("elseif x then "):rep(n) .. "end"
"local a return " .. ("a and a or "):rep(n) .. "a"
"while true do " .. ("if x then break end "):rep(n) .. "end"
("do local a f = function() return a end end "):rep(100000)
L
done
wait
cat "$dir"/[0-9]* 2> /dev/null && exit 1
echo "$n programs in the sandbox do as they should"
