#!/bin/bash
# interrupt.sh OPP...: Ctrl-C must raise an error in every kind of endless loop, `io.popen` must not wait for the
# command, and `os.clock` must count only the program's own time.
dir=$(mktemp -d); trap 'rm -rf "$dir"' EXIT; n=0
while read -r code; do
  for opp; do for o in "" -joff; do
    n=$((n + 1))
    (timeout --foreground -k 5 -s INT 1 "$opp" $o -e "local ok, e = pcall(function() $code end) print(ok, e)" > "$dir/$n" 2>&1
     grep -q '^false.*interrupted!$' "$dir/$n" || echo "FAIL $opp $o does not stop in: $code") &
  done; done
done > "$dir/log" <<'L'
while true do end
for i = 1, math.huge do end
for x = 0.5, math.huge do end
repeat local x = 1 until false
local i = 0 repeat i = i + 1 until i < 0
::a:: goto a
local function f() return f() end f()
local function f(n) if n > 0 then return f(n - 1) + 1 end return 0 end while true do f(50) end
local t = {1, 2} while true do for k, v in pairs(t) do t[k] = v + 1 end end
local s = 0.5 while true do s = s + math.sin(s) end
local f = coroutine.wrap(function() while true do coroutine.yield(1) end end) while true do f() end
for x in function() return 1 end do end
debug.sethook(function() end, "l") while true do end
L
wait
for opp; do
  "$opp" -e 'local c = os.clock() local f = io.popen("echo a; sleep 1; echo b") local t = os.time()
    assert(f:read() == "a" and os.time() - t < 2 and f:read() == "b" and f:close() and os.clock() - c < 0.5)
    local w = io.popen("cat >/dev/null; exit 3", "w") w:write("x") assert(select(3, w:close()) == 3)' || echo "FAIL $opp: popen or clock" >> "$dir/log"
done
if [ -s "$dir/log" ]; then cat "$dir/log"; exit 1; fi
echo "$n endless loops stopped"
