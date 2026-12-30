local w = coroutine.wrap(function() while true do coroutine.yield("old") end end)
local co2 = coroutine.create(function() while true do coroutine.yield("new") end end)
local function go(n) local r for i = 1, n do r = w() end return r end
print(go(500))
if debug and debug.setupvalue then
  print(debug.setupvalue(w, 1, co2))
  print(go(500))
else
  print("setupvalue unavailable")
end
