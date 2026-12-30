-- Loops over tables without `pairs`, `typeof` and `math.random` in compiled functions and loops.
local function sum(t) local s, n = 0, 0 for k, v in t do s += v n += 1 end return s, n end
local plain = { 1, 2, 3, a = 4 }
local meta = setmetatable({ 5, 6 }, { __index = plain })
local own = setmetatable({}, { __iter = function() return function(_, i) i = (i or 0) + 1 if i < 4 then return i, i * i end end end })
local callable = setmetatable({}, { __call = function(_, _, i) i = (i or 0) + 1 if i < 6 then return i, 1 end end })
local all = { plain, meta, own, callable, {}, { 7 } }
local total = 0
for i = 1, 600 do local s, n = sum(all[i % (i > 300 and 6 or 1) + 1]) total += s * n end
print(total)
for _, bad in { 1, "x", false } do print(pcall(sum, bad)) end
-- The loop around them compiled, with the table made anew, changed on the way, and left early.
local out = 0
for i = 1, 400 do
  local t = { i, i + 1, x = i }
  for k, v in t do out += v if k == 1 and i % 3 == 0 then t[2] = nil end if k == "x" and i % 7 == 0 then break end end
  for _, v in { i % 2 == 0 and 1 or "2" } do out += tonumber(v) end
  setmetatable(t, i % 50 == 0 and { __iter = function(x) return next, { 100 } end } or nil)
  for _, v in t do out += v end
end
print(out)
local kinds = { 1, 1.5, "s", true, {}, print, sum, buffer.create(1), newproxy(), coroutine.create(sum) }
local function kind(x) return typeof(x) .. type(x) end
local seen = {}
for i = 1, 500 do local k = kind(kinds[i % #kinds + 1]) seen[k] = (seen[k] or 0) + 1 if typeof(kinds[i % 3 + 1]) == "number" then seen.n = (seen.n or 0) + 1 end end
local names = {} for k, v in seen do names[#names + 1] = k .. v end table.sort(names) print(table.concat(names, " "))
print(pcall(typeof))
local random = math.random
local function draw(a, b) return random(a, b) end
local function one(a) return random(a) end
math.randomseed(42)
local h, f = 0, 0
for i = 1, 500 do h = (h * 31 + random(6) + random(-5, i) * 7) % 1000003 f += random() end
print(h, string.format("%.9f", f))
for i = 1, 500 do h = (h * 31 + draw(1, i) + one(i)) % 1000003 end
print(h, draw(3, 3), draw(-2147483648, 2147483646), draw(1, 6.9), draw("2", 4))
random() random(5)
print(random(1000000))
for _, x in { { 2, 1 }, { 1, 4294967296 }, { -2147483648, 2147483647 }, { 0 }, { 1, 2, 3 }, { "x" }, { 0 / 0 } } do print(pcall(random, unpack(x))) end
for i = 1, 200 do local ok = pcall(draw, 1, 100 - i) if not ok then print("empty at", i) break end end
for _, x in { 2147483647, 2147483648, 4294967297, 1e15 } do print(x, pcall(function() local s = 0 for i = 1, 100 do s += draw(x > 1e9 and x or 1, x) + one(x) + random(x) end return s end)) end
for i = 1, 100 do local ok, r = pcall(draw, -i * 2^25, 5) if i > 97 or i == 64 then print(ok, r) end end
print(pcall(function() for i = 1, 200 do h += random(150 - i) end end))
local a = os.clock() repeat until os.clock() - a > 0.01 print(os.clock() > a)
