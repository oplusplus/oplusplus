-- What programs written for Lua 5.1 and LuaJIT rely on, found by running real ones. Output is compared with the real engines'.
local a, b = 1, 2
local function f() return a, print, b end
for i = 1, 4 do print(i, debug.getupvalue(f, i)) end
print(debug.getinfo(f, "u").nups, debug.setupvalue(f, 1, 10), debug.setupvalue(f, 2, 20), debug.setupvalue(f, 3, 1)) print(a, b)
print(debug.getinfo(function() return print end, "u").nups, debug.getupvalue(loadstring("return x"), 1))
print(pcall(function() return ("x")() end)) print(pcall(function() return ("woo"):bad() end))
print(tostring(setmetatable({}, { __tostring = function() return 5 end })), type(tostring(setmetatable({}, { __tostring = function() return {} end }))))
print(getmetatable(setmetatable({}, { __len = 1, __metatable = "m" })), package.loaded.utf8, tonumber(111, 2), tonumber(777, 8))
local ud = newproxy(true) getmetatable(ud).__len = function(...) return select("#", ...) + (select(2, ...) and 10 or 0) end print(#ud)
local names = {} for k in pairs(getmetatable(io.stdout)) do names[#names + 1] = k end table.sort(names) print(table.concat(names, " "))
print(getmetatable(io.stdout).__index == getmetatable(io.stdout), select("#", io.lines(arg[0])))
-- Another `tostring`, and environments of coroutines.
local T = tostring tostring = function(v) return "<" .. T(v) .. ">" end print(1, "a", nil) tostring = function() return {} end local r = { pcall(print, 1) } tostring = T print(r[1], r[2])
local seen local co = coroutine.create(function() print(1) return getfenv(0).mark, loadstring("return mark")() end)
debug.setfenv(co, setmetatable({ mark = "own" }, { __index = _G })) print(coroutine.resume(co)) print(mark, debug.getfenv(co).mark, debug.getfenv(ud) == _G)
local ue = {} debug.setfenv(ud, ue) print(debug.getfenv(ud) == ue)
-- Functions that end with a call of themselves inside a call of themselves.
local function g(x) if x <= 1 then return 1 end local y = g(x - 1) return g(y) end print(g(12))
local function tak(x, y, z) if y >= x then return z end return tak(tak(x - 1, y, z), tak(y - 1, z, x), tak(z - 1, x, y)) end print(tak(18, 12, 6))
-- `math.atan` looks at one argument, `math.atan2` needs two.
do
local atan, atan2, n = math.atan, math.atan2, 0
local function one(y) return atan(y) end local function two(y, x) return atan(y, x) end local function both(y, x) return atan2(y, x) end
local function tail(y, x) return (atan(y, x)), (atan2(y, x)) end
local a, b, c, d = 0, 0, 0, 0
for i = 1, 300 do a = a + one(i) b = b + two(i, 3) c = c + both(i, 3) local p, q = tail(i, 3) d = d + p - q end
for i = 1, 300 do n = n + math.atan(i, 2) - math.atan2(i, 2) + math.atan2(i, -i) end
print(("%.10g %.10g %.10g %.10g %.10g"):format(a, b, c, d, n))
print(("%.10g %.10g %.10g"):format(atan("1", {}), atan2("1", "2"), math.max(atan(1, 5), atan2(1, 5))))
print(pcall(atan2, 1) == false, pcall(atan2, 1, nil) == false, pcall(atan2) == false, pcall(atan) == false, atan == atan2)
for i = 1, 100 do pcall(function(y) return atan2(y) end, i) end
print((select(2, pcall(function() return (atan2(1)) end)):gsub("^.-: ", "")))
end
