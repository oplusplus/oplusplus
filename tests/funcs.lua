-- Functions with code of their own, without loops around them that could take them in: each instruction, the ways out of it, and what
-- guesses about types get wrong.
local floor, unpack = math.floor, table.unpack or unpack
local old = _VERSION == "Lua 5.1"
-- Calls f(1) to f(n) from a function that has no loop.
local function each(lo, hi, f)
  if lo == hi then return f(lo) end
  local m = floor((lo + hi) / 2)
  each(lo, m, f)
  return each(m + 1, hi, f)
end
local function text(v)
  if v ~= v then return "nan" end
  if not old and math.type(v) == "integer" then return tostring(v) end
  if old and type(v) == "number" and v == floor(v) and v < 2^60 and v > -2^60 then return ("%.0f"):format(v) .. (v == 0 and 1 / v < 0 and "-" or "") end
  if type(v) == "number" then return ("%.14g"):format(v) .. "f" .. (v == 0 and 1 / v < 0 and "-" or "") end
  if type(v) == "table" or type(v) == "function" then return type(v) end
  return (tostring(v):gsub("^.-:%d+: ", ""))
end
-- What `f` returns for 1 to n, as one number, and some of it as text.
local function run(name, f, n)
  n = n or 4000
  local sum, some = 0, {}
  local function add(i, ...)
    local s, from = {}, { ... }
    each(0, select("#", ...), function(k) s[k] = text(from[k]) end)
    s = table.concat(s, ",")
    each(1, #s, function(k) sum = (sum * 31 + s:byte(k)) % 1000003 end)
    if i % 797 == 0 or i == n then some[#some + 1] = s end
  end
  each(1, n, function(i) return add(i, f(i)) end)
  print(name, sum, table.concat(some, " "))
end
local function guarded(f) return function(i) local a, b, c = pcall(f, i) return a, b, c end end

-- Numbers: whole ones that become floats, floats that were guessed to be whole, and the ends of what is whole.
local values = { 0, -0.0, 1, -1, 1.0, 2.5, -3, 7, 1e15, 2^53, -2^53, 2^31, -2^31, 1e308, -1e308, 1 / 0, 0 / 0, 0.1 }
local function math_of(a, b) return a + b, a - b, a * b, a / b, -a end
local function rest(a, b) return a % b, a ^ 2, a + 1, a - 1, 3 * a, a % 7 end
local function order(a, b) return a < b, a <= b, a > b, a >= b, a == b, a ~= b, a < 3, a >= -1, a == 1 end
local function pair(f) return function(i) if i < 2000 then return f(i, i % 9 + 1) end return f(values[i % 18 + 1], values[floor(i / 18) % 18 + 1]) end end
run("math", pair(math_of)) run("rest", guarded(pair(rest))) run("order", pair(order))
run("most", pair(function(a, b) local x, y = math.max(a, b), math.min(a, b) return x, y, math.abs(a), math.max(a, b, 5) end))
local grow = old and 9007199254738992 or math.maxinteger - 3000
local function wrap(a, b) return a + 1, a + b, a * 3, a - 5, 7 - a, -a - b, a * a, a * -b end
run("wraps", function(i) return wrap(grow + i, i) end)
run("wraps later", function(i) return wrap(i < 3000 and i or -grow - i, i) end)
run("strings", guarded(function(i) return (i > 3000 and "10" or i) + 1, "3" * i, 10 - (i > 3500 and "x" or 2) end))

-- Lists, fields, methods, metatables.
local meta = { __index = function(t, k) return k end, __newindex = function(t, k, v) rawset(t, k, v * 2) end, __len = function() return 77 end, __call = function(t, a, b) return b, a, t.n end,
  __eq = function() return true end, __lt = function(a, b) return a.n < b.n end, __le = function(a, b) return a.n <= b.n end, __add = function(a, b) return "sum" end, __concat = function(a, b) return "joined" end, __unm = function() return "minus" end }
local base = { n = 5 } function base:get(x) return self.n + x end
local class = { __index = base }
local shared = {}
run("fields", function(i)
  local t = { n = i, [1] = 4, i, i + 1 }
  t.x = i; t.y = t.x; t[3] = t; t[i % 5 + 1] = i; t.x = nil; t[2.0] = 6; t[2.5] = 1
  shared[i] = t.y; shared[i - 1] = i % 3 == 0 and i or nil; shared["k" .. i % 50] = i
  return t.n, t.x, t.y, #t > 1, t[1], t[2], t[2.5], shared[i], shared[i - 1], shared["k7"], ("abc"):len(), ("x"):rep(3)
end)
run("meta", function(i)
  local t = setmetatable({ n = i }, i > 2000 and meta or class)
  if i > 2000 then t.z = i return t.n, t.z, t.w, t[i], t(1, 2), t == setmetatable({}, meta), t < setmetatable({ n = 3000 }, meta), t + 1, t .. "x", -t end
  return t.n, t:get(1), t.get == base.get, t.w
end)
local function put(t, k, v) t[k] = v return rawget(t, k) end
run("puts", function(i)
  local t = setmetatable({ 1, 2 }, i > 2000 and i % 2 == 0 and meta or nil)
  return put(t, "a" .. i % 3, i), put(t, 1, i), put(t, 3, i), put(t, 9, i), put(t, 2.5, i), put(t, 1, nil), put(t, 2.0, i), put(t, "a1", i), #t > 1
end)
run("errors", guarded(function(i)
  local k = i % 9
  if k == 1 then return i + nil elseif k == 2 then return ({}).x.y elseif k == 3 then return #i elseif k == 4 then local t = nil t[1] = i
  elseif k == 5 then return i < "x" elseif k == 6 then return i() elseif k == 7 then error({}) elseif k == 8 then return ("x").y.z end
  return i
end))

-- Calls: arguments and results by number, `...`, tail calls, built-in functions, closures and their variables.
local function many(...) local a, b = ... return select("#", ...), a, b, ... end
local function give(n) if n == 0 then return end if n == 1 then return 1 end if n == 2 then return 1, 2 end return 1, 2, 3, nil end
run("calls", function(i) local a, b, c = give(i % 4) local t = { give(i % 4) } return a, b, c, #t % 4, many(i, give(i % 3)) end)
run("lists", function(i) local a, b = unpack({ i, i + 1, i + 2 }, i % 3 + 1) return a, b, (many(unpack({ 1, 2, 3 }))) end)
local function even(n) if n == 0 then return true end return (function(m) if m == 0 then return false end return even(m - 1) end)(n - 1) end
run("tails", function(i) return even(i % 40) end, 1000)
run("builtins", function(i) return tostring(i), type(i % 2 == 0 and i or "x"), floor(i / 7), math.sqrt(i), ("%d"):format(i), rawget(shared, 5), setmetatable({}, class).n end)
run("returned", function(i) return setmetatable({ i }, class) end, 1500)
local function counter(k) local n = 0 return function() n = n + k return n end, function(v) n = v end end
run("closures", function(i) local add, set = counter(i) add() local a = add() set(i % 10) if i % 2 == 0 then set("5") end return a, add() end)
run("captured", function(i) local fs, x = {}, i do local y = x * 2 fs[1] = function() y = y + 1 return y + x end end x = x + 1 return fs[1](), fs[1](), x end)
run("logic", function(i) local a, b = i % 3 == 0, i % 5 == 0 and i return a and b, a or b, not a, a and 1 or 2, b == false, (a or nil) == nil end)
run("joins", guarded(function(i) return "a" .. i, i .. "b" .. i / 2, "x" .. (i % 900 == 0 and {} or "y") end))
run("iterate", function(i) local s = 0 for k, v in pairs { a = 1, b = 2, 3 } do s = s + v end for _, v in ipairs { 4, i } do s = s + v end for j = 3, 1, -1 do s = s + j end return s end)
run("goes", function(i) local s = 0 while i > 0 do s = s + i i = floor(i / 2) if s > 6000 then break end end repeat s = s - 3 until s < 100 return s end)

run("never", function(i) local n = 0 if 69 then n = i else for j = 1, 6, 4 do n = n + j if n > 12 then break end end while n < 5 do n = n + 1 end end return n end)
-- A type that was always the same and no longer is, a function that is replaced, and one that is made again and again.
local part = function(x) return x + 1 end
run("replaced", function(i) if i == 3000 then part = function(x) return "new", x end elseif i == 3500 then part = math.max end return part(i, 1) end)
local function kind(v) return v == nil, v and 1, type(v) end
run("kinds", function(i) return kind(i < 3000 and i or i % 4 == 0 and "s" or i % 4 == 1 and nil or i % 4 == 2 and {} or false) end)
run("made", function(i) return (function(a) return a + i end)(1) end)

local result = function(i) if i > 3500 then return i % 3 == 0 and "7" or i / 2 elseif i > 3000 then return i + 0.5 end return i end
local function use(i) local a = result(i) local b = a + 1 local c, d = result(i + 1), result(i + 2) return b, c * 2, d, a == c, i end
run("results", use)
local conv = math.sqrt
local function converted(i) local a = conv(i) return a + 1, a * 2, a end
run("converted", function(i) if i == 3000 then conv = floor elseif i == 3500 then conv = math.abs elseif i == 3700 then conv = tostring end local a, b, c = converted(i) return a, b, c end)
-- Loops that are left inside a function that they called, and one that ends there with an error.
local function deeper(j, k) if j % 7 == 3 then return j + 0.5 elseif j % 11 == 5 then return nil elseif j == k then error("stop " .. j, 0) end return j end
local function pick(j, k) local v = deeper(j, k) if not v then return 1 end return v * 2 end
run("left", function(i)
  local s, n = 0, 0
  local ok, e = pcall(function() for j = i, i + 40 do s = s + pick(j, i > 1500 and i + 38 or 0) n = n + 1 end return "done" end)
  return ok, e, s, n
end, 2000)

-- Too deep, with an error far down, in coroutines, and with a stack that has to grow.
local depth
local function down(k) depth = k return 1 + down(k + 1) end
local function sum(k) if k == 0 then return 0 end return k + sum(k - 1) end
local function fall(k) if k == 0 then error("bottom", 0) end return 1 + fall(k - 1) end
run("deep", function(i) local ok, e = pcall(down, 1) return ok, tostring(e):match("stack overflow"), depth > 1000, sum(i * 100) end, 20)
run("falls", function(i) return pcall(fall, i % 200) end, 1000)
run("coroutines", function(i)
  local co = coroutine.wrap(function(a) local b = coroutine.yield(a + sum(i % 60)) return b, (coroutine.yield(b * 2)) end)
  return co(i), co(2), co("end")
end, 2000)
local function tree(n) if n == 0 then return {} end return { tree(n - 1), tree(n - 1), n = n } end
local function count(t) if not t[1] then return 1 end return 1 + count(t[1]) + count(t[2]) + (t.n - t.n) end
run("trees", function(i) return count(tree(i % 8)) end, 300)
collectgarbage()
run("text", function(i) local t = {} each(1, 5, function(k) t[k] = "s" .. (i * k) end) return #table.concat(t), t[5] end, 2000)
print(#shared > 0)

-- A function that is called once: its loop cannot be recorded, as it goes through a coroutine each time, so the function itself gets code while it runs.
local function once(...)
  local co = coroutine.wrap(function(a) while true do a = coroutine.yield(a + 1, a % 3) end end)
  local n, s, t = 0, 0.5, { ... }
  for i = 1, 60000 do
    local x, y = co(i)
    if y == 0 then n = n + x elseif y == 1 then s = s + x / 2 else t[#t + 1 - i % 2] = x end
  end
  return n, s, #t, t[#t], select("#", ...)
end
print("once", once(7, 8, 9))
