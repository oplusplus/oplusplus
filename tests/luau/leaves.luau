-- Built-in functions that compiled functions call themselves: `assert`, `setmetatable` as an argument or a result, `math.noise`.
local M = {}
M.__index = M
function M.get(o) return o.x end
local function new(x) return setmetatable({ x = x }, M) end
local function wrap(x) return M.get(setmetatable({ x = x }, M)) end
local function sure(a) assert(a) return assert(a + 1, "x") end
local function noise(x, y, z) return math.noise(x, y, z) * 2 end
local function noise1(x) return math.noise(x) end
local function walk(n) if n == 0 then return 0 end return noise(n / 3, n, 0.5) + noise1(n / 7) + sure(n) + new(n):get() + wrap(n) + walk(n - 1) end
local s = 0
for _ = 1, 300 do s += walk(40) end
print(s)
for i = 1, 300 do s += assert(i, "no") + noise(i / 7, 1, i) end
print(s)
for i = 1, 300 do
  local ok, e = pcall(function() for k = 1, 100 do assert(k < i, "past") end end)
  if i % 100 == 1 then print(ok, e) end
end
print(select("#", assert(1, 2, 3)), pcall(sure, nil), pcall(sure, false), pcall(assert))
print(pcall(noise, "a", 1, 1), pcall(noise, "1", 1, 0.5), noise(2, 3, 0.25), noise(0 / 0, 1, 1) == nil)
print(pcall(function() return setmetatable(1, M) end), pcall(function() return setmetatable({}, 2) end))
local locked, frozen = setmetatable({}, { __metatable = "no" }), table.freeze({})
for i = 1, 300 do
  local ok, e = pcall(function() return setmetatable(if i % 2 == 0 then locked else frozen, M) end)
  if i > 298 then print(ok, e) end
end
for i = 1, 300 do local o = new(i) setmetatable(o, nil) if i % 100 == 0 then print(getmetatable(o), o.get, setmetatable(o, M):get()) end end
