-- Hot loops and calls. tests/run.sh compares what this prints with C Lua.
-- Short binary slices must retain every byte, including leading and trailing zeros.
do
  local seen = {}
  for len = 1, 5 do
    for pos = 1, len do
      for n = 1, 255 do
        local key = ("\0"):rep(pos - 1) .. string.char(n) .. ("\0"):rep(len - pos)
        local part = string.sub("[" .. key .. "]", 2, len + 1)
        assert(part == key and not seen[part])
        seen[part] = true
      end
    end
  end
  collectgarbage()
  for key in pairs(seen) do assert(seen[string.sub(key .. "!", 1, #key)]) end
end
-- Loops over tables of every shape, long enough to be compiled as a whole.
do
  local function sum(t, f)
    local n, s = 0, 0
    for k, v in f(t) do n = n + 1 s = s + (tonumber(v) or 1) if n > 9999 then error("endless") end end
    return n .. ":" .. s
  end
  local function count(t) local n = 0 for k, v in next, t do n = n + 1 if n > 9999 then error("endless") end end return n end
  local shapes = {
    {}, {1}, {1, 2, 3}, {[0] = 5}, {[0] = 5, 1, 2, 3}, {[-1] = 7, [0] = 5, 1, 2}, {x = 1}, {x = 1, y = 2, z = 3},
    {1, 2, 3, x = 4, y = 5}, {1, nil, 3}, {1, nil, 3, x = 9}, {[1.5] = 1, [2.5] = 2}, {[true] = 1, [false] = 2},
    {[100] = 1, [200] = 2, [300] = 3}, {x = 1.5, y = 2, z = 3.5}, {1.5, 2, 3.5}, {1, 2, 3, [5] = 5, [6] = 6},
  }
  local big, list, holes = {}, {}, {}
  for i = 1, 200 do big["k" .. i] = i list[i] = i holes[i] = i holes["h" .. i] = i end
  for i = 3, 200, 3 do holes[i] = nil holes["h" .. i] = nil end
  shapes[#shapes + 1] = big shapes[#shapes + 1] = list shapes[#shapes + 1] = holes
  for i = 1, #shapes do
    local t, seen = shapes[i], {}
    for r = 1, 150 do
      local s = sum(t, pairs) .. " " .. sum(t, ipairs) .. " " .. count(t)
      if not seen[s] then seen[s] = true print(i, r, s) end
    end
  end
  -- Short ones in a long one.
  local s = 0
  for r = 1, 3000 do
    for _, v in pairs(shapes[r % #shapes + 1]) do s = s + v end
    for _, v in ipairs(shapes[r % #shapes + 1]) do s = s + v * 2 end
  end
  print(s)
  -- Values change and fields go away on the way.
  for r = 1, 60 do
    local t = {}
    for i = 1, 40 do t["a" .. i] = i t[i] = i end
    for k, v in pairs(t) do t[k] = v + 1 end
    for k, v in pairs(t) do if v % 2 == 0 then t[k] = nil end end
    local n, z = 0, 0
    for k, v in pairs(t) do n = n + 1 z = z + v end
    for k in pairs(t) do t[k] = nil end
    if r % 20 == 0 then print(n, z, next(t)) end
  end
  -- A field is written through its name inside the loop.
  local t, z = {a = 1, b = 2, c = 3, d = 4}, 0
  for r = 1, 300 do for k, v in pairs(t) do t.b = t.b + 1 z = z + t.b if k ~= "b" then z = z + v end end end
  print(z, t.b)
  -- Metatables, one of which comes late.
  local m = setmetatable({1, 2}, {__index = function(_, i) if i < 6 then return i * 10 end end})
  local q = setmetatable({}, {__pairs = function(x) return function(_, k) k = (k or 0) + 1 if k < 5 then return k, k end end, x, nil end})
  local e, late = setmetatable({x = 1, y = 2}, {__index = {z = 3}}), {x = 1, y = 2}
  for r = 1, 400 do
    z = 0
    for _, v in ipairs(m) do z = z + v end
    for _, v in pairs(q) do z = z + v end
    for _, v in pairs(e) do z = z + v end
    for _, v in pairs(late) do z = z + v end
    if r == 300 then print(z) setmetatable(late, {__pairs = function() return next, {q = 7}, nil end}) end
  end
  print(z)
  -- Out of the middle, with more variables than there are results; and a list that gets longer meanwhile.
  local c = 0
  for r = 1, 500 do for k, v, w in pairs(big) do if v == r % 200 + 1 then c = c + v + (w or 1) break end end end
  for r = 1, 300 do local n = 0 for i, v in ipairs(list) do n = n + 1 if i == 200 and #list < 230 then list[#list + 1] = i end end c = c + n end
  print(c)
end
-- Variables that inner functions use: never assigned to, assigned to later, and changed behind the compiler's back.
do
  local function fib(n) if n < 2 then return n end return fib(n - 1) + fib(n - 2) end
  assert(fib(24) == 46368 and fib(20.0) == 6765.0 and math.type(fib(15.0)) == "float")
  local calls = 0
  local function f(x) return x + 1 end
  local function g(x) calls = calls + 1 return f(x) end
  local s = 0
  for i = 1, 3000 do s = s + g(i) end
  assert(s == 4504500 and calls == 3000)
  for i = 1, 10 do local n, v = debug.getupvalue(g, i) if n == "f" then debug.setupvalue(g, i, function(x) return x * 2 end) end end
  s = 0 for i = 1, 3000 do s = s + g(i) end
  assert(s == 9003000)
  local h = function(x) return -x end
  local function k(x) return h(x) end
  s = 0 for i = 1, 3000 do s = s + k(i) end
  assert(s == -4501500)
  h = function(x) return x end
  s = 0 for i = 1, 3000 do s = s + k(i) end
  assert(s == 4501500)
end
do -- joined and set through debug
  local a, b = 1, 100
  local function f() return a end
  local function g() return b end
  local s = 0 for i = 1, 3000 do s = s + f() end
  assert(s == 3000)
  debug.upvaluejoin(f, 1, g, 1)
  s = 0 for i = 1, 3000 do s = s + f() end
  assert(s == 300000)
  local c = 5
  local function q() return c end
  s = 0 for i = 1, 3000 do s = s + q() end
  assert(s == 15000)
  for i = 1, 100 do local n = debug.getlocal(1, i) if n == "c" then debug.setlocal(1, i, 7) end if not n then break end end
  s = 0 for i = 1, 3000 do s = s + q() end
  assert(s == 21000, s)
end
do -- one function, many closures
  local fs = {}
  for i = 1, 20 do local up = i local n = tostring fs[i] = function(x) if x then return n(up) end return up + x_ end end
  x_ = 1
  local s = 0
  for r = 1, 300 do for i = 1, 20 do s = s + fs[i]() + #fs[i](true) end end
  assert(s == 300 * (210 + 20 + 31), s)
  local mk = function(op) return function(a, b) return op(a, b) end end
  local add, mul = mk(function(a, b) return a + b end), mk(function(a, b) return a * b end)
  s = 0 for i = 1, 2000 do s = s + add(i, 1) - mul(i, 2) end
  assert(s == -1999000, s)
end
do -- what a constant holds stays, and goes when it can
  local weak = setmetatable({}, { __mode = "k" })
  local function run()
    local t = {} weak[t] = true
    local function get() return t end
    local n = 0 for i = 1, 3000 do if get() == t then n = n + 1 end end
    return n
  end
  assert(run() == 3000) collectgarbage() collectgarbage()
  assert(next(weak) == nil)
end
do -- _ENV that changes
  local src = "local s = 0 for i = 1, 3000 do s = s + val end return s"
  local f, g = load(src, "a", "t", { val = 2 }), load(src, "a", "t", { val = 3 })
  assert(f() == 6000 and g() == 9000 and f() == 6000)
  val = 1
  local h = load("return function() local s = 0 for i = 1, 100 do s = s + val end return s end, function(e) _ENV = e end")
  local get, set = h()
  for i = 1, 50 do assert(get() == 100) end
  set({ val = 4 })
  for i = 1, 50 do assert(get() == 400) end
  local k = load("local function f() local s = 0 for i = 1, 100 do s = s + val end return s end return f")()
  for i = 1, 50 do assert(k() == 100) end
  debug.setupvalue(k, 1, { val = 9 })
  for i = 1, 50 do assert(k() == 900) end
  local s = 0 for i = 1, 500 do val = val + 1 s = s + val end
  assert(val == 501 and s == 125750) val = nil
end
do -- C's functions in a loop
  local s, m = 0.0, 0
  for i = 1, 2000 do s = s + math.sin(i) * math.cos(i / 2) + math.exp(-i / 100) + math.log(i) + (i / 10) ^ 1.5 + i ^ 2 + i ^ 0.5 m = m + i end
  print(string.format("%.10g", s), m)
  s = 0 for i = 1, 500 do local x = i % 7 / 7 s = s + math.tan(x) + math.asin(x) + math.acos(x) if i % 50 == 0 then s = s + math.sin(s) end end
  print(string.format("%.10g", s))
  local a, b, c, d, e, f, g, h, p, q = 1.5, 2.5, 3.5, 4.5, 5.5, 6.5, 7.5, 8.5, 1, 2
  for i = 1, 900 do a = a + math.sin(b) b = b + c * .5 c = c - d * .1 d = d + e * .01 e = -e + f f = f + g * .001 g = g - h * .01 h = h + math.cos(a) p = p + q q = q ~ p end
  print(string.format("%.10g %.10g %.10g %.10g %d %d", a, b, h, g, p, q))
end
do -- lists with nil, with and without a metatable
  local t = {} for i = 1, 400 do t[i] = i end
  for i = 2, 400, 2 do t[i] = nil end t[400] = 1
  for r = 1, 3 do for i = 1, 400 do t[i] = r end end
  local n = 0 for i = 1, 400 do n = n + t[i] end assert(n == 1200)
  local log = 0
  local u = setmetatable({}, { __newindex = function(t, k, v) log = log + 1 rawset(t, k, v) end })
  for i = 1, 400 do u[i] = i end for i = 2, 398, 2 do u[i] = nil end
  for i = 1, 400 do u[i] = true end
  assert(log == 599, log)
  local step = 3
  local w = {} for i = 1, 3000 do w[i] = false end
  for r = 1, 40 do for i = r, 3000, step do w[i] = 7 end end
  n = 0 for i = 1, 3000 do if w[i] == 7 then n = n + 1 end end assert(n == 3000)
end
do -- numbers that are no longer whole
  local function down(n, by) if n <= 0 then return n end return down(n - 1, by) end
  for i = 1, 200 do assert(down(9, 1) == 0) end
  assert(down(3.5) == -0.5) for i = 1, 200 do assert(down(3.5) == -0.5) end
  assert(not pcall(down, {})) assert(down("4" + 0) == 0)
  local big = math.maxinteger - 1
  local function up(n, k) if k == 0 then return n end return up(n + 1, k - 1) end
  for i = 1, 200 do assert(up(big, 3) == math.mininteger + 1) end
  local mt = { __sub = function(a, b) return 0 end, __lt = function() return true end, __le = function(a, b) return false end }
  assert(down(setmetatable({}, mt)) == 0)
end
do -- results of functions that are called in different ways
  local function three(a) return a, a + 1, a + 2 end
  local function none() end
  local s = 0
  for i = 1, 1000 do local x = three(i) local a, b, c, d = three(i) local t = { three(i) } none() local e = none() s = s + x + b + c + #t + (d and 1 or 0) + (e and 1 or 0) + select("#", three(i)) end
  assert(s == 1000 * 500 * 3 + 1500 + 3000 + 6000, s)
  local co = coroutine.wrap(function() for i = 1, 500 do coroutine.yield(three(i)) end return three(0) end)
  local n = 0 for i = 1, 501 do local a, b, c = co() n = n + a + b + c end print(n)
  assert(select("#", pcall(three, 1)) == 4)
end
do -- short loops in a long one: always as many rounds, then not
  local function inner(n, stop)
    local c = 0
    for i = 1, 3000 do
      for j = 1, i < stop and 3 or n do c = c + i % j if c % 1001 == 1000 then break end end
      local w = 0 while w < 4 do w = w + 1 if w == n then c = c + 1 end end
      repeat w = w - 1 until w < 1
      for j = 1, 2 do for k = 1, 2 do c = c + j * k end end
    end
    return c
  end
  for _, n in ipairs { 0, 1, 3, 8, 30 } do print(n, inner(n, 1), inner(n, 2000), inner(n, 9000)) end
end
do -- From the random programs: a loop whose numbers stop being whole, in functions too long to be compiled again in
-- the test build's small code area. It hung.
local V = {} V.__index = V
local function new(x) return setmetatable({x = x, n = 0}, V) end
 function V.put(s, x) s.x = x return s end 
local function show(v) return (tostring(v):gsub('0x%x+', '')) end
local function out(...) local t = table.pack(...) for i = 1, t.n do t[i] = show(t[i]) end print(table.concat(t, ' ')) end
local up = 0 local function count(d) up = up + d return up end
G = 1 
local function run0(s, q, n, m) local o, p, l, ok, k = new(0), new(2), {1, 2, 3, 4, 5, 6, 7}, true, 2 local w, h = {}, {a = 1, b = 2, c = 3}
for i = 1, 300, 2 do
 for _, a in ipairs{'a', 'b', 'c'} do local v = h[a] or 1 end end
return s, q, n, m, o, p, l, ok, k, up, G end
local function run1(s, q, n, m) local o, p, l, ok, k = new(2.5), new(2), {1, 2, 3, 4, 5, 6, 7}, true, 2 local w, h = {}, {a = 1, b = 2, c = 3}
for i = 1, 200 do
 w[i * 3 % 40 + 1] = 2
 p = o:put((i // 2))
 if #s < 2 then s = 'abcdefgh' end
 if n ~= n or n > 1e9 or n < -1e9 then n = 1 end if up > 1e9 or up < -1e9 or up ~= up then up = 0 end if m ~= m or m > 1e9 or m < -1e9 then m = 1 end if #l > 50 then l = {1} end if h.d ~= h.d or (h.d or 0) > 1e9 or (h.d or 0) < -1e9 then h.d = 1 end for _, a in ipairs{'a', 'b', 'c'} do local v = h[a] or 1 if v ~= v or v > 1e9 or v < -1e9 then h[a] = 1 end end if G ~= G or G > 1e9 or G < -1e9 then G = 1 end if o.x ~= o.x or o.x > 1e9 or o.x < -1e9 then o = new(1) end if p.x ~= p.x or p.x > 1e9 or p.x < -1e9 then p = new(2) end end
for i = 200, 1, -1 do
 ok = pcall(fails, count(0), 7)
 for a, v in pairs(l) do if type(v) == 'number' then n = n + v end end
 if i % 10 == 0 then n = #s:sub(i % 20 - 9) end
 m = 6
 if #s < 2 then s = 'abcdefgh' end
 if n ~= n or n > 1e9 or n < -1e9 then n = 1 end if up > 1e9 or up < -1e9 or up ~= up then up = 0 end if m ~= m or m > 1e9 or m < -1e9 then m = 1 end if #l > 50 then l = {1} end if h.d ~= h.d or (h.d or 0) > 1e9 or (h.d or 0) < -1e9 then h.d = 1 end for _, a in ipairs{'a', 'b', 'c'} do local v = h[a] or 1 if v ~= v or v > 1e9 or v < -1e9 then h[a] = 1 end end if G ~= G or G > 1e9 or G < -1e9 then G = 1 end if o.x ~= o.x or o.x > 1e9 or o.x < -1e9 then o = new(1) end if p.x ~= p.x or p.x > 1e9 or p.x < -1e9 then p = new(2) end end
return s, q, n, m, o, p, l, ok, k, up, h.a, h.b, h.c, h.d, w[1], w[2], w[7], w[39], G end
out(pcall(run1, 'abcdefghij', 'xy', 0, 1)) up, G = 0, 1
out(pcall(run1, 'aé', 'aé', 1.5, 2)) up, G = 0, 1
local function run2(s, q, n, m) local o, p, l, ok, k = new(1), new(0), {1, 2, 3, 4, 5, 6, 7}, true, 2 local w, h = {}, {a = 1, b = 2, c = 3}
for i = 1, 200 do
 for _, a in ipairs{'a', 'b', 'c'} do local v = h[a] or 1 end end
return s, q, n, m, o, p, l, ok, k, up, G end
G = nil
end
do -- One look at a list's length for a whole loop
  local function fill(n) local t = {} for i = 1, n do t[i] = i end return t end
  local function add(t, a, b, c) local s = 0 for i = a, b, c do s = s + (t[i] or 1000) end return s end
  local function up(t, a, b) local s = 0 for i = a, b do s = s + (t[i] or 1000) + (t[i + 1] or 3) + (t[i - 1] or 7) end return s end
  local function put(t, a, b, c) for i = a, b, c do t[i] = -i end local s = 0 for i = 1, #t do s = s * 3 % 1000003 + t[i] end return s end
  local t = fill(1000)
  for r = 1, 5 do
    print(add(t, 1, 1000, 1), add(t, 1, 1000, 7), add(t, 1000, 1, -1), add(t, 1000, 1, -13), add(t, 3, 999, 2))
    print(up(t, 2, 999), up(t, 1, 1000), up(t, -5, 1005))
  end
  -- Then some that go past either end.
  for r = 1, 80 do
    local s = add(t, 1, 1000 + r, 1) + add(t, 1 - r, 1000, 1) + add(t, 1000 + r, -r, -3) + add(t, 1, 1000 + r, r)
    if r % 20 == 0 then print(r, s) end
  end
  for r = 1, 70 do local s = put(fill(500), 1, 500, r % 9 + 1) if r % 14 == 0 then print(s) end end
  -- Steps whose size in bytes does not fit, or fits by accident.
  local big = { 1 << 60, (1 << 60) + 1, -(1 << 60) + 1, math.maxinteger, math.mininteger, 1 << 32, 1 << 28 }
  local function far(t, a, b, c) local s, n = 0, 0 for i = a, b, c do s = s + (t[i] or 1) n = n + 1 if n > 200 then break end end return s, n end
  for r = 1, 60 do far(t, 1, 900, r) end
  for _, c in ipairs(big) do
    for r = 1, 70 do far(t, 1, math.maxinteger, c) far(t, 1, math.mininteger, c) end
    print(far(t, 1, math.maxinteger, c)) print(far(t, 1, math.mininteger, c))
    print(far(t, 1, math.maxinteger, 1)) print(far(t, 1000, math.mininteger, -1))
  end
  -- The list gets longer, shorter or a metatable while loops over it are hot.
  local m = setmetatable({}, { __index = function(_, k) return k * 2 end, __newindex = function(t, k, v) rawset(t, k, v + 1) end })
  local function append(t, n) for i = #t + 1, n do t[i] = i end return #t, t[n] end
  for r = 1, 5 do print(append({}, 300)) print(append({ x = 1 }, 300)) print(append(setmetatable({}, getmetatable(m)), 300)) end
  print(add(m, 1, 300, 1), add({}, 1, 300, 1))
  local s = 0
  for r = 1, 40 do local l = fill(100) for i = 1, 100 do s = s + l[i] if i == r * 3 then l[#l] = nil l[50] = nil end if not l[i + 1] then break end end end
  print(s)
  -- Rows that differ in length.
  local rows = {} for i = 1, 60 do rows[i] = fill(i) end
  local function tri(n) local s = 0 for i = 1, 60 do local r = rows[i] for j = 1, n or i do s = s + (r[j] or 0.5) end end return s end
  for r = 1, 4 do print(tri(), tri(30), tri(61)) end
end
do -- Doubling
  local x, y, z = 0.1, -0.0, 0 / 0
  for i = 1, 300 do x = 2.0 * x - x * 0.999 y = y * 2.0 z = 2.0 * z end
  print(x, y, 1 / y, z ~= z, 2.0 * math.huge)
end
do -- Functions made anew each time, and ones that only their captured variables tell apart
  local function run(k) local function sq(x) return x * x + k end local function sum(n) local s = 0 for i = 1, n do s = s + sq(i) end return s end return sum(100) + sum(150) end
  local s = 0 for k = 1, 60 do s = s + run(k) end print(s)
  local fs = {} for k = 1, 50 do fs[k] = function(x) return x + k end end
  local n = 0 for r = 1, 5 do for k = 1, 50 do local f = fs[k] for i = 1, 100 do n = n + f(i) end end end print(n)
end
do -- Lists that grow by one each round
  local function fill(n, v) local t = {} for i = 1, n do t[i] = v or i end return t end
  for r = 1, 4 do for _, n in ipairs { 0, 1, 2, 7, 60, 200, 5000 } do local t = fill(n) local u = fill(n, true) print(n, #t, t[n], t[n + 1], #u, u[n]) t[#t + 1] = "x" print(#t, t[#t], next({}, nil)) end end
  local function both(n) local t, u = {}, {} for i = 1, n do t[i] = i u[i] = t[i] * 2 end return #t + #u, u[n] end
  local function back(n) local t = {} for i = 1, n do t[i] = i if i > 1 then t[i - 1] = t[i] + t[i - 1] end end return #t, t[1], t[n] end
  local function len(n) local t, s = {}, 0 for i = 1, n do t[i] = i s = s + #t end return s end
  local function late(n) local t = { 1, 2, 3 } for i = 4, n do t[i] = t[i - 1] + t[i - 3] % 7 end return #t, t[n] end
  local function twice(n) local t = {} for i = 1, n do t[i] = 1 t[i] = i end return #t, t[n] end
  local function alias(n) local t = {} local u = t for i = 1, n do t[i] = i if u[i] ~= i then error("lost") end end return #u end
  local function wrong(n, k) local t = {} for i = 1, n do t[i ~= k and i or 1] = i end local c = 0 for _ in pairs(t) do c = c + 1 end return c, t[1], t[k + 1] end
  local function start(a, n) local t = {} for i = a, n do t[i] = i end local c = 0 for _ in pairs(t) do c = c + 1 end return c, t[n] end
  local function mixed(n) local t = {} for i = 1, n do if i % 3 == 0 then t[i] = i * 0.5 elseif i % 3 == 1 then t[i] = "s" .. i else t[i] = { i } end end return #t, t[n - n % 3], t[n - n % 3 - 2], t[n - n % 3 - 1][1] end
  local function while_(n) local t, i = {}, 0 while i < n do i = i + 1 t[i] = i end return #t, i end
  for r = 1, 6 do print(both(300)) print(back(300)) print(len(300)) print(late(300)) print(twice(300)) print(alias(300)) print(wrong(300, 250)) print(start(1, 90)) print(start(2, 90)) print(start(-3, 90)) print(mixed(300)) print(while_(300)) end
  -- Another table in the same loop, and one that is swapped for another
  local function swap(n) local t, a, b = {}, {}, {} for i = 1, n do if i == 150 then a = t t = {} for j = 1, i - 1 do t[j] = -j end end t[i] = i end return #t, #a, t[1], t[n] end
  for r = 1, 5 do print(swap(300)) end
  local m = setmetatable({}, { __newindex = function(t, k, v) rawset(t, k, v * 2) end })
  for i = 1, 300 do m[i] = i end print(#m, m[1], m[300])
  local e = {} print(pcall(function() for i = 1, 300 do e[i] = i if i == 222 then error("stop") end end end)) print(#e)
  local co = coroutine.wrap(function() local t = {} for i = 1, 300 do t[i] = i if i % 100 == 0 then coroutine.yield(#t) end end end) print(co(), co(), co())
end
do -- Constant steps other than 1
  local function fill(n) local t = {} for i = 1, n do t[i] = i * i end return t end
  local function down(t) local s = 0 for i = #t, 1, -1 do s = s * 3 % 1000003 + t[i] end return s end
  local function by3(t) local s = 0 for i = 1, #t, 3 do s = s * 3 % 1000003 + t[i] end return s end
  local function by7(t) local s = 0 for i = #t, 1, -7 do s = s * 3 % 1000003 + t[i] if s % 1000 == 999 then s = s + i end end return s end
  local function find(t, v) for i = #t, 1, -1 do if t[i] == v then return i end end end
  local function shift(t) for i = #t, 2, -1 do t[i] = t[i - 1] end return t[2], t[#t] end
  local function past(t) local n = 0 for i = #t, -5, -2 do if t[i] then n = n + i end end return n end
  local function count(t) local i, s = #t, 0 while i > 0 do s = s * 3 % 1000003 + t[i] i = i - 1 end return s, i end
  local function two(t) local i, s = #t, 0 while i > 1 do if t[i] - t[i - 1] > 500 then s = s + i end i = i - 2 end return s, i end
  local function until_(t, v) local i = #t repeat i = i - 1 until t[i] == v or not t[i] return i end
  local function up(t) local i, s = 1, 0 while t[i] do s = s + t[i] i = i + 3 end return s, i end
  for r = 1, 5 do print(count(fill(400))) print(two(fill(400))) print(until_(fill(400), 49), until_(fill(400), 5)) print(up(fill(400))) end
  for r = 1, 5 do local t = fill(400) print(down(t), by3(t), by7(t), find(t, 49), find(t, 9801), find(t, 5), shift(t)) print(past(t)) end
end
local s = 0
local function gen(n) return coroutine.wrap(function(a) for i = 1, n do a = coroutine.yield(i, a) end return "end" end) end
for r = 1, 50 do local g = gen(50) for i = 1, 50 do local x, y = g(i) s = s + x + (y or 0) end assert(g() == "end") end
-- Captured and to-be-closed variables on one side, the other or both
local function cap(both)
  local u, log = 0, {}
  local co = coroutine.wrap(function() local v = 0 local f = function() v = v + 1 u = u + v end local c <close> = setmetatable({}, { __close = function() log[#log + 1] = v end }) for i = 1, 60 do f() coroutine.yield(v) end end)
  if both then local d <close> = setmetatable({}, { __close = function() log[#log + 1] = "d" end }) local g = function() u = u + 1 end for i = 1, 60 do g() co() end else for i = 1, 60 do co() end end
  co() return u, #log, log[1], log[2]
end
for r = 1, 4 do print(cap(true)) print(cap(false)) end
local ring = {} for i = 1, 5 do ring[i] = coroutine.wrap(function(x) local k = 0 local h = i % 2 == 0 and function() k = k + x end while true do if h then h() end x = coroutine.yield(k + x) end end) end
for i = 1, 500 do s = s + ring[i % 5 + 1](i) end print(s)
local function nest(d, n) if d == 0 then return n end local c = coroutine.wrap(function() local t = 0 for i = 1, 3 do t = t + nest(d - 1, i) coroutine.yield(t) end end) return c() + c() + c() end
print(nest(5, 1)) collectgarbage() print(pcall(coroutine.wrap(function() local q <close> = setmetatable({}, { __close = function() print "closed" end }) coroutine.yield() error "x" end)))
do -- Arithmetic on list elements, on either side and more than once
  local a, b, z = {}, {}, {} for i = 1, 300 do a[i] = i * 0.37 - 20 b[i] = 50.25 - i * 0.11 z[i] = i end
  local function all(a, b)
    local s, p, q, r, t, u, v = 0.0, 0.0, 0.0, 1.0, 0.5, 0.0, 0.0
    for i = 1, 300 do
      s = s + a[i] * b[i] p = p + (a[i] - b[i]) q = q + b[i] / (a[i] + 1000.0) r = a[i] / 3.0 - r t = 2.0 - a[i] + t * 0.5
      u = u + a[i] * a[i] v = b[i] - v v = b[i] * 0.5 + v * 0.25 b[i] = b[i] + a[i] * 0.001 u = 7.5 / (a[i] * a[i] + 1.0) + u
    end
    return s, p, q, r, t, u, v
  end
  for i = 1, 5 do print(all(a, b)) end
  print(pcall(all, z, b)) a[200] = 3 print(all(a, b)) a[200] = "4" print(all(a, b)) a[200] = {} print(pcall(all, a, b))
  local m = {} for i = 1, 30 do m[i] = {} for j = 1, 30 do m[i][j] = (i - j) / 7 end end
  local function mul(m, n) local s = 0.0 for i = 1, 30 do for j = 1, 30 do local x = 0.0 for k = 1, 30 do x = x + m[i][k] * n[k][j] end s = s * 0.5 + x end end return s end
  for i = 1, 4 do print(mul(m, m)) end m[17][5] = 2 print(mul(m, m)) m[9][9] = nil print(pcall(mul, m, m))
end
do -- Bytes compared with a constant, and what is known when a comparison fails
  local s = ("hello, w\0rld\255 "):rep(40)
  local function count(s, x) local c = 0 for i = 1, #s do if s:byte(i) == 111 then c = c + 1 end end return c end
  local function find(s) for i = 1, #s do local b = s:byte(i) if b == 119 then return i, b end end end
  local function later(s) local t, last = 0, 0 for i = 1, #s do local b = s:byte(i) if b ~= 44 then t = t + 1 else last = last + b * i end end return t, last end
  local function ends(s) local n, z = 0, 0 for i = #s, 1, -1 do local b = s:byte(i) if b == 0 then z = z + i elseif b == 255 then n = n + b end end return n, z end
  local function big(s) local n = 0 for i = 1, #s do if s:byte(i) == 367 or s:byte(i) == -145 then n = n + 1 end end return n end
  local function known(t) local r = {} for i = 1, #t do local v = t[i] if v == 7 then r[#r + 1] = v end if v == 1 << 40 then r[#r + 1] = v + 1 end end return table.concat(r, " ") end
  local t = {} for i = 1, 400 do t[i] = i % 90 == 0 and 7 or i % 133 == 0 and 1 << 40 or i + 1000 end
  for r = 1, 5 do print(count(s), find(s), find("no such letter here"), later(s)) print(ends(s)) print(big(s), known(t)) end
end
do -- Lists and strings that change places from round to round
  local long, short = {}, {} for i = 1, 400 do long[i] = i end for i = 1, 200 do short[i] = -i end
  local function swap(a, b, n) local s = 0 for i = 1, n do s = s + (a[i] or 1000) a, b = b, a end return s end
  for i = 1, 6 do print(swap(long, short, 190), swap(long, short, 400), swap(short, long, 400)) end
  local function text(a, b, n) local s = 0 for i = 1, n do s = s + (a:byte(i) or 1000) a, b = b, a end return s end
  local x, y = ("abcdefg"):rep(60), ("xyz"):rep(70)
  for i = 1, 6 do print(text(x, y, 200), text(x, y, 420), text(y, x, 420)) end
  local function one(s, from, to, step) local c = 0 for i = from, to, step do local b = s:byte(i) if b then c = c * 3 % 1000003 + b else c = c + 7 end end return c end
  for i = 1, 6 do print(one(x, 1, 420, 1), one(x, 1, 421, 1), one(x, 420, 1, -1), one(x, 420, -3, -1), one(x, 1, 600, 3), one(x, 2, 420, 7), one("ab", 1, 300, 1), one(x, -5, 300, 1)) end
  local function near(s, n) local c = 0 for i = 2, n do if s:byte(i - 1) == s:byte(i + 1) then c = c + 1 end end return c end
  for i = 1, 6 do print(near(x, 419), pcall(near, y, 300), near("aaaa" .. x, 200)) end
  local function grow(s, n) local c = 0 for i = 1, n do c = c + (s:byte(i) or 500) if i % 100 == 0 then s = s:sub(1, 150) end end return c end
  for i = 1, 6 do print(grow(x, 300), grow(x, 99), pcall(grow, x, 1 << 9)) end
end
do -- A list that takes another's place is not as long
  local long, few = {}, {} for i = 1, 1024 do long[i] = 1 end
  for k = 1, 40 do local t = {} for i = 1, 16 do t[i] = 100 end few[k] = t end
  local function swap(a, b, n) local s = 0 for i = 1, n do local v = a[i] if v then s = s + v end a, b = b, a end return s end
  local r = {} for k = 1, 40 do swap(long, long, 200) r[k] = swap(long, few[k], 1000) end
  print(table.concat(r, " "))
  local function once(a, b, n) local s = 0 for i = 1, n do local v = a[i] if v then s = s + v end a = b end return s end
  for k = 1, 40 do once(long, long, 200) r[k] = once(long, few[k], 1000) end
  print(table.concat(r, " "))
end
do -- Two strings that swap, with each read in only some of the rounds
  local a, b = ("abcdefgh"):rep(20), ("ABCDEFGH"):rep(5)
  local function f(s, t, n) local x = 0 for i = 1, n do s, t = t, s x = x * 2 % 1000003 + (s:byte(i) or 2) x = x - (t:byte(i + 1) or 3) end return x end
  f(a, a, 120) for n = 30, 130, 10 do print(f(a, b, n), f(b, a, n)) end
end
do -- Variables of different types that change places, with nothing else after them
  local function f(n, m, k) for i = 1, 200 do for k2 = 1, 3 do n, m, k = m, k, n do local a, b = 1, -2 while a > 1 and a < 90 do a = a + b end n = n + a end end if n ~= n or n > 1e9 or n < -1e9 then n = 1 end if m ~= m or m > 1e9 or m < -1e9 then m = 1 end end return n, m, k end
  print(f(0, 1, 2)) print(f(1.5, 2, 2)) print(f(0, 1, 2)) print(pcall(f, 1, "2", 3))
end
do -- Loops first seen on a round that goes the way few others do
  local p, q = {}, {} for i = 1, 3000 do p[i] = i < 70 or i % 50 == 0 q[i] = i < 70 and i or i % 7 == 0 and i * 0.5 or -i end
  local function count(p) local c, d = 0, 0 for i = 1, #p do if p[i] then c = c + i else d = d + 1 end end return c, d end
  local function signs(q) local a, b, c = 0, 0, 0 for i = 1, #q do local v = q[i] if v > 0 then a = a + v elseif v < -2000 then b = b + 1 else c = c - v end end return a, b, c end
  local function first(p, from) for i = from, #p do if p[i] then return i end end end
  local function walk(q) local n, s = 1, 0 while n <= #q do if q[n] > 0 then n = n + 1 s = s + 1 else n = n + 2 end end return n, s end
  local function both(p, q) local s = 0 for r = 1, 40 do for i = r, r + 60 do if p[i] and q[i] > 0 then s = s + 1 elseif not p[i] then s = s + 0.5 end end end return s end
  for r = 1, 6 do print(count(p)) print(signs(q)) print(first(p, 71), first(p, 2999), first({}, 1)) print(walk(q)) print(both(p, q)) end
  for i = 1, 3000 do p[i] = not p[i] end for r = 1, 6 do print(count(p)) print(both(p, q)) end p[1500] = nil print(count(p))
end
-- Coroutines that switch often and then have to leave the machine code, with captured and to-be-closed variables, inside
-- one another, with an error, a collection or a hook in between.
do
  local closed, sum = 0, 0
  local function gen(n, how)
    return coroutine.wrap(function()
      local kept = {}
      local inner = coroutine.wrap(function() for i = 1, 1 << 30 do coroutine.yield(i) end end)
      for i = 1, n do
        local x <close> = i % 97 == 0 and setmetatable({}, { __close = function() closed = closed + 1 end }) or nil
        local y = i
        if i % 50 == 0 then kept[#kept + 1] = function() y = y + 1; return y end end
        coroutine.yield(y + inner())
        if i % 301 == 0 then
          if how == 1 then collectgarbage() elseif how == 2 then collectgarbage("step") else debug.sethook(function() end, "c"); debug.sethook() end
        end
      end
      for _, f in ipairs(kept) do sum = sum + f() end
      error("end " .. how, 0)
    end)
  end
  for how = 1, 3 do
    local g, all = gen(2000, how), 0
    for i = 1, 2000 do all = all + g() end
    local ok, e = pcall(g)
    print(how, all, sum, closed, ok, e)
  end
end

-- A loop that stores objects and starts while the collector marks goes on in the function's own code, with what it has
-- worked out by then: here nothing yet of `y`.
do
  local function always(p) return 1.5 // -(3 / 1) end
  local function run(a, b)
    local y, t = b, {1, 2.5, 3}
    for i = 1.0, 20.0, 0.25 do
      y = (1.5 * 0)
      if always(a) > 0 then y = 3 end
      t.sin = b
    end
    return y
  end
  for i = 1, 3000 do local y = run(0, {}) assert(y == 0, y) end
end

-- The same place in many lists, some of which end before it.
do
  local points = {}
  for i = 1, 200 do points[i] = { i, i * 2, i * 0.5 } end
  local function sum()
    local s = 0
    for i = 1, 200 do s = s + points[i][1] + (points[i][3] or 100) end
    return s
  end
  local all = 0
  for _ = 1, 300 do all = all + sum() end
  print("constant places", all)
  points[150] = { 7 }; points[77] = { 1, 2, nil }; points[34] = {}; points[34][3] = 9; points[34][1] = 1
  all = 0
  for _ = 1, 300 do all = all + sum() end
  print("some lists too short", all)
  points[90] = {}
  print("one is empty", (pcall(sum)))
end

do
  -- Floors of quotients, signs and limits, as integers beyond what floats hold exactly.
  local out = {}
  local function run(from, to, step, n)
    local s, t = 0, 0
    for i = from, to, step do
      s = (s * 31 + math.floor(i / 3) + i // 3 + math.floor(i / 7) + math.floor(i / 8) + math.floor(i / 1) + math.floor(i / 2147483647)) % 1000003
      t = t + math.abs(-i) % 11 + math.max(i, 5) % 13 + math.min(i, -5) % 17 + math.max(5, i) % 3
    end
    out[#out + 1] = s .. " " .. t
  end
  run(-300, 300, 1) run(2^31 - 200 | 0, (2^31 | 0) + 200, 1) run((2^53 | 0) - 300, (2^53 | 0) + 300, 1) run(-(2^53 | 0) - 300, -(2^53 | 0) + 300, 1)
  run((2^62 | 0) - 300, (2^62 | 0) + 300, 1) run(math.maxinteger - 300, math.maxinteger - 1, 1) run(math.mininteger, math.mininteger + 300, 1)
  local x, y = 0.0, 0.0
  for i = 1, 500 do x = math.abs(-x) - i / 7; y = -y + x; if i % 90 == 0 then out[#out + 1] = string.format("%.17g %.17g", x, y) end end
  local z = -0.0 for i = 1, 200 do z = -z if i % 50 == 1 then out[#out + 1] = tostring(1 / z) .. tostring(1 / math.abs(z)) end end
  local h = 0 for i = 1, 400 do local j = i while j > 1 do local p = math.floor(j / 2) h = h + p j = p end end out[#out + 1] = h
  local m, a = math.mininteger, 0 for i = 1, 300 do a = a ~ math.abs(m + i // 299) ~ -(m + i // 150) end out[#out + 1] = a
  print(table.concat(out, "\n"))
end

-- Coroutines that take turns, are nested, and are resumed after collections.
do
  local function gen(n) return coroutine.wrap(function() for i = 1, n do coroutine.yield(i) end return -1 end) end
  local s = 0
  for r = 1, 300 do local a, b, c = gen(50), gen(70), gen(20)
    for i = 1, 60 do if i <= 51 then s = s + a() end if i <= 60 then s = s + b() end if i % 4 == 0 then s = s + (i <= 80 and c() or 0) end end end
  print(s)
  local function walk(d) return coroutine.wrap(function() if d > 0 then for x in walk(d - 1) do coroutine.yield(x) end coroutine.yield(d) for x in walk(d - 1) do coroutine.yield(x) end end end) end
  local t = 0 for k = 1, 40 do for x in walk(6) do t = t * 7 % 1000003 + x end end print(t)
  local co = coroutine.create(function(a, b) while true do local function deep(n) if n == 0 then a, b = coroutine.yield(a + b, a - b) else deep(n - 1) end end deep(a % 9) end end)
  local u = 0 for i = 1, 3000 do local ok, x, y = coroutine.resume(co, i, i // 3) u = (u * 3 + x - y) % 1000003 if i % 500 == 0 then collectgarbage() end end print(u)
end

-- Rows of a table that are too short, of another type or with a metatable in the middle of a loop.
do
  local rows = {}
  for i = 1, 200 do local r = {} for j = 1, 8 do r[j] = i * j + 0.5 end rows[i] = r end
  local function sum(j) local s = 0 for i = 1, #rows do local v = rows[i][j] if v then s = s + v end end return s end
  for j = 1, 9 do print(sum(j)) end
  for i = 50, 200, 50 do rows[i] = setmetatable({ 1 }, { __index = function(t, k) return #t * k + i end }) end
  for j = 1, 9 do print(sum(j)) end
  for i = 30, 200, 7 do rows[i][3] = i end
  for j = 1, 9 do print(sum(j)) end
  rows[120] = "text"
  for j = 1, 3 do print(sum(j)) end
  rows[121] = 5
  print(pcall(sum, 2))
end

-- Coroutines between whose switches a hook is set, the stack grows, others are made and the collector runs.
do
  local seen = 0
  local function count(co) debug.sethook(co, function() seen = seen + 1 end, "", 1) end
  local function deep(n) if n == 0 then return coroutine.yield(1) end return 1 + deep(n - 1) end
  local s, extra = 0, {}
  local co = coroutine.create(function() for i = 1, 4000 do s = s + (i % 500 == 0 and deep(i // 20) or coroutine.yield(i)) end return "done" end)
  local other = coroutine.wrap(function() while true do coroutine.yield(select("#", table.unpack({}, 1, 150))) end end)
  local ok, v = coroutine.resume(co)
  for i = 1, 6000 do
    if coroutine.status(co) == "dead" then break end
    if i % 7 == 0 then s = s + other() end
    if i == 1500 then count(co) elseif i == 1503 then debug.sethook(co) end
    if i % 400 == 0 then extra[#extra + 1] = coroutine.wrap(function(...) local t = { ... } while true do t[1] = t[1] + coroutine.yield(t[1]) end end) extra[#extra](i) end
    if i % 900 == 0 then collectgarbage() end
    for k = 1, #extra do s = s + extra[k](1) end
    ok, v = coroutine.resume(co, i)
  end
  print(ok, v, s, seen > 0, coroutine.status(co))
end

-- Whole-number keys that move from the hash part to the array part leave their old place behind.
do
  local function count(t) local c = 0 for _ in pairs(t) do c = c + 1 end return c end
  local function slow(t) local c, k = 0, next(t) while k ~= nil do c = c + 1 k = next(t, k) end return c end
  for i = 1, 300 do
    local a, b = {}, {}
    for _, k in ipairs { 13, 10, 11, 4, 7 } do a[k] = k end
    for _, k in ipairs { 2, 3, 6, 1 } do b[k] = k end
    assert(count(a) == 5 and slow(a) == 5) assert(count(b) == 4 and slow(b) == 4)
  end
  local seed = 1
  local function r(n) seed = (seed * 16807) % 2147483647 return seed % n + 1 end
  for i = 1, 20000 do
    local t = {}
    for _ = 1, r(8) do local v = r(3) t[r(15)] = v == 1 and .5 or v == 2 and 1 or nil end
    assert(count(t) == slow(t))
  end
end

-- Elements that are not there, until they are.
do
  local function count(n, step, first)
    local t, none, sum = { [first] = first }, 0, 0
    for i = 1, n do
      local v = t[i]
      if v then sum = sum + v else none = none + 1 end
      if i % step == 0 then t[i + step] = i t[i] = nil end
      if t[-i] or t[i * 1000003] then sum = sum + 1000 end
      if i == n // 2 then t[-n] = 5 t[n - 1] = 7 end
    end
    return none, sum, #t >= 0
  end
  for _, s in ipairs { 1, 2, 3, 7, 50 } do print(count(400, s, 1)) print(count(400, s, 0)) print(count(400, s, 900)) end
  local t = {}
  local s = 0
  for i = 1, 300 do s = s + (t[i] or 0.5) t[i] = i s = s + (t[i] or 1000) + (t[i + 1] or 0.25) end
  print(s)
  t = setmetatable({}, { __index = function(_, k) return k end })
  for i = 1, 300 do s = s + t[i] end
  print(s)
  local u, meta = {}, { __index = function(_, k) return k end }
  for i = 1, 300 do s = s + (u[i] or 0) if i == 200 then setmetatable(u, meta) end end
  print(s)
end

-- Powers, also with an exponent that becomes 2.
do
  local s = 0
  for i = 1, 400 do s = s + i ^ (i % 5) - (i / 3) ^ 2 + 2 ^ -i + (i % 7) ^ 0.5 end
  print(string.format("%.17g", s))
  local e, x = 1.5, 0
  for i = 1, 400 do x = x + 1.1 ^ e if i == 200 then e = 2 elseif i == 300 then e = 0 / 0 elseif i == 350 then e, x = 3, 0 end end
  print(string.format("%.17g", x))
end

-- `for` with limits and steps of the other kind of number.
do
  local function f(a, b, c) local n, l = 0, 0 for i = a, b, c do n = n + 1 l = l + i end return n, l end
  for _, x in ipairs { { 1, 4.7, 1 }, { 1, -0.5, 1 }, { 5, 1.2, -1 }, { 1, 2, 0.25 }, { 1.5, 4, 1 }, { 1, 1e300, 1 << 61 }, { 3, -math.huge, -(1 << 61) }, { 1, 0 / 0, 1 }, { -3, -1.5, 1 }, { 3, 1.5, -1 } } do
    local s, m = 0, 0
    for i = 1, 150 do local n, l = f(x[1], x[2], x[3]) s = s + n m = m + l end
    print(s, m)
  end
  local n, s = 6.9, 0
  for i = 1, 200 do for j = i % 3, n do s = s + j end if i == 100 then n = 3 elseif i == 150 then n = 0 / 0 end end
  print(s)
end

-- `assert`, `and`/`or`, and closing values and closures around loops.
do
  local s = 0
  for i = 1, 300 do
    local a, b, c = assert(i, "no", 3)
    local d = i % 3 == 0 and a or i % 5 == 0 and b or nil
    s = s + (d == "no" and 10 or d or 1) + c + select("#", assert(a, b, c, nil))
  end
  print(s, pcall(function() for i = 1, 300 do assert(i < 250, i) end end))
  local function total(t) local n = 0 for _, v in ipairs(t) do if v < 0 then break end n = n + v end return n end
  for i = 1, 300 do s = s + total({ 1, 2, i, i % 7 - 3, 5 }) end
  print(s)
  local closed = 0
  local function each(t, close) return next, t, nil, close and setmetatable({}, { __close = function() closed = closed + 1 end }) or nil end
  local function sum(t, close) local n = 0 for _, v in each(t, close) do if v == 3 then break end n = n + v end return n end
  for i = 1, 600 do s = s + sum({ 1, 2, 3 }, i > 300 and i % 2 == 0) end
  print(s, closed)
  local fs = {}
  for i = 1, 300 do local j = i while true do j = j + 1 if j % 10 == 0 then local k = j if i % 50 == 0 then fs[#fs + 1] = function() k = k + 1 return k end end break end end end
  for _, f in ipairs(fs) do s = s + f() + f() end
  print(s, #fs)
end

-- Several bytes at once, calls in calls and whole floats as keys.
do
  local byte, floor, sqrt, abs, max = string.byte, math.floor, math.sqrt, math.abs, math.max
  local text = ("abcdefghijklmnopqrstuvwxyz"):rep(20)
  local function four(s, i, j) local a, b, c, d = byte(s, i, j) return a, b, c, d end
  local s = 0
  for i = 1, #text - 3 do local a, b, c, d = byte(text, i, i + 3) s = s + a - b * 2 + c * 3 - d end
  for i = 1, 600 do local a, b, c, d = four(text, i, i + 3) s = s + (a or 1) + (b or 2) + (c or 3) + (d or 4) end
  for i = -300, 10 do local a, b, c, d = four(text, i, i + i % 5) s = s + (a or 1) + (b or 2) + (c or 3) + (d or 4) end
  print(s)
  local function f(x) return max(abs(x), floor(sqrt(abs(x)))) + floor(sqrt(x * x)) end
  local function g(x) return floor(sqrt(x)) end
  local function h(x) return x, floor(sqrt(x)) end
  for i = 1, 500 do s = s + f(i) + g(i) + select(2, h(i)) + select("#", h(i)) end
  print(s, pcall(g, "x"))
  local two = function(x) return x, x end
  for i = 1, 400 do if i == 300 then sqrt = two floor = select end s = s + (i < 300 and g(i) or select("#", floor(2, sqrt(i)))) end
  print(s)
  local t = {}
  for i = 1, 200 do t[i * 1.0] = i t[i / 2] = i end
  for i = 1, 400 do s = s + (t[i / 2] or 0.25) + (t[i * 1.0] or 0.5) end
  t[2 ^ 53] = 1 for i = 1, 200 do s = s + (t[i / (i % 9)] or 1) + (t[2 ^ 53] or 7) + (t[-i / 1] or 3) end
  print(s, #t)
end

-- `pairs` and `ipairs` in compiled functions.
do
  local M = { __index = function(t, i) if i <= 8 then return i * 100 end end }
  local function a(t) local s = 0 for i, v in ipairs(t) do s = s + i * v end return s end
  local function b(t) local s = 0 for k, v in pairs(t) do s = s + v end return s end
  local function c(t) return (ipairs(t)) == (ipairs(M)), select("#", pairs(t)) end
  local function d(t) local f, x, y, z = ipairs(t) local g, u, v, w = pairs(t) return x == t, y, z, u == t, v, w end
  local s, list = 0, {}
  for i = 1, 600 do
    if i < 6 then list[i] = i elseif i == 400 then setmetatable(list, M) elseif i == 500 then setmetatable(list, nil) end
    s = s + a(list) + b(list) + (c(list) and 1 or 0)
  end
  print(s, d(list))
  print(pcall(a, nil), pcall(b, 5))
  for i = 1, 300 do s = s + a({ i, i + 1 }) + b({ x = i, i }) + a({}) + b({}) end
  print(s)
end

-- Iterators written in Lua, `assert`, ends of lists, and variables of another coroutine.
do
  local function range(n) return function(n, i) if i < n then return i + 1, i * 2 end end, n, 0 end
  local function points(w, h)
    local x, y = -1, 0
    return function() x = x + 1 if x == w then x, y = 0, y + 1 end if y < h then return x, y, x * y end end
  end
  local function a(n) local s = 0 for i, v, none in range(n) do s = s + i * v if none then s = s + 1e9 end end return s end
  local function b(w, h) local s = 0 for x, y, z in points(w, h) do s = s + x * 3 + y + z end return s end
  local s = 0
  for i = 1, 200 do s = s + a(i % 7) + b(i % 5 + 1, i % 3) end
  print(s, a(1000), b(40, 30))
  for i, v in range(500) do s = s + v end
  for x, y, z in points(30, 20) do s = s + x * 3 + y + z if x == 5 and y == 19 then break end end
  print(s)
  local function bad(n) for i in function(_, i) i = i and i + 1 or 1 if i == 300 then error("stop " .. i, 0) end return i end do s = s + i end end
  print(pcall(bad), s)
  local function check(x, m) assert(x, m) local v = assert(x) local p, q = assert(x, m) return v, p, q end
  for i = 1, 300 do local v, p, q = check(i, "m") s = s + v + p + #q end
  print(s, pcall(check, nil, "no"), pcall(check, false), select("#", check(1)))
  local list, M = { 1, 2, 3, 4 }, { __index = function(_, i) if i < 9 then return i end end }
  local function each(t) local n = 0 for i, v in ipairs(t) do n = n + v end return n end
  for i = 1, 300 do s = s + each(list) + each({ 1, nil, 3 }) + each({ i, x = 2 }) end
  local far = setmetatable({ 1, 2, 3, 4 }, M)
  print(s, each(far), each(setmetatable({}, M)), each({ 1, [2] = 2, [3] = 3, y = 1 }))
  local count, seen, text = 0, {}, "a"
  local function work(n) for i = 1, n do count = count + i seen = { i, seen[1] } text = "t" .. i if i % 50 == 0 then coroutine.yield(count) end end return -1 end
  local co = {}
  for i = 1, 4 do co[i] = coroutine.create(function() local mine = i work(200) return function() mine = mine + 1 return mine end end) end
  for round = 1, 5 do for i = 1, 4 do local _, v = coroutine.resume(co[i], 200) if type(v) == "function" then for _ = 1, 100 do v() end s = s + v() else s = s + (v or 0) end end end
  print(s, count, seen[1], seen[2], text)
  collectgarbage()
  local function owner() local v, t = 0, {} local function set() v = v + 1 t = { v } return v, t[1] end coroutine.yield(set) for i = 1, 500 do v = v + 1 t = { v } end coroutine.yield(v, t[1]) end
  local c = coroutine.create(owner) local _, set = coroutine.resume(c)
  for i = 1, 500 do set() if i % 100 == 0 then collectgarbage() end end
  print(set()) print(coroutine.resume(c)) print(set())
end
-- Functions that are made anew for each loop, left in the middle, with much garbage: the first one is long gone.
do
  local function range(n) return function(n, i) if i < n then local t = { i } if i % 37 == 0 then t[1] = t[1] .. "" end return i + 1, t[1] * 2 end end, n, 0 end
  local function twice(x) return x * 2 end
  local s, keep = 0, {}
  for r = 1, 400 do
    for i, d in range(60) do s = s + d if i % 13 == 0 then keep[i] = { tostring(i) } end end
    local f = function(x) if x % 41 == 0 then x = x .. "" end return x + 1 end
    for i = 1, 60 do s = s + f(i) end
    if r % 20 == 0 then collectgarbage() end
    local other = { math.floor, print, function() return r end, twice }
    keep[r % 7] = other
  end
  print(s)
end
do -- lookups and stores with keys that change
  local names = {}
  for i = 1, 40 do names[i] = "k" .. i % 13 end
  local count = {}
  for r = 1, 40 do for i = 1, #names do local k = names[i] count[k] = (count[k] or 0) + 1 end end
  local t = {}
  for k, v in pairs(count) do t[#t + 1] = k .. "=" .. v end
  table.sort(t) print(table.concat(t, " "))
  -- a constant key and a changing one can be the same place
  local c, s = { a = 1, b = 2, c = 3 }, 0
  local ks = { "a", "b", "c", "b" }
  for i = 1, 400 do local k = ks[i % 4 + 1] c[k] = c[k] + 1 s = s + c.a c.b = c.b + 2 s = s + c[k] end
  print(s, c.a, c.b, c.c)
  -- two changing keys that are sometimes the same
  local p, q = 0, 0
  for i = 1, 400 do local x, y = ks[i % 4 + 1], ks[i % 3 + 1] c[x] = i p = p + c[y] c[y] = c[x] + 1 q = q + c[x] end
  print(p, q, c.a, c.b, c.c)
  -- tables and functions as keys, values of several types, missing ones
  local o = {}
  for i = 1, 6 do o[i] = i % 2 == 0 and {} or function() return i end end
  local w = { [o[1]] = 1, [o[2]] = 2.5, [o[3]] = "x", [o[4]] = false }
  local n = { 0, 0, 0, 0, 0 }
  for i = 1, 600 do
    local v = w[o[i % 6 + 1]]
    if v == nil then n[1] = n[1] + 1 elseif not v then n[2] = n[2] + 1 elseif v == "x" then n[3] = n[3] + 1 else n[4] = n[4] + v end
    if i % 50 == 0 then w[o[i % 6 + 1]] = i end
    if i % 170 == 0 then w[o[1]] = nil end
  end
  print(table.concat(n, " "))
  -- through a metatable, and __newindex for new keys only
  local log = 0
  local m = setmetatable({ a = 1 }, { __index = { b = 5, c = 7 }, __newindex = function(t, k, v) log = log + 1 if log > 20 then rawset(t, k, v) end end })
  local z = 0
  for i = 1, 300 do local k = ks[i % 4 + 1] z = z + m[k] m[k] = i end
  print(z, log, m.a, m.b, m.c)
  -- keys removed and tables that grow between
  local g, u = {}, 0
  for i = 1, 2000 do local k = names[i % 40 + 1] if g[k] then u = u + g[k] end g[k] = i if i % 97 == 0 then g[k] = nil end if i % 300 == 0 then g["n" .. i] = i end end
  print(u, g.k1, g.k5, g.n600)
end
do -- parts of strings as keys, values and in comparisons
  local text = ("the cat sat on the mat; the dog >ate< the cat's hat, "):rep(30)
  for n = 1, 11, 2 do
    local seen, first, last, kinds = {}, {}, {}, 0
    for i = 1, #text - n + 1 do
      local s = text:sub(i, i + n - 1)
      if not seen[s] then kinds = kinds + 1 end
      seen[s] = (seen[s] or 0) + 1
      first[i % 7 + 1] = s
      last.one = s
    end
    local sum = 0
    for k, v in pairs(seen) do sum = sum + v * #k end
    print(n, kinds, sum, table.concat(first, "|"), last.one, seen["the cat"], seen["t"], seen["the"])
  end
  local a, b, c, d = 0, 0, 0, 0
  for i = 1, #text do
    local s, two = text:sub(i, i), text:sub(i, i + 1)
    if s == ">" then a = a + 1 elseif s == "<" then b = b + 1 end
    if two == "th" then c = c + 1 end
    if s == two then d = d + 1 end
  end
  print(a, b, c, d)
  -- new ones all the time, with collections in between
  local all, t = 0, setmetatable({}, { __mode = "k" })
  for r = 1, 60 do
    local x = text .. r
    for i = #x - 6, #x do local s = x:sub(i, #x) t[s] = (t[s] or 0) + 1 all = all + t[s] end
    if r % 20 == 0 then collectgarbage() end
  end
  print(all)
end
do -- ways through a loop that begin inside functions which it calls, some of them recursive
  local function vec(a, b) return { a, b } end
  local function dot(a, b) return a[1] * b[1] + a[2] * b[2] end
  local function pick(a, i) if i % 3 == 0 then return a[1] elseif i % 3 == 1 then return a[2] - 0.5 end return dot(a, a) end
  local ball, list = {}, {}
  ball.__index, list.__index = ball, list
  function ball:hit(x) if x > self.r then return 0 end return self.r - x end
  function list:hit(x) local s = 0 for _, c in ipairs(self) do if x > 90 and s > 5 then return -s end s = s + c:hit(x + 1) end return s end
  local function make(n) local t = setmetatable({}, list) for i = 1, 4 do t[i] = n == 0 and setmetatable({ r = i * 20 }, ball) or make(n - 1) end return t end
  local tree, s, z = make(2), 0, 0
  local v = { vec(1, 2), vec(0.5, 3), vec(2, 0.25), vec(7, 7) }
  for i = 1, 900 do z = z + pick(v[i % 4 + 1], i) s = s + tree:hit(i % 100) if i == 500 then v[2][1] = 4 end end
  print(s, string.format("%.6g", z))
  -- numbers that are whole at some times, and what else turns up there
  local p, sum, odd = {}, 0, 0
  for i = 1, 8 do p[i] = { x = i % 2 == 0 and i or i + 0.5, n = i } end
  for r = 1, 300 do for i = 1, 8 do local q = p[i] sum = sum + q.x * 0.5 if r % 40 == 0 then q.x = i == r / 40 and "3" or q.x + 1 end end end
  for i = 1, 8 do if type(p[i].x) == "string" then odd = odd + 1 end end
  print(string.format("%.8g", sum), odd)
  -- an inner loop that ends early at first
  local n = 0
  for y = 1, 200 do for x = 1, 40 do for i = 1, 30 do n = n + 1 if y < 60 and i > x % 2 then break end end end end
  print(n)
end
-- Leaving a loop inside a function that it called, now and then: on in that function's own code.
do
    local out = {}
    local function log(x) out[#out + 1] = tostring(x):gsub("[^%s:]*:%d+: ?", "") end
    local mt = {}
    mt.__index = function(t, k) if k % 97 == 0 then return -k end return k + t.x end
    mt.__add = function(a, b) if b % 101 == 0 then return a.x end return a.x + b end
    mt.__lt = function(a, b) if b.x % 89 == 0 then return true end return a.x < b.x end
    mt.__le = function(a, b) if b.x % 83 == 0 then return false end return a.x <= b.x end
    mt.__eq = function(a, b) if b.x % 79 == 0 then return true end return a.x == b.x end
    mt.__call = function(self, a, b) if a % 73 == 0 then return b, a end return a, b end
    mt.__newindex = function(t, k, v) if k % 71 == 0 then t.x = v % 5 end end
    local o, p = setmetatable({ x = 5 }, mt), setmetatable({ x = 0 }, mt)
    local s, n = 0, 0
    for i = 1, 3000 do
        s = s + o[i] + (o + i)
        p.x = i % 10 + (i % 5) * 89
        if o < p then n = n + 1 end
        if o <= p then n = n + 2 end
        if not (o == p) then n = n + 4 end
        local a, b, c = o(i, 1)
        s = s + a * 2 + b + (c == nil and 1 or 0)
        o[-i] = i
    end
    log(s) log(n) log(o.x)

    local function inner(i, ...) if i % 61 == 0 then return select("#", ...), ... end return i end
    local function tail(i, a, b) if i % 59 == 0 then a = a + b end return inner(i, a, b) end
    local function outer(i) local x, y, z = tail(i, 1.5, i) if i % 53 == 0 then return z, y end return x, y, z end
    s = 0
    for i = 1, 4000 do local x, y, z = outer(i) s = s + (x or 1) + (y or 2) * 2 + (z or 3) * 3 end
    log(s)

    local function many(i) if i % 67 == 0 then return i, i, i end return i end
    n = 0
    for i = 1, 3000 do local t = { many(i) } n = n + #t end
    log(n)

    -- Errors and what a traceback shows from there.
    local function bad(i) if i % 700 == 699 then error("at " .. i) end return i end
    local function mid(i) local v = bad(i) return v + 1 end
    local function run(from) local q = 0 for i = from, 3000 do q = q + mid(i) end return q end
    for from = 1, 2101, 700 do
        log(select(2, pcall(run, from)))
        local _, tb = xpcall(run, function(m) return m .. debug.traceback("", 2):gsub("^%s*stack traceback:", ""):match("^[^\n]*\n[^\n]*\n[^\n]*\n") end, from)
        log(tb:gsub("[^%s:]*:%d+: ?", ""):match("^[^\n]*\n%s*%S+ %S+ %S+"))
    end

    -- A deeper stack than there is room for, and collections in between.
    local function deep(i, k) if k == 0 then return { i } end local t = deep(i, k - 1) return t end
    local function go(i) if i % 500 == 0 then return deep(i, 3000)[1] end return i end
    s = 0
    for i = 1, 2500 do s = s + go(i) end
    log(s)
    local function over(k) return 1 + over(k + 1) end
    local function maybe(i) if i == 900 then return over(1) end return i end
    local ok, e = pcall(function() for i = 1, 1000 do s = s + maybe(i) end end)
    log(ok) log(e:match("stack overflow"))

    -- In a coroutine, which waits in the middle of such a function.
    local function w(i) if i % 43 == 0 then return coroutine.yield(i) end return i end
    local co = coroutine.wrap(function() local q = 0 for i = 1, 3000 do q = q + w(i) end return "end", q end)
    n = 0
    while true do local v, q = co(2) if v == "end" then log(q) break end n = n + v end
    log(n)
    print("framed", table.concat(out, " "))
end
-- NaN that turns up while a loop runs is still not equal to itself.
do
    local function bad(n, d)
        local a, b, c, e = 0, 0, 0, 0
        for i = 1, n do
            local x = (d - i) - i
            if x ~= x then a = a + 1 end
            if x == x then b = b + 1 end
            if not (x <= x) then c = c + 1 end
            if x >= x then e = e + 1 end
            d = d * 1e10
            if i % 60 == 0 then d = d - d end
        end
        return a .. " " .. b .. " " .. c .. " " .. e
    end
    local function isnan(x) return x ~= x end
    local function same(x) if x == x then return x end return "none" end
    local function calls(n, d)
        local k, m = 0, 0
        for i = 1, n do
            local t = { d - i }
            if isnan(t[1]) then k = k + 1 end
            if same(t[1]) == "none" then m = m + 1 end
            d = d * 1e10
            if i % 60 == 0 then d = d - d end
        end
        return k .. " " .. m
    end
    print("nan", bad(300, 3), bad(300, 2 ^ 53), bad(50, 1), calls(300, 3), calls(300, 5))
end

-- Text used as numbers in loops, whole ones and decimals, and some that are not so simple.
do
    local function show(x) return x == nil and "nil" or type(x) == "number" and string.format("%.17g", x) or tostring(x) end
    local kinds = {
        { "1", "22", "-333", " 4444 ", "\t+5\n", "000123", "123456789012345", "-0" },
        { "1.5", ".25", "-3.", "+0.1", " 2.675 ", "123456.789012345", "-0.0", "00.10", "9.999999999999" },
        { "7", "1.25", "0x10", "1e3", "12345678901234567890", "9007199254740993", "-1e-3", "3.14159265358979312" },
    }
    for which, list in ipairs(kinds) do
        local a, b, c, d, e = 0, 0, 0, 0, 0
        for i = 1, 600 do
            local s = list[i % #list + 1]
            a = a + s
            b = b + s * 2 - s / 4
            c = c + tonumber(s)
            d = d + (3 - s) * s
            local part = ("[" .. s .. "]"):sub(2, -2)
            e = e + part + tonumber(part)
        end
        print("texts", which, show(a), show(b), show(c), show(d), show(e))
    end
    -- One that is none, late.
    local list, n = {}, 0
    for i = 1, 300 do list[i] = i % 100 == 99 and "1x" or tostring(i) end
    for i = 1, 300 do if tonumber(list[i]) == nil then n = n + i end end
    print("none", n)
    print(pcall(function() local x = 0 for i = 1, 300 do x = x + list[i] end end))
    for _, s in ipairs { "", " ", "-", ".", "+.", "1 2", "1.2.3", "--1", "1_", "\0", "5\0" } do
        for i = 1, 200 do list[i] = i == 190 and s or "8" end
        local x, y = 0, 0
        for i = 1, 200 do local v = tonumber(list[i]) if v then x = x + v else y = y + 1 end end
        io.write(x, " ", y, " ")
    end
    print()
    local s, words = 0, "12,7.5,100,3,44,0.5,"
    for r = 1, 100 do local at = 1 while true do local to = words:find(",", at, true) if not to then break end s = s + words:sub(at, to - 1) at = to + 1 end end
    print("split", s)
end

-- The strings' own operators can be changed while a loop runs.
do
    local mt = getmetatable("")
    local add = mt.__add
    local list, x = {}, 0
    for i = 1, 400 do list[i] = tostring(i) end
    for i = 1, 400 do
        if i == 300 then mt.__add = function(a, b) return 1 end end
        x = x + list[i]
    end
    mt.__add = add
    print("own operators", x)
    for i = 1, 400 do if i == 350 then mt.__add = nil end if i < 350 then x = x + list[i] end end
    print(x, pcall(function() return 1 + "1" end))
    mt.__add = add
end

-- Functions that call themselves, also at the end and with fewer or more arguments than they have.
do
    local function ack(m, n)
        if m == 0 then return n + 1 end
        if n == 0 then return ack(m - 1, 1) end
        return ack(m - 1, (ack(m, n - 1)))
    end
    local function few(n, a, b, c)
        if n == 0 then return tostring(a) .. tostring(b) .. tostring(c) end
        if n % 3 == 0 then return few(n - 1, n) end
        if n % 3 == 1 then return few(n - 1, a, n, n, n, n) end
        local x, y = few(n - 1, a, b)
        return x, y
    end
    local function sum(n) if n == 0 then return 0, "end" end local s, e = sum(n - 1) return s + n, e end
    print("itself", ack(2, 60), few(50), few(51), few(52), sum(150))
    -- The same function made twice, with other upvalues.
    local function make(k)
        local other
        local function f(n, g) if n <= 0 then return k end if n % 2 == 0 then return f(n - 1, g) + k end return g(n - 1, f) + 1 end
        return f
    end
    local f, g = make(2), make(5)
    for i = 1, 60 do f(i, g) end
    print(f(41, g), g(41, f), f(40, f), g(3, g))
    -- The name gets another function on the way.
    local h
    h = function(n) if n == 5 then h = function(m) return m * 1000 end end if n == 0 then return 0 end return 1 + h(n - 1) end
    local keep = h
    for i = 1, 100 do h = keep h(4) end
    h = keep print(h(9))
    local d = 0
    local function deep(n) d = d + 1 return 1 + deep(n + 1) end
    for i = 1, 2 do d = 0 local ok, e = pcall(deep, 1) print(ok, (tostring(e):find("stack overflow", 1, true)) ~= nil, d > 1000) end
    local function wrong(n) if n == 0 then return nil + 1 end return 1 + wrong(n - 1) end
    for i = 1, 60 do pcall(wrong, 3) end
    print((select(2, pcall(wrong, 3)):gsub("^[^:]*:%d+: ", "")))
end

-- Sums and products that stay small for sure, or only seem to.
do
    local function show(...) local t = { ... } for i = 1, #t do t[i] = string.format("%.17g", t[i]) end return table.concat(t, " ") end
    local function f(n, a, b)
        local c, d, e, g, h = 1, 1, 0, a % 8, 0
        for i = 1, n do
            c = c % 1024 + 1
            d = c * 3 + d % 7
            e = e + d * 1000003
            g = g % 1000 * 1000000007 + 5
            h = h % 9007199254740991 * 3 + b
            if g % 2 == 0 then a = a + g * 100000 else a = a - g * 90000 end
        end
        return show(a, c, d, e, g, h)
    end
    print("bounds", f(100, 3, 1)) print(f(2000, 4, 7)) print(f(300, 2 ^ 52, 2 ^ 52)) print(f(300, -5, -2 ^ 51))
    local function long(n, x)
        local a, b, c, d = x, x, x, x
        for i = 1, n do
            a = a % 65536 + b % 65536 + c % 65536 + d % 65536 + a % 7 + b % 7 + c % 7 + d % 7 + a % 9 + b % 9 + c % 9 + d % 9
                + a % 11 + b % 11 + c % 11 + d % 11 + a % 13 + b % 13 + c % 13 + d % 13 + i % 5 + i % 6 + i % 8 + i % 10
            b = a * 65536 % 1000003 * 1000003 % 998244353
            c = b * 4194304 + a
            d = c % 100 * c % 1000003
        end
        return show(a, b, c, d)
    end
    print(long(200, 1)) print(long(500, 2 ^ 40)) print(long(500, 12345678901))
    local t = {}
    for i = 1, 300 do t[i] = (i % 7) * 10000000000000 end
    for i = 1, 300 do t[i] = t[i] + (i % 9) * 8796093022207 end
    local s = 0
    for i = 1, 300 do s = s + t[i] end
    print(show(s, t[1], t[62], t[125], t[299]))
end

-- Sums that stay below 2^46 while a loop is compiled and grow beyond it later, in the loop and on ways out of it.
do
    local function doubling(m, len)
        local p, cm = {}, math.ceil(m / 50)
        for i = 0, cm do p[i] = (2 ^ 50) - 1 end
        local count, idx, bit = 0, 2, 2
        for i = 2, m do
            local r = p[idx] / bit
            if r - math.floor(r) >= 0.5 then
                local kidx, kbit = idx, bit
                for k = i + i, m, i do
                    kidx = kidx + i
                    while kidx >= cm do kidx = kidx - cm; kbit = kbit + kbit end
                    local x = p[kidx]
                    local r = x / kbit
                    if r - math.floor(r) >= 0.5 then p[kidx] = x - kbit * 0.5 end
                end
                count = count + 1
            end
            idx = idx + 1
            if idx >= cm then idx = 0; bit = bit + bit end
        end
        return count
    end
    print("tighter", doubling(640, 1), doubling(20000, 1), doubling(160000, 1), doubling(80000, 1))
    local function grow(n, x, step)
        local a, b, odd = x, 1, 0
        for i = 1, n do
            a = a + b * 3 + step
            if a % 2 == 1 then odd = odd + a; b = b + step else b = b + 1 end
            if i % 5 == 0 then odd = odd % 1000003 end
        end
        return string.format("%.17g %.17g %.17g", a, b, odd)
    end
    print(grow(1000, 1, 3), grow(5000, 5, 2 ^ 30 + 1), grow(300, 2 ^ 45, 2 ^ 38 + 1), grow(400, 2 ^ 46 - 2 ^ 12, 7))
end

do
  -- Remainders and quotients of floats in hot loops, for divisors that are powers of two and others: as without the loop.
  local xs = { 0.0, -0.0, 0.5, -0.5, 1.0, -1.0, 3.7, -3.7, 65536.0, -65536.0, 68719476736.0, -68719476736.0, 68719476735.9, 1e15 + 0.5, -1e15 - 0.5, 2.0^53, -2.0^53, 1e300, -1e300, 1e-300, -1e-300, 5e-324, -5e-324, 1/0, -1/0, 0/0 }
  local function show(x) if x ~= x then return "nan" end if x == 0 then return 1 / x > 0 and "0" or "-0" end return ("%.17g"):format(x) end
  local ks = { "1.0", "2.0", "8.0", "65536.0", "68719476736.0", "2.0^-3", "2.0^-1022", "2.0^-1074", "2.0^1000", "2.0^1022", "2.0^1023", "-2.0", "-8.0", "3.0", "0.1", "1e10", "7.5", "0.0", "1/0", "-1/0" }
  local load = loadstring or load
  local h = 0
  for _, k in ipairs(ks) do
    local v = load("return " .. k)()
    local lit = k:find("^%-?[%d.]+$") and k or ("%.17g"):format(v):gsub("^(%-?%d+)$", "%1.0")
    if not lit:find("inf") then
      local f = load("local xs, m, q, n = ... for r = 1, 60 do for i = 1, n do local x = xs[i] m[i] = x % " .. lit .. " q[i] = x / " .. lit .. " end end")
      -- Integers in the list would not be floats in one mode, so all is there.
      local m, q = {}, {}
      f(xs, m, q, #xs)
      local s, t = {}, {}
      for i = 1, #xs do s[i] = show(m[i]) t[i] = show(q[i]) end
      print(k, table.concat(s, " ")) print(k, table.concat(t, " "))
    end
    -- The divisor is a variable, and the remainder goes on into the next round.
    local g = load("local xs, m, v, n = ... for r = 1, 60 do local c = 0.0 for i = 1, n do local x = xs[i] + c m[i] = x % v c = x - m[i] if c ~= c or c > 1e18 or c < -1e18 then c = 0.0 end end end")
    local m = {} g(xs, m, v, #xs) local s = {} for i = 1, #xs do s[i] = show(m[i]) end
    print("var", k, table.concat(s, " "))
  end
end
do
  -- Lists read and written at an index plus a variable step: past the end, with holes, with other types, and huge steps.
  local function butterfly(v, from, to, step, off)
    local n, last = 0, "none"
    for i = from, to, step do
      local j = i + off
      local a, b = v[j], v[j + 1]
      if a == nil or b == nil then last = "nil at " .. j break end
      local c, d = v[i], v[i + 1]
      if c == nil or d == nil then last = "hole at " .. i break end
      v[j], v[j + 1] = c - a, d - b
      v[i], v[i + 1] = c + a, d + b
      n = n + 1
    end
    return n, last
  end
  local function fill(n) local v = {} for i = 1, n do v[i] = (i * 7 % 13) / 4 + 0.25 end return v end
  local function sum(v, n) local s = 0 for i = 1, n do s = s + (tonumber(v[i]) or 0.5) * (i % 5 + 1) end return ("%.6f"):format(s) end
  local v = fill(256)
  for r = 1, 40 do for _, off in ipairs { 2, 4, 8, 16, 32 } do
    local n, l = butterfly(v, 1, 256 - off * 2, off * 2, off)
    for i = 1, 256 do v[i] = v[i] * 0.5 end
    if r % 20 == 0 then print(r, off, n, l, sum(v, 256)) end
  end end
  -- One round only, many times, and then many rounds.
  for r = 1, 300 do butterfly(v, 1, 1, 2, 2) for i = 1, 4 do v[i] = v[i] * 0.5 end end
  print("one round", sum(v, 256))
  for r = 1, 60 do
    local w = fill(64) if r % 3 == 0 then w[40] = nil elseif r % 3 == 1 then w[33] = "12" end
    local n, l = butterfly(w, 1, r % 7 == 0 and 200 or 60, r % 2 + 1, r % 5 + 1)
    if r > 40 then print(r, n, l, sum(w, 64)) end
  end
  for _, off in ipairs { 2^31, 2^45, 2^46, 2^47, 2^52, 2^53, -3, 0, 2.5, -2^53 } do print(("%.14g"):format(off), butterfly(fill(20), 1, 9, 2, off)) end
  for r = 1, 80 do butterfly(v, 1, 100, 4, 2) for i = 1, 104 do v[i] = v[i] * 0.5 end end
  for _, off in ipairs { 2^47, 2^53, -2^53, 2 } do print(pcall(butterfly, v, 1, 100, 4, off)) end
  -- The step changes from call to call, and the index is needed after the way out.
  local function find(v, step, x) local at = 0 for i = 1, 200, step do local k = i + 1 if v[k] == x then return i, k, k + 1 end at = k end return at end
  local z = {} for i = 1, 256 do z[i] = i end
  local t = 0 for r = 1, 300 do local a, b, c = find(z, r % 7 + 1, r % 199) t = t + a + (b or 0) * 2 + (c or 0) * 3 end print("find", t)
  -- Constants on the left of whole numbers, with results that are -0 or no whole numbers any more.
  local function left(n, m) local s, z = 0, 0 for i = -n, n do local x, y = 2 * (i * m), 3 + i s = s + 5 * y - x if x == 0 then z = z + 1 / (0 * i + 1) end end return s, z end
  for r = 1, 60 do left(20, r % 5 - 2) end
  print(left(20, 3), left(20, 2^50), left(20, 0.5), left(20, 2^53))
end
do -- Work that is the same in each round, stores of a value that is there already, and what may change either.
  local function fixed(t, n, a, b)
    local s = 0
    for i = 1, n do
      if a < 0 then s = s - 1 end
      if b >= t.lim then s = s + 2 end
      s = s + (a * t.w + b) * 3 + i
      t.seen = true
    end
    return s, t.seen
  end
  local t = { lim = 5, w = 7, seen = false }
  for r = 1, 80 do t.seen = false; fixed(t, 30, r % 3 - 1, r % 9) end
  print(fixed(t, 100, 3, 4)); print(fixed(t, 100, -3, 5)); t.w = 0; print(fixed(t, 100, -3, 5))
  t.w = 2^52; print(fixed(t, 10, 3, 4)); t.w = 0.5; print(fixed(t, 100, 3, 4))
  -- `u` may be `t`: the second store there is not one too many.
  local function alias(t, u, n)
    local c = 0
    for i = 1, n do t.x = true; u.x = false; if t.x then c = c + 1 end; t.x = true; if u.x then c = c + 100 end end
    return c, t.x, u.x
  end
  local p, q = { x = 0 }, { x = 0 }
  for r = 1, 80 do alias(p, q, 30) end
  print(alias(p, q, 100)); print(alias(p, p, 100)); print(alias(q, p, 100))
  -- The value is cleared by a call, and by another way through the loop.
  local function clear(t) t.on = nil end
  local function calls(t, n) local c = 0 for i = 1, n do t.on = true; if i % 7 == 0 then clear(t) end; if t.on then c = c + 1 end; t.on = true end return c, t.on end
  for r = 1, 80 do calls(p, 40) end
  print(calls(p, 200)); print(calls({}, 200))
  -- Fixed in the first rounds only.
  local function turns(t, n) local s = 0 for i = 1, n do s = s + t.k * t.k; if i == n - 3 then t.k = t.k + 1 end; t.done = i > 5 end return s, t.k, t.done end
  for r = 1, 80 do p.k = 2; turns(p, 40) end
  p.k = 3; print(turns(p, 90)); p.k = -4; print(turns(p, 90)); p.k = 0; print(turns(p, 3))
  -- Elements: the same place twice, and one that moves onto it.
  local function elems(l, n, k) for i = 1, n do l[k] = 1; l[i] = 2; l[k] = 1 end local s = 0 for i = 1, #l do s = s * 3 % 1000003 + l[i] end return s end
  for r = 1, 80 do elems({ 0, 0, 0, 0, 0, 0, 0, 0 }, 8, r % 8 + 1) end
  print(elems({ 0, 0, 0, 0, 0, 0, 0, 0 }, 8, 3), elems({ 0, 0, 0 }, 20, 2))
  -- Squares: 0, and too large for a whole number.
  local function sq(a, b) local s = 0 for i = a, b do local x = i * i; if x == 0 then x = 1 / (x + 1) end s = s + x end return s end
  for r = 1, 80 do sq(-9, 9) end
  print(sq(-20, 20), sq(94906260, 94906280))
end
do -- Pieces of every length up to 40, found again by compiled code: they are the same strings as the ones made elsewhere.
  local text = ("The quick brown fox jumps over the lazy dog, 0123456789 times."):rep(3)
  local sub = string.sub
  for len = 1, 40 do
    local seen, same = {}, 0
    for i = 1, 60 do seen[table.concat({ text:byte(i, i + len - 1) }, ",")] = true; seen[string.char(text:byte(i, i + len - 1))] = i end
    for r = 1, 4 do for i = 1, 60 do if seen[sub(text, i, i + len - 1)] then same = same + 1 end end end
    assert(same == 240, len)
  end
end
do -- Inlined calls: results that go to the caller at once, values kept over jumps, and sums without a check near 2^53.
  local function fib(n) if n < 2 then return 1 end return fib(n - 2) + fib(n - 1) end
  local function down(n, k) if n >= k then return n - 1 end return n + 1 end
  local function neg(n) if n <= -5 then return n - 3 end return n + 2 end
  local function pos(n) if n > -1 then return n - 7 end return n * 2 end
  local function both(n) local m = 0 if n >= 0 then m = n - 1 else m = n - 1 end return m end
  local function lost(n) if n >= 0 then n = n - 9 end return n - 1 end
  local function mix(a, b) if a < 3 then return a end return a - b end
  local function pick(x) if x then return 1 end return 2 end
  local function up(n) local f = function() n = -2^53 end if n >= 0 then f() return n - 1 end return n end
  local big, out = 2^53, {}
  local list = { 0, 1, 2, 3, -1, -5, -6, 7, big, big - 1, 1 - big, -big, 2.5, -0.5, 1/0, -1/0 }
  for r = 1, 200 do
    for i = 1, 8 do local n = i - 4 local _ = fib(i) + down(n, 0) + neg(n) + pos(n) + both(n) + lost(n) + mix(n, 2) + pick(n > 0) + up(i) end
  end
  for i = 1, #list do
    local n = list[i]
    out[i] = ("%.17g %.17g %.17g %.17g %.17g %.17g %.17g %.17g"):format(down(n, 0), down(n, 5), neg(n), pos(n), both(n), lost(n), mix(n, 2), up(n) + pick(n == n))
  end
  print(fib(20), fib(1), fib(2.5), table.concat(out, "\n"))
  -- The function changes on the way, and so do the types.
  local g = function(n) return n - 1 end
  local function run(n) if n < 1 then return 0 end return g(n) + run(n - 1) end
  for r = 1, 100 do run(20) end
  print(run(20)) g = function(n) return n .. "0" end print(run(5)) g = function(n) return n + 0.5 end print(run(20))
  print((pcall(fib, "x")), (pcall(run, {})), (pcall(fib, "7")))
  -- A metamethod inside inlined code, and an error there.
  local mt = {} mt.__sub = function(a, b) return a.v - b end mt.__lt = function(a, b) return false end mt.__add = function(a, b) return 100 end
  local o = setmetatable({ v = 9 }, mt)
  print((pcall(both, o)))
  local function deep(n) if n < 1 then error("end") end return 1 + deep(n - 1) end
  print((pcall(deep, 30))) print(select("#", fib(3)), (fib(3)))
end
do -- Returns of a function to itself do not look at the caller's types again: whatever could change them has to be noticed.
  local poke, at, thr = nil, 0, nil
  local function f(a, b) -- `b` is a whole number until somebody else says so
    if a == 0 then
      if poke ~= nil then for l = 3, 40 do local i = debug.getinfo(l, "f") if not i or i.func ~= at then break end if l % 3 == 0 then debug.setlocal(l, 2, poke) end end end
      return b
    end
    local r = f(a - 1, b + 1)
    return r + b
  end
  local function g(a, b) if a == 0 then return poke and poke(a, b) or b end local r = g(a - 1, b + 1) return r + b end
  for i = 1, 300 do f(12, i) g(12, i) end
  print(f(12, 5), g(12, 5))
  poke = function() for l = 3, 14 do if l % 4 == 0 then assert(debug.setlocal(l, 2, l + 0.5)) end end return 7 end
  print(("%.1f"):format(g(12, 5)))
  poke = function() assert(debug.setlocal(5, 2, "11")) return 7 end print(("%.1f"):format(g(12, 5)))
  poke = function() assert(debug.setlocal(6, 2, {})) return 7 end print((pcall(g, 12, 5)))
  poke = nil at = f print(f(12, 5), g(12, 5))
  -- From outside, while a coroutine waits in the middle.
  local function h(a, b) if a == 0 then return coroutine.yield(b) or b end local r = h(a - 1, b + 1) return r + b end
  local function run(change, v) local co = coroutine.create(h) assert(coroutine.resume(co, 12, 5)) if change then assert(debug.setlocal(co, 5, 2, change)) end local ok, x = coroutine.resume(co, v) return ok, type(x) == "number" and ("%.1f"):format(x) end
  for i = 1, 100 do run() end
  print(run()) print(run(0.25)) print(run("3")) print(run(nil, 2.5)) print(run(nil, "4")) print((run({}))) print((run(nil, {})))
end
do -- Results of another type than the calls before gave, and of none.
  local kind
  local function w(n) if n < 1 then if kind == 1 then return 0.5 elseif kind == 2 then return "6" elseif kind == 3 then return nil elseif kind == 4 then return end return 1 end local a = w(n - 1) local b = w(n - 2) return a + b end
  for i = 1, 200 do w(8) end
  for k = 0, 4 do kind = k local ok, x = pcall(w, 9) print(ok, ok and ("%.1f"):format(x)) end kind = nil print(w(9))
  -- Two closures of one function that call each other, and themselves.
  local function make(k) local me, other me = function(n) if n < 1 then return k end local a = me(n - 2) local b = other(n - 1) return (a * 3 + b + k) % 1000 end return me, function(o) other = o end end
  local p, sp = make(1) local q, sq = make(20) sp(q) sq(p) for i = 1, 100 do p(8) q(7) end print(p(12), q(12), p(3), q(3))
  local s, ss = make(5) ss(s) for i = 1, 100 do s(8) end print(s(12)) ss(q) print(s(12))
  -- The function is replaced on the way, or changes the caller's variables as upvalues.
  local count = 0 local t function t(n) if n < 1 then count = count + 1 if count == 700 then t = function() return 1000 end end return 1 end local a = t(n - 1) return a + t(n - 2) end
  print(t(9), t(9), t(9), t(9), t(9), t(9))
  local function v(n, set) if set then set() end if n < 1 then return 1 end local x = 1 local a = v(n - 1, function() x = x + 0.5 end) return a + x end
  for i = 1, 100 do v(6) end print(("%.1f"):format(v(20)))
  local function two(n) if n < 1 then return 1, 2.5 end local a, b = two(n - 1) return b, a end for i = 1, 100 do two(9) end print(two(9)) print(two(10))
  local function none(n) if n < 1 then count = count + 1 return end none(n - 1) none(n - 1) end for i = 1, 60 do none(6) end print(count)
  local function deep(n) if n == 0 then return 0 end return (deep(n - 1)) + 1 end print(deep(15000))
  local function gc(n) if n < 1 then collectgarbage() return {} end local k, a = { n }, gc(n - 1) a[#a + 1] = k[1] return a end for i = 1, 20 do gc(12) end print(table.concat(gc(12), " "))
end
do -- Loops through functions with `...`: more arguments than parameters move the function's registers.
  local unpack = table.unpack or unpack
  local function show(...) local t = {} for i = 1, select("#", ...) do t[i] = tostring((select(i, ...))) end return table.concat(t, ",") end
  local function sum(...) local a, b, c = ... return (a or 1) + (b or 2) + (c or 3) end
  local function fwd(k, ...) return sum(...) + k end
  local function tail(k, ...) return sum(k, ...) end
  local function many(...) return ... end
  local function mid(a, ...) local x, y = many(...) return x, a, y end
  local function none(...) end
  local function named(a, b, ...) a = a + 1 local n = select("#", ...) return a, b, n, ... end
  local function up(a, ...) local x = ... local f = function() a = a + x return a end f() return f() + select("#", ...) end
  local function pack(...) return { ... } end
  local function bad(k, ...) if k == 77 then error("at 77") end return ... end
  local r = 0
  for i = 1, 300 do
    r = r + sum() + sum(i) + sum(i, 1) + sum(i, 1, 2) + sum(i, 1, 2, 3, 4) + fwd(1) + fwd(1, i) + fwd(i, 2, 3, 4) + tail(i, 5) + tail(i, 5, 6, 7)
    local x, y, z = mid(i, 4, 5, 6) r = r + x * 2 + y + z
    none(i, r) none()
    local a, b, c, d, e = named(i, 2, 3) r = r + a + b + c + d + (e or 9)
    a, b, c, d, e = named(i) r = r + a + (b or 5) + c + (d or 1)
    a, b, c, d, e = named(i, 1, 2, 3, 4) r = r + c + d + e
    r = r + up(i, 2) + up(i, 3, 4) + #pack(i, i, i) + pack(1, i)[2] + #pack()
    r = r + select("#") + select("#", nil, nil) + select(2, i, 7, 8) + (select(-1, i, 6))
    if i % 100 == 0 then print(r, show(i, nil, "x"), show(), show(nil)) end
  end
  -- The same call with another number of arguments each time, or other types.
  local s = "" for i = 1, 400 do local t = {} for k = 1, i % 7 do t[k] = k % 3 == 0 and k .. "" or k end local a, b, c = many(unpack(t)) r = r + fwd(unpack(t, 1, i % 7 > 0 and i % 7 or 1) or 0) + (a or 0) + (b or 0) + (c or 0) if i > 392 then s = s .. show(unpack(t)) .. ";" end end print(r, s)
  for i = 70, 200 do local ok, v = pcall(bad, i % 100, i, i + 1) if not ok then print(i, (tostring(v):gsub("^.*: ", ""))) end r = r + (ok and v or 0) end print(r)
  -- Leaving in the middle, inside several of them, and coming back.
  local trace = 0 local function leave(k, ...) if k % 50 == 0 then trace = trace + select("#", ...) + #tostring(k) end return k, ... end
  local function outer(...) local a, b, c = leave(...) local d = select("#", leave(...)) return a + (b or 0) + (c or 0) + d end
  for i = 1, 500 do r = r + outer(i, 1) + outer(i, 1, 2, 3) + outer(i) end print(r, trace)
  -- Methods, `__call`, `__index` functions and coroutines.
  local O = setmetatable({ n = 0 }, { __call = function(self, ...) self.n = self.n + select("#", ...) return ... end, __index = function(t, ...) return select("#", ...) end })
  function O:add(...) local a, b = ... self.n = self.n + a + (b or 0) return self end
  for i = 1, 300 do O:add(i):add(i, 2, 3) local a, b = O(i, 5) r = r + a + b + O[i] end print(r, O.n)
  local co = coroutine.wrap(function(...) local n = select("#", ...) while true do local a, b = coroutine.yield(n, ...) n = n + (a or 0) + select("#", many(a, b)) end end)
  co(1, 2) for i = 1, 200 do r = r + co(i, i) end print(r)
  -- What the debug library sees of them from inside, and what stays alive.
  local seen = {} local function look(a, ...) if a % 90 == 0 then local n, v = debug.getlocal(1, -2) seen[#seen + 1] = tostring(n) .. tostring(v) .. debug.getinfo(1, "l").currentline collectgarbage() end local t = { a, ... } return #t end
  for i = 1, 300 do r = r + look(i, {}, i) + look(i, "s" .. i, i, {}) end print(r, #seen, seen[1], seen[2])
  local function deep(n, ...) if n == 0 then return select("#", ...) end return deep(n - 1, n, ...) end for i = 1, 60 do r = r + deep(i % 12, i) end print(r, deep(150))
  local function rec(n, ...) if n < 1 then return ... end return rec(n - 1, ...) end for i = 1, 200 do local a, b, c = rec(i % 5, i, 2, 3) r = r + a + b + c end print(r)
  local list = {} for i = 1, 6 do list[i] = function(...) r = r + select("#", ...) * i return i, ... end end for i = 1, 200 do for k = 1, #list do local a, b = list[k](i, k) r = r + a + b end end print(r)
end
do -- Lists with something in the hash part too: an entry at 0, a gap, fields; `math.min` with several arguments.
  local min, max = math.min, math.max
  local function show(t) local n, s = 0, 0 for k, v in pairs(t) do n = n + 1 s = s + (type(k) == "number" and k or 100) * (type(v) == "number" and v or 1) end return n .. ":" .. s .. ":" .. #t end
  local function fill(n, from, more) local t = { [0] = 5, name = "x" } if more then t[more] = 7 end for i = from, n do t[i] = i * 2 end return t end
  for r = 1, 150 do local t = fill(r % 40, 1) if r > 146 then print(show(t), t[0]) end end
  for r = 1, 150 do local t = fill(20, 0, 5 + r % 20) if r > 140 then print(show(t), t[0], t[5 + r % 20]) end end -- what is already there further up
  for r = 1, 150 do local t = fill(12, 1, 14) t[13] = 1 if r > 148 then print(show(t), #t, t[14]) end end
  local s = 0 for r = 1, 200 do local t = fill(30, 0) for i = 0, 30 do s = s + t[i] t[i] = t[i] + i end for i = 1, 30 do t[i] = t[i - 1] + 1 end s = s + t[30] end print(s)
  -- A gap: elements that only the hash part has, read, written, taken away, and an `__index` and `__newindex` for what is missing.
  local g = {} for i = 1, 400, 4 do g[i * 1000] = i end s = 0 for r = 1, 5 do for i = 1, 400, 4 do s = s + g[i * 1000] g[i * 1000] = g[i * 1000] + 1 end end print(s, show(g))
  local seen = 0 local m = setmetatable({ [0] = 1 }, { __index = function(_, k) return k end, __newindex = function(t, k, v) seen = seen + 1 rawset(t, k, v) end })
  for i = 1, 200 do s = s + m[i % 90 - 1] m[i % 70] = i end print(s, seen, show(m))
  for r = 1, 100 do local t = { [0] = 1 } for i = 1, 30 do t[i] = i if i == r % 40 then t[i + 2] = "far" end end if r % 33 == 0 then print(show(t), t[r % 40 + 2]) end end
  -- Two names for one list, and its entry at 0 written through one and read through the other.
  local function alias(a, b) local x = 0 for i = 1, 100 do a[i - i] = i x = x + b[0] b[0] = b[0] + 1 x = x + a[i * 0] end return x end local z = { [0] = 0 } print(alias(z, z), alias(z, { [0] = 3 }), z[0])
  local w = { [0] = 1 } for i = 1, 100 do w[0] = i % 50 == 0 and "text" or i s = s + (type(w[0]) == "number" and w[0] or 1000) end print(s)
  local neg = { [-1] = 4, [0] = 2 } for i = 1, 200 do neg[-1] = neg[-1] + neg[0] neg[0] = i % 3 end print(neg[-1], neg[0])
  -- Several numbers, of one type or of two, NaN and zeros in each place.
  local nan, r = 0 / 0, {} local vs = { 1, 2.5, -0.0, 0.0, nan, -3, 2 ^ 53, 7, 1e300, -1e300 }
  for i = 1, 300 do local a, b, c, d = vs[i % 10 + 1], vs[i % 7 + 1], vs[i % 9 + 1], vs[i % 4 + 1] local x, y = min(a, b, c), max(a, b, c, d) if x == x and y == y then s = (s + x % 1000 + y % 1000) % 1e6 end if i > 292 then r[#r + 1] = ("%.6g %.6g"):format(x, y):gsub("%-nan", "nan") end end print(("%.6g"):format(s), table.concat(r, " "))
  local a, b = 0, 0 for i = 1, 300 do a = a + min(i, 150, 300 - i) + max(i) + min(i) b = b + max(i + 0.5, 20.5, 90.25, 7.5) - min(i + 0.5, 3.5, 9.5) end print(a, b)
  print(pcall(function() local x = 0 for i = 1, 200 do x = x + min(i, 5, i > 150 and "x" or 3) end return x end))
end
do -- `__index` functions at the end of a chain of tables, as class libraries have them, and `rawget`.
  local log, s = 0, 0
  local base = { hello = 1, area = function(self) return self.w * 2 end }
  local function chain(f) return setmetatable({}, { __index = setmetatable({}, { __index = setmetatable({}, { __index = f }) }) }) end
  local a = chain(function(t, k) log = log + #k return base[k] end)
  for i = 1, 300 do a.w = i s = s + a.hello + a:area() + (a.nope and 1 or 0) end print(s, log)
  local direct = setmetatable({}, { __index = function(t, k) return k .. "!" end }) local d = "" for i = 1, 200 do d = direct.abc end print(d)
  -- What it gives changes: another type, nil, more than one value, nothing at all.
  local mode = 0 local b = chain(function(t, k) if mode == 1 then return "text", 2 elseif mode == 2 then return nil elseif mode == 3 then return end return 5, 6 end)
  local seen = {} for i = 1, 400 do mode = i > 100 and i % 90 == 0 and i / 90 or 0 local v = b.x if type(v) ~= "number" then seen[#seen + 1] = i .. tostring(v) else s = s + v end end print(s, table.concat(seen, " "))
  -- The field, the function or the metatable is put in place, changed and taken away on the way.
  local c = chain(function(t, k) return 1 end) local mt = getmetatable(getmetatable(getmetatable(c).__index).__index) local n = 0
  for i = 1, 600 do n = n + c.y
    if i == 200 then mt.__index = function(t, k) return 10 end elseif i == 300 then getmetatable(c).__index.y = 100 elseif i == 350 then getmetatable(c).__index.y = nil
    elseif i == 400 then c.y = 1000 elseif i == 450 then c.y = nil elseif i == 500 then mt.__index = { y = 7 } elseif i == 550 then setmetatable(c, { __index = function(t, k) return t == c and 3 or 4 end }) end end print(n)
  -- Which table it is asked about: the last of the chain, and the one itself.
  local last = {} setmetatable(last, { __index = function(t, k) return t == last and rawequal(t, last) and 1 or 0 end }) local e = setmetatable({}, { __index = last }) n = 0 for i = 1, 200 do n = n + e.z + last.z end print(n)
  -- Errors in it, with what is on the stack; closures and tables that it makes; collections.
  local bad = chain(function(t, k) if n > 290 then error("index " .. k, 0) end n = n + 0 return n end) n = 0
  for i = 1, 300 do n = i local ok, m = pcall(function() return bad.field + 1 end) if not ok then s = s + #m if i == 300 then print(m) end end end print(s)
  local made = chain(function(t, k) local x = { k } return function() return #x[1] end end) for i = 1, 300 do local f = made.method s = s + f() if i % 70 == 0 then collectgarbage() end end print(s)
  local va = chain(function(...) local t, k = ... return select("#", ...) + #k end) for i = 1, 200 do s = s + va.abcd end print(s)
  local deep = chain(function(t, k) return a[k] end) for i = 1, 200 do s = s + deep.hello + (deep.w or 0) end print(s, log)
  local who = {} local dbg = chain(function(t, k) if n % 100 == 0 then who[#who + 1] = debug.getinfo(2, "l").currentline - debug.getinfo(1, "S").linedefined end return 1 end) for i = 1, 300 do n = i s = s + dbg.q end print(s, table.concat(who, " "))
  -- Suspended in the middle of it.
  local co = coroutine.wrap(function() local y = chain(function(t, k) return coroutine.yield(k) end) local r = 0 for i = 1, 200 do r = r + y.part end return r end) local k = co() for i = 1, 200 do k = co(i) end print(k)
  -- `rawget`: there or not, keys that are the same each time or not, tables with `__index`, strings made in the loop.
  local r = setmetatable({ one = 1, two = 2 }, { __index = function(t, k) return 50 end }) local keys = { "one", "two", "three", "four" } n = 0
  for i = 1, 400 do n = n + (rawget(r, "one") or 100) + (rawget(r, "none") or 1000) + (rawget(r, keys[i % 4 + 1]) or 10) + (rawget(r, ("xone"):sub(2, i % 3 + 2)) or 3) + r.other if i == 200 then r.none = 5 elseif i == 300 then r.one = nil r.three = 0.5 end end print(n)
  for i = 1, 200 do local t = { one = i } n = n + rawget(t, "one") + (rawget(t, i) or 1) t.two = 1 n = n + rawget(t, "two") end print(n) print((pcall(function() for i = 1, 200 do rawget(i > 150 and 1 or r, "one") end end)))
end
do -- `type` has machine code of its own: of everything, as `type` of other libraries, taken over, and with its result compared, stored and joined.
  local vals = { 1, 1.5, "s", true, false, print, function() end, {}, coroutine.create(print), io.stdout } local seen = {}
  local function kind(v) return type(v) end local function is(v, t) return type(v) == t end local function both(a, b) local x, y = type(a), type(b) return x == y and x or x .. y end
  for i = 1, 300 do local v = vals[i % 11 + 1] local t = kind(v) seen[t] = (seen[t] or 0) + 1 if is(v, "table") then seen.tables = (seen.tables or 0) + 1 end seen.last = both(v, vals[i % 7 + 1]) if i % 60 == 0 then collectgarbage() end end
  local out = {} for k, v in pairs(seen) do out[#out + 1] = k .. "=" .. v end table.sort(out) print(table.concat(out, " "))
  local obj = { type = function(self) return "mine" end } local lib = { type = io.type } local n = 0 local function ask(o, x) return o:type() .. tostring(o.type(x)) end local function other(l, x) return l.type(x) end
  for i = 1, 200 do n = n + #ask(obj, i) + #tostring(other(lib, i % 3 == 0 and io.stdout or i)) + #other({ type = type }, i) end print(n)
  local function none(...) return type(...) end for i = 1, 200 do n = n + #none(i, 2) + #none(nil) end print(n, (pcall(none)))
  local function late(v) return type(v) end for i = 1, 200 do n = n + #late(i) end local real = type type = function(v) return "changed" end n = n + #late(1) type = real print(n, late(1))
end
do -- Strings joined in loops: with whole numbers, fractions, special ones, parts of strings, many at once, and thrown away in between.
  local h = 0 local function add(s) for i = 1, #s do h = (h * 31 + s:byte(i)) % 1000003 end end
  local xs = { 0, 1, -1, 7.5, -0.25, 1e15, 123456789012, 1e100, 0.1, 1 / 3, 2 ^ 53, -2 ^ 40, 1e-7, 99999999999999, 100000000000000, -100000000000000 }
  for r = 1, 40 do for i = 1, #xs do add("<" .. xs[i] .. ">") add(xs[i] .. "") add(tostring(xs[i])) end end print(h)
  for i = 1, 400 do add("k" .. i) add(i .. ":" .. -i .. "," .. i % 7) add("" .. "") add("a" .. i .. "b" .. i + 1 .. "c" .. i + 2 .. "d" .. i + 3 .. "e" .. i + 4 .. "f" .. i + 5 .. "g" .. i + 6 .. "h") end print(h)
  local s, t = "", {} for i = 1, 300 do s = s .. string.char(97 + i % 26) t[s] = i if #s > 40 then s = s:sub(-3) end end print(s, t.bcd, t.b)
  local text, seen, n = ("the quick brown fox jumps over "):rep(9), {}, 0 for i = 1, #text - 4 do local w = text:sub(i, i + 3) .. text:sub(i, i) if not seen[w] then seen[w] = i n = n + 1 end end print(n, seen["quicq"])
  local many = {} for i = 1, 60000 do local k = "key" .. i % 9000 .. "x" many[k] = (many[k] or 0) + 1 if i % 20000 == 0 then collectgarbage() end end n = 0 for k, v in pairs(many) do n = n + v * #k end print(n)
  local last for i = 1, 200000 do last = "some longer text that is thrown away " .. i end print(last, last == "some longer text that is thrown away " .. 200000)
  local cat = setmetatable({}, { __concat = function(a, b) return type(a) .. "+" .. type(b) end }) local c = {} for i = 1, 200 do local v = i % 50 == 0 and cat or i local w = "x" .. v c[w] = (c[w] or 0) + 1 end print(c["string+table"], c.x7)
  print((pcall(function() local z for i = 1, 200 do z = "a" .. (i < 150 and i or {}) end end)))
  local neg, z = 0, 0 for i = 1, 200 do z = z * -1 local w = "z" .. z neg = neg + #w end print(neg)
  local inf = 0 for i = 1, 200 do local v = i % 3 == 0 and 1 / 0 or i % 3 == 1 and -1 / 0 or i + 0.5 inf = inf + #("v" .. v) + #tostring(v) end print(inf)
  local m = 0 for i = 1, 400 do local r = ("ab"):rep(i % 9 - 2) .. ("-"):rep(i % 40) .. (""):rep(i) .. ("x" .. i % 3):rep(i % 5) m = m + #r add(r) end print(m, h)
  for i = 1, 200 do m = m + #("\0y"):rep(i * 900) end print(m, (pcall(function() for i = 1, 200 do m = ("abc"):rep(i < 150 and i or {}) end end)))
end
do -- Random fractions as text.
  local h, r = 0, 12345 for i = 1, 400000 do r = (r * 1103515245 + 12345) % 2147483648 local k = i % 6 local x = (r % 200000 - 100000) / 10 ^ k if i % 97 == 0 then x = r / 7 end local s = "v" .. x .. tostring(-x) h = (h * 31 + s:byte(#s) + s:byte(2) * #s + s:byte((#s + 1) / 2 - (#s + 1) / 2 % 1)) % 1000003 end print(h)
end
do -- Loops that add keys to tables: strings, tables and functions as keys, with collisions, growth, keys that are there or were removed, and with what the loop knows of the table changing.
  local function sum(t) local n, s = 0, 0 for k, v in pairs(t) do n = n + 1 s = s + (type(v) == "number" and v or 1) end return n .. ":" .. s end
  local objs = {} for i = 1, 3000 do objs[i] = i % 3 == 0 and function() return i end or { i } end
  local seen = {} for r = 1, 3 do for i = 1, 3000 do local o = objs[i] seen[o] = (seen[o] or 0) + i end end print(sum(seen), seen[objs[1]], seen[objs[3000]])
  local w = {} for i = 1, 5000 do w["k" .. i] = i end for i = 1, 5000, 3 do w["k" .. i] = nil end for i = 1, 5000 do w["k" .. i] = (w["k" .. i] or 0) + i end print(sum(w), w.k1, w.k2)
  local order = {} for i = 1, 40 do order["p" .. i] = i end local a = {} for r = 1, 60 do for k, v in pairs(order) do a[k .. r % 7] = v + r end end print(sum(a), a.p40)
  -- A key that was not there appears under the loop's feet, also through another name, and in a metatable.
  local x, y, miss, hit = {}, nil, 0, 0 y = x for i = 1, 20 do x["f" .. i] = i end for i = 1, 400 do if x.late == nil then miss = miss + 1 else hit = hit + x.late end if i >= 300 then y[i % 2 == 0 and "late" or "other"] = i end if x.late then hit = hit + 1 end end print(miss, hit, sum(x))
  local mt = {} for i = 1, 20 do mt["f" .. i] = i end local obj, got = setmetatable({}, mt), 0 for i = 1, 400 do if i == 350 then mt[("__in"):rep(1) .. "dex"] = { zip = 5 } end got = got + (obj.zip or 0) end print(got)
  local t, was = {}, 0 for i = 1, 30 do t["q" .. i] = i end for i = 1, 300 do t.q5 = i local k = i % 2 == 0 and "q5" or "z" .. i t[k] = -i was = was + t.q5 end print(was, sum(t))
  local vals = { 1.5, "s", true, false, print, {}, 2 ^ 53 } local v = {} for i = 1, 2000 do v["v" .. i] = vals[i % 7 + 1] end local c = {} for i = 1, 2000 do local q = tostring(type(v["v" .. i])) .. tostring(v["v" .. i] == vals[i % 7 + 1]) c[q] = (c[q] or 0) + 1 end print(c.numbertrue, c.stringtrue, c.booleantrue, c.functiontrue, c.tabletrue)
  local log = {} local watched = setmetatable({}, { __newindex = function(_, k) log[#log + 1] = k end }) for i = 1, 200 do watched["w" .. i] = i end print(#log, next(watched))
  local late = {} for i = 1, 200 do late["a" .. i] = i if i == 150 then setmetatable(late, { __newindex = function(s, k, z) rawset(s, k, z * 2) end }) end end print(late.a149, late.a151)
  local g = 0 for i = 1, 60 do local big = {} for j = 1, 300 do big["g" .. j % 200] = { j } end g = g + #big.g7 if i % 20 == 0 then collectgarbage() end end print(g)
  local keep = {} for i = 1, 20000 do keep["key" .. i] = { i } if i % 500 == 0 then collectgarbage("step", 50) end end local all = 0 for i = 1, 20000 do all = all + keep["key" .. i][1] end print(all)
  local metas = { {}, {}, setmetatable({}, { __metatable = "locked" }), {} } setmetatable(metas[2], { a = 3 }) local m = 0 for i = 1, 400 do local q = getmetatable(metas[i % 4 + 1]) if q == "locked" then m = m + 100 elseif q then m = m + q.a end if i == 300 then setmetatable(metas[1], { a = 7 }) end end print(m)
end
do -- `%` of whole numbers by a variable: signs, large ones, 0, and a divisor that changes, also to another type.
  local h = 0 local function add(x) h = (h * 31 + x % 1009) % 1000003 end
  local ds = { 1, 2, 3, 7, 128, 1000003, 2147483648, 4294967297, 4503599627370496 } for k = 1, #ds do local d = ds[k] for i = -300, 300 do add(i % d) add((i * 2147483647) % d) add((i * 30000000000001) % d) end end print(("%d"):format(h))
  for i = 1, 400 do local d = i % 9 - 4 if d ~= 0 then add(i % d) add(-i % d) end end print(("%d"):format(h))
  local function gcd(a, b) while b ~= 0 do a, b = b, a % b end return a end local g = 0 for i = 1, 300 do g = g + gcd(i * 36, 1000 - i) end print(("%d"):format(g))
  local W, c = 16, 0 for r = 1, 40 do for i = 1, W do c = c + (i - 2) % W + 1 + i % W * 3 end if r == 30 then W = 23 end end print(("%d"):format(c))
  local d, s = 5, 0 for i = 1, 400 do if i == 300 then d = 2.5 end s = s + i % d end print(("%.1f"):format(s))
  local z = {} for i = 1, 300 do local e = i < 250 and 3 or 0 local ok, x = pcall(function() return i % e end) z[ok and x == x and "good" or "bad"] = i end print(z.good, z.bad)
end
do -- `//` by a variable.
  local h = 0 for _, d in ipairs { 1, 2, 7, 128, 2 ^ 31 | 0, math.maxinteger } do for i = -300, 300 do h = (h * 31 + i // d + (i * 2147483647) // d + (i * 30000000000000001) % d) % 1000003 end end
  for i = 1, 400 do local d = i % 9 - 4 if d ~= 0 then h = (h * 31 + i // d + -i // d + math.mininteger % d + math.mininteger // d % 1009) % 1000003 end end print(h)
  print(pcall(function() local d, s = 40, 0 for i = 1, 100 do d = d - (i > 60 and 1 or 0) s = s + i // d end return s end) == false)
end
do -- loops over `gmatch`: captures, positions, empty matches, more or fewer variables, errors, breaks, collections, two at once.
  local function all(s, p) local r = {} for a, b, c in s:gmatch(p) do r[#r + 1] = tostring(a) .. "," .. tostring(b) .. "," .. tostring(c) end return #r .. ":" .. table.concat(r, ";"):gsub("%z", "<0>") end
  for r = 1, 60 do local last = r == 60
    for _, c in ipairs { { "a=1, b=22", "(%w+)=(%w+)" }, { "one two", "()%a+()" }, { "abc", "" }, { "abc", "x*" }, { "", "" }, { "", "a" }, { "hello", "((l)(l))" }, { "x\0y\0", "%z" }, { "THE (quick) fox", "%((%a+)%)" }, { "aXbX", "(.-)X" }, { "[[a]] [b]", "%b[]" }, { "THE quick", "%f[%a]%a+" }, { "k1 k2", "k(%d)" } } do
      local x = all(c[1], c[2]) if last then print(x) end end end
  for _, p in ipairs { "(", "%", "[a", "(()", "a)" } do for r = 1, 30 do local ok, e = pcall(function() for x in ("aab"):gmatch(p) do end end) if r == 30 then print(ok, (tostring(e):gsub("^.-:%d+: ", ""))) end end end
  local it, n = ("a b c d e"):gmatch("%a"), 0 for x in it do n = n + 1 if n == 2 then break end end print(n) for x in it do n = n * 10 + #x end print(n)
  local s, h = ("word1 word22 w "):rep(300), 0 for r = 1, 20 do for a in s:gmatch("%a+%d*") do local t = { a .. r } for b in a:gmatch("%d") do h = (h * 31 + #t[1] + b) % 1000003 end end end print(h)
  local function go(s) for w in s:gmatch("%a+") do coroutine.yield(w) end return "end" end local c, o = coroutine.wrap(go), {} for i = 1, 4 do o[i] = c("ab cd ef") end print(table.concat(o, " "))
  local s = 0 for i = 1, 300 do for w in ("7 8"):gmatch("%d") do local f = function() return w end s = s + f() end end print(s)
end
do -- each byte against each class of a pattern, alone, repeated and in a set; `upper` and `lower`.
  local h = 0 for c = 0, 255 do local s = string.char(c):rep(3) .. "a1 " for l = 1, 255 do local L = string.char(l) if L:match("[acdglpsuwxACDGLPSUWX%p]") and not L:match("[%[%]^-]") then
    for _, p in ipairs { "^%" .. L .. "+", "^[%" .. L .. "]*", "^%" .. L .. "-1" } do local a, b = s:find(p) h = (h * 31 + (a or 7) * 5 + (b or 3)) % 1000003 end end end end print(("%d"):format(h))
  local all = {} for i = 0, 255 do all[#all + 1] = string.char(i) end all = table.concat(all) local u, l, x = all:upper(), all:lower(), 0 for i = 1, 256 do x = (x * 31 + u:byte(i) * 3 + l:byte(i)) % 1000003 end print(("%d"):format(x), #u, #l)
end
do -- `upper` and `lower` of every length up to 100 and some long ones, against one byte at a time.
  local char, bad, all = string.char, 0, {} for i = 0, 255 do all[i + 1] = char(i * 37 % 256) end all = table.concat(all):rep(5)
  local function slow(s, first) local t = {} for i = 1, #s do local b = s:byte(i) t[i] = char(b >= first and b < first + 26 and (first == 97 and b - 32 or b + 32) or b) end return table.concat(t) end
  for n = 0, 1100 do if n <= 100 or n % 97 == 0 then local s = all:sub(n % 91 + 1, n % 91 + n) if s:upper() ~= slow(s, 97) or s:lower() ~= slow(s, 65) then bad = bad + 1 end end end print(bad)
end
do -- empty matches: the old versions take one right after another match.
for _, c in ipairs { { "a,b,,c", "([^,]*)" }, { "abc", "%w*" }, { "abc def", "%a*" }, { "abc", "" }, { "", "x*" }, { " a ", "%s*" }, { "abc", "b*" }, { "abc", "()" }, { "aXb", "%f[%u]" } } do
  local r = {} for a in c[1]:gmatch(c[2]) do r[#r + 1] = tostring(a) end print(c[1], c[2], #r, table.concat(r, ";"), c[1]:gsub(c[2], "<%0>")) print(c[1]:gsub(c[2], "-", 2)) end
end
do -- methods of files: found in compiled code, missing, replaced, through `__index` functions, and on what is no file.
  local name = os.tmpname() local f = io.open(name, "w") local function w(f, s) f:write(s) return f end for i = 1, 300 do w(f, i % 7 .. "\n") end f:close()
  local f, n = io.open(name), 0 local function r(f) return f:read("*l") end for i = 1, 200 do n = n + r(f) end print(("%d"):format(n))
  local function m(o) return o:extra(2) end local mt = getmetatable(f) local old = mt.__index
  local e for i = 1, 200 do local ok, x = pcall(m, f) e = ok end print(e) mt.extra = function(s, x) return x * 3 end if type(old) == "table" then old.extra = mt.extra end
  local s = 0 for i = 1, 200 do s = s + m(f) end print(("%d"):format(s)) mt.__index = function(t, k) return function(_, x) return #k + x end end
  for i = 1, 200 do s = s + m(f) end print(("%d"):format(s)) mt.__index = old old.extra = nil mt.extra = nil
  local t = { extra = function(_, x) return x end } for i = 1, 200 do s = s + m(i % 2 == 0 and t or setmetatable({}, { __index = t })) end print(("%d"):format(s)) string.extra = function(a, x) return #a + x end
  for i = 1, 200 do s = s + m(i % 3 == 0 and "abc" or t) end print(("%d"):format(s)) string.extra = nil for _, v in pairs { 1, true } do print(pcall(m, v) == false) end
  f:close() local k = 0 for i = 1, 200 do if not pcall(r, f) then k = k + 1 end end print(("%d"):format(k)) os.remove(name)
end
do -- built-in functions with machine code of their own, in functions and as a last argument, with all kinds of arguments.
  local function all(f, ...) local r = {} for _, v in ipairs { ... } do for k = 1, 2 do local ok, x = pcall(f, v) r[#r + 1] = ok and tostring(x):gsub("0x%x%x%x%x%x+", "at") or "error" end end return table.concat(r, " ") end
  local mt = { __tostring = function() return "OBJ" end, __index = function() return "deep" end, __metatable = "locked" } local o, plain, open = setmetatable({}, mt), {}, setmetatable({ a = 1 }, { __index = { b = 2 } })
  local function id(...) return ... end local tostring, tonumber, getmetatable, rawget = tostring, tonumber, getmetatable, rawget local rep, char, upper, lower = string.rep, string.char, string.upper, string.lower
  local fs = { function(x) return tostring(x) end, function(x) local y = tostring(x) return y .. "!" end, function(x) return (id(tostring(x))) end, function(x) local y = tonumber(x) return y end, function(x) return id(tonumber(x)) end,
    function(x) local y = char(x) return #y .. y:byte() end, function(x) local y = rep(x, 3) return y end, function(x) if type(x) == "number" and x > 1e9 then x = 0 end local y = rep("ab", x) return #y end, function(x) return id(x:rep(2)) end, function(x) return upper(x) end, function(x) local y = lower(x) return y end, function(x) return x:upper():lower() end,
    function(x) local m = getmetatable(x) return type(m) == "table" and "table" or m end, function(x) return type(id(getmetatable(x))) end, function(x) local y = rawget(open, x) return y end, function(x) return rawget(x, "a") end, function(x) return rawget(x, "b") end }
  local strs = { "", "x", "Hello, World", "éÀß@[`{", ("aZ"):rep(40), "12", " 7 ", "-3", "1.5", "-0.25", ".5", "5.", "0x1F", "1e3", "12a", "1 2", "- 1", "123456789012345", "1234567890123456", "99999999999999999999", "0.1", "3.14159265358979", "a", "b", "\0z", "nan", "inf" }
  for round = 1, 60 do for i, f in ipairs(fs) do local out = all(f, unpack and unpack(strs) or table.unpack(strs)) .. all(f, 0, 1, -1, 65, 255, 256, 3.5, -0.5, 1e15, 2^53, 1e100, 1/3, 123456.789) .. all(f, true, false, o, open) .. type(select(2, pcall(f, plain))) .. type(select(2, pcall(f, print))) .. tostring((pcall(f))) if round == 1 or round == 60 then print(i, out) end end end
  local list = setmetatable({ 10, nil, 30, true, [0] = "zero", [-1] = "minus", [100] = "far", [2^40] = "big", [1.5] = "half", [true] = "yes", s = "text" }, { __index = function() return "no" end }) local function raw(t, k) local v = rawget(t, k) return v end
  local got = {} for i = 1, 50 do got = {} for _, k in ipairs { 1, 2, 3, 4, 5, 0, -1, 100, 101, 2^40, 1.5, 3.0, true, false, "s", "t", raw } do got[#got + 1] = tostring(raw(list, k)):gsub("%.0$", "") end end print(table.concat(got, " "), pcall(raw, 1, 1) == false, pcall(raw, "s", 1) == false, raw(list, nil))
  local n = 0 local function p(f, ...) local ok, a, b = pcall(f, ...) return ok, a, b end for i = 1, 300 do local ok, a, b = p(function(...) return select("#", ...), (...) end, i, nil, nil) n = n + a + b if p(error, i) then n = -1 end if p(id) == true then n = n + 1 end end print(("%d"):format(n)) local function none(...) return pcall(...) end for i = 1, 200 do if not pcall(none) then n = n + 1 end end print(("%d"):format(n), none(id, 1, 2))
  local function three(a, b, c) return a, b, c end for i = 1, 200 do local ok, a, b = p(three, i) if b ~= nil then n = 0 end local q, x = p(three, 1, 2, 3, 4, 5) end print(("%d"):format(n)) local seen = {} for i = 1, 30000 do local s = rep(char(i % 26 + 97), i % 9) .. tostring(i) seen[i % 100] = upper(s) end print(seen[0], seen[57]) collectgarbage()
  if debug.setmetatable then local function t(x) return tostring(x) end for i = 1, 100 do t(i) t(i + .5) end debug.setmetatable(1, { __metatable = "n" }) print(t(5), getmetatable(5)) debug.setmetatable(1, nil) print(t(5)) end
  tostring = function() return "mine" end print(fs[1](4), (fs[2](4)))
end
do -- patterns that skip to where they can match: nothing changed, everything changed, bad ones that are never reached, and gsub in gsub.
  local long = ("abcdefghij"):rep(30) local function g(...) local ok, a, b = pcall(string.gsub, ...) return ok and a or "error", ok and ("%d"):format(b) or "" end
  for i = 1, 40 do
    local out = { g(long, '[%c"\\]', "?"), g(long .. '"', '[%c"\\]', "\\%0"), g(long, "z[", ""), g(long, "j[", ""), g(long, "(((j", ""), g("x=1, y=22", "(%w+)=(%w+)", "%2=%1"), g("", "[a]", "x"), g("abc", "[a]", "x", 0), g("a.b.c", "%.", "%%"), g("((a)(b))c", "%b()", "-"), g("THE (quick) fox", "%f[%a]%a+", string.lower) }
    out[#out + 1] = (("a-b-c"):gsub("[-]", function(c) return (("x" .. c .. "y"):gsub("[-]", "+")) end)) out[#out + 1] = tostring(("a)b"):find(")")) .. tostring(("a]b"):find("]")) .. tostring(long:find("[xyz]")) .. tostring(long:match("[h-j]+", 12)) out[#out + 1] = select("#", ("k=v"):gsub("[k]", { k = false }))
    local n = 0 for a, b in ("k1=v1;k2=v2;;"):gmatch("([%w]+)=([%w]+)") do n = n + #a + #b end out[#out + 1] = n if i == 1 or i == 40 then print((table.concat(out, "|"):gsub(long, "L"))) end
  end
end
do -- strings of one byte: made in every way, through collections, and as keys.
  local all = {} for i = 0, 255 do all[i + 1] = string.char(i) end local s, set = table.concat(all), {} for i = 1, 256 do set[all[i]] = i end
  local function walk(s) local n, h = 0, 0 for i = 1, #s do local c = s:sub(i, i) if set[c] ~= i then n = n + 1 end h = (h * 7 + set[c]) % 1000003 end return n, h end
  local function one(s, i) return (s:sub(i, i)) end local function part(s, i, j) return s:sub(i, j) end local kept = {}
  for r = 1, 30 do local n, h = walk(s) for i = 1, 256 do kept[i] = one(s, i) if set[kept[i]] ~= i or part(s, i, i) ~= all[i] or #part(s, i, i + 1) ~= math.min(2, 257 - i) then n = n + 1 end end
    if r % 10 == 0 then collectgarbage() print(n, h, kept[66] .. s:sub(67, 67), one("", 1) == "", one("abc", -1), part("abc", 2, 1) == "", s:sub(98):match("."), ("%c"):format(100), ("x,y"):gsub("[,]", ";")) end end
  local t = {} for w in ("a b c a"):gmatch("%a") do t[w] = (t[w] or 0) + 1 end print(t.a, t.b, t.c, ("a"):rep(1), ("A"):lower(), (tostring(7)), table.concat({ "", "z" }))
end
do -- entries that loops clear: the ends of lists, holes, two names for one list, fields, other keys, and what is known afterwards.
  local function stack(n) local s, h = {}, 0 for i = 1, n do s[#s + 1] = i if i % 3 == 0 then h = (h * 7 + s[#s]) % 1000003 s[#s] = nil end end return #s, h end print(stack(1000))
  local function queue(n) local q, a, b, h = {}, 1, 0, 0 for i = 1, n do b = b + 1 q[b] = i if i % 2 == 0 then h = h + q[a] q[a] = nil a = a + 1 end end return a, b, h, q[a], q[a - 1] == nil end print(queue(1000))
  local function drain(n) local s = {} for i = 1, n do s[i] = i end local h = 0 for i = n, 1, -1 do h = (h * 3 + s[i] + #s) % 1000003 s[i] = nil if s[i] ~= nil then h = -1 end end return #s, h, next(s) end print(drain(900))
  local function refill(n) local s, h = {}, 0 for i = 1, n do s[i] = i end for r = 1, 5 do for i = n, n / 2 + 1, -1 do s[i] = nil end h = h + #s for i = n / 2 + 1, n do s[i] = i + r end h = h + #s end return ("%d"):format(h) end print(refill(400))
  local function two(a, b, n) local h = 0 for i = 1, n do a[i] = i b[i] = nil if a[i] == nil then h = h + 1 else h = h + 1000 end a[i] = i h = h + #b end return h, #a, #b end print(two({}, {}, 300)) local t = {} print(two(t, t, 300))
  local function middle(n) local s = {} for i = 1, n do s[i] = i end for i = 2, n, 2 do s[i] = nil end local c = 0 for i = 1, n do if s[i] == nil then c = c + 1 s[i] = -i end end local h = 0 for i, v in ipairs(s) do h = h + v end return c, h, #s end print(middle(500))
  local function field(n) local o, c = { a = 1, b = 2 }, 0 for i = 1, n do o.b = nil if o.b == nil then c = c + 1 end o.b = i if i % 5 == 0 then o.a = nil if not o.a then c = c + 1 end o.a = i end end return c, o.a, o.b end print(field(500))
  local function keys(n) local seen, c = {}, 0 for i = 1, n do local k = "k" .. i % 9 if seen[k] then seen[k] = nil c = c + 1 else seen[k] = i end end local left = 0 for _ in pairs(seen) do left = left + 1 end return c, left end print(keys(1000))
  local function walk(n) local t, c = {}, 0 for i = 1, n do t["x" .. i] = i t[i] = i end for k, v in pairs(t) do if v % 2 == 0 then t[k] = nil c = c + 1 end end local left = 0 for k, v in pairs(t) do left = left + v end return c, ("%d"):format(left) end print(walk(400))
  local log = {} local m = setmetatable({}, { __newindex = function(t, k, v) log[#log + 1] = tostring(v) rawset(t, k, v) end, __index = function(t, k) return "none" end })
  local function meta(n) local h = 0 for i = 1, n do m.x = i m[1] = i h = h + m.x + m[1] m.x = nil m[1] = nil if m.x == "none" and m[1] == "none" then h = h + 1 end end return h end print(meta(300), #log, log[1], log[#log])
  local function far(n) local t, c = {}, 0 for i = 1, 50 do t[i * 1000] = i end for r = 1, n do local k = (r % 50 + 1) * 1000 if t[k] then c = c + 1 t[k] = nil else t[k] = r end end return c end print(far(700))
  local function visit(t, seen) if seen[t] then return 0 end seen[t] = true local n = 1 for i = 1, #t do n = n + visit(t[i], seen) end seen[t] = nil return n end local tree = {} for i = 1, 200 do tree[i] = { {}, {} } end print(visit(tree, {}), visit(tree, {}))
  local co = coroutine.wrap(function() local s = {} for i = 1, 300 do s[i] = {} s[i] = nil if i % 50 == 0 then collectgarbage() coroutine.yield(#s) end end return "end" end) print(co(), co(), co(), co(), co(), co(), co())
  local wide = { 1 << 60 } print(wide[1], stack(1000)) print(drain(900)) print(refill(400)) print(middle(500)) -- now all lists are of the wide kind
end
do -- tables that loops make and keep: in lists, fields and upvalues, with too few free ones, in themselves, and with collections in between.
  local kept, by, up = {}, {}, nil
  local function fill(n) local h = 0 for i = 1, n do kept[i] = { i, i * 2, "v" .. i % 5 } by["k" .. i % 20] = { x = i, y = { i } } up = { up and up[1], i } h = (h * 3 + kept[i][2] + by["k" .. i % 20].y[1] + up[2]) % 1000003 end return h end print(fill(3000))
  collectgarbage() local h = 0 for i = 1, #kept do h = (h * 7 + kept[i][1] + kept[i][2] + #kept[i][3]) % 1000003 end print(#kept, h, by.k7.x, by.k7.y[1], up[2], up[1])
  local function heap(n) local q, m = {}, 0 for i = 1, n do m = m + 1 q[m] = { (i * 7919) % 1009, i } if i % 3 == 0 then local t = q[m] q[m] = nil m = m - 1 h = (h * 3 + t[1] + t[2]) % 1000003 end end return #q, m, h end print(heap(3000))
  local function selfs(n) for i = 1, n do local t = {} t.y = t if #kept > 5000 then kept = nil end end for i = 1, n do local a = {} local b = { a, i } a.b = b up = a end return up.b[1] == up, up.b[2] end print(selfs(600))
  local function grow(n) local c = 0 for i = 1, n do local t = { i } t[2] = i + 1 t[3] = i t.x = i t.z = t kept[i % 50 + 1] = t if t.z == t and #t == 3 then c = c + 1 end end return c, kept[7][1], kept[7].x end print(grow(1000))
  local function gc(n) local c = 0 for i = 1, n do local t = { i, { i } } kept[i % 9 + 1] = t if i % 200 == 0 then collectgarbage(i % 400 == 0 and "collect" or "step") end if kept[(i - 1) % 9 + 1] == t then c = c + 100 end c = c + kept[i % 9 + 1][2][1] end return ("%d"):format(c) end print(gc(2500))
  local co = coroutine.wrap(function() for i = 1, 400 do up = { i, x = up } if i % 100 == 0 then up.x = nil coroutine.yield(up[1]) end end end) print(co(), co(), co(), up[1], up.x)
end
do -- objects that loops make and keep: operators on them, metatables that change on the way, protected, weak and with `__gc`, and collections.
  local V = {} V.__index = V V.__add = function(a, b) return setmetatable({ x = a.x + b.x }, V) end V.__eq = function(a, b) return a.x == b.x end V.__lt = function(a, b) return a.x < b.x end V.__call = function(s, n) return s.x + n end V.get = function(s) return s.x end
  local function new(x) return setmetatable({ x = x }, V) end local a, z, keep, log = new(0), new(1), {}, {}
  local function run(n) local c = 0 for i = 1, n do a.x = i % 100 local b = a + z keep[i % 16 + 1] = b if b < a then c = c + 1000 end if b == a then c = c + 1000 end if a < b then c = c + 1 end if keep[(i + 5) % 16 + 1] == b then c = c + 7 end c = c + b(1) + b:get() end return ("%d"):format(c) end
  print(run(16)) print(run(3000)) for i = 1, 16 do log[i] = keep[i].x .. (getmetatable(keep[i]) == V and "" or "?") end print(table.concat(log, " "))
  V.__lt = function(a, b) return a.x > b.x end print(run(700)) V.get = nil V.__index = function(t, k) return k == "get" and function(s) return s.x * 2 end or nil end print(run(700)) V.__eq = nil print(run(700))
  local W = { __index = { get = function() return 5 end } } local function either(n, m) local c = 0 for i = 1, n do local t = setmetatable({ x = i }, i % 3 == 0 and m or V) keep[i % 16 + 1] = t c = c + t:get() end return ("%d"):format(c) end print(either(900, W), either(900, V))
  local function chain(n) local top = new(0) for i = 1, n do local t = setmetatable({ x = i, up = top }, V) t.y = t.up.x top = t end local c = 0 while top.up do c = c + top.y top = top.up end return ("%d"):format(c) end print(chain(500))
  local function gc(n) for i = 1, n do keep[i % 16 + 1] = setmetatable({ x = i }, V) if i % 150 == 0 then collectgarbage(i % 300 == 0 and "collect" or "step") end end local c = 0 for i = 1, 16 do c = c + keep[i]:get() + #getmetatable(keep[i]) end return ("%d"):format(c) end print(gc(3000))
  local P = { __metatable = "no" } local function twice(n) local e = 0 for i = 1, n do local t = setmetatable({ i }, P) keep[i % 16 + 1] = t if i % 50 == 0 and not pcall(setmetatable, t, V) then e = e + 1 end if getmetatable(t) ~= "no" then e = e + 1000 end end return e end print(twice(600))
  local function again(n, m) local c = 0 for i = 1, n do local t = setmetatable({ x = i }, V) setmetatable(t, m) keep[i % 16 + 1] = t if getmetatable(t) == m then c = c + 1 end end return c end print(again(400, W), pcall(again, 400, V), (pcall(function() for i = 1, 300 do local t = setmetatable({ i }, i < 290 and V or P) keep[1] = t setmetatable(t, V) end end)))
  local M = {} local function weak(n) for i = 1, n do keep[i % 16 + 1] = setmetatable({ x = {} }, M) end end weak(500) M.__mode = "v" weak(500) collectgarbage() local c = 0 for i = 1, 16 do if keep[i].x == nil then c = c + 1 end end print(c)
end
do -- fields of outer tables and globals that loops write: new ones, cleared ones, other types, a variable that gets another table, and `__newindex`.
  local o, p, log = { x = 0 }, { x = 5 }, {} gx, gy = 0, nil
  local function run(n) for i = 1, n do o.x = o.x + i gx = gx + o.x % 7 if i % 90 == 0 then o, p = p, o end end return ("%d %d %d"):format(o.x, p.x, gx) end print(run(1000), run(77))
  local function kinds(n) local c = 0 for i = 1, n do gy = i % 5 == 0 and "s" or i % 7 == 0 and { i } or i if type(gy) == "number" then c = c + gy elseif type(gy) == "table" then c = c + #gy end o.k = gy if i % 11 == 0 then gy = nil o.k = nil end if gy ~= o.k then c = -1 end end return c end print(kinds(900), type(gy), type(o.k))
  local function fresh(n) for i = 1, n do o = { x = i } o.y = i * 2 o.z = o p.last = o end return o.z == o, p.last.y end print(fresh(500))
  local m = setmetatable({}, { __newindex = function(t, k, v) log[#log + 1] = k .. tostring(v) end }) local function meta(n) for i = 1, n do m.x = i end return #log, log[n], rawget(m, "x") end print(meta(300))
  local function swap(n) local c = 0 for i = 1, n do gx = i if i == n - 20 then setmetatable(_G, { __newindex = function(t, k, v) rawset(t, k, v) c = c + 1 end }) end if i == n - 10 then gx = nil end if i > n - 5 then gnew = i end end setmetatable(_G, nil) return c, gx, gnew end print(swap(400)) gx, gy, gnew = nil
  local none local function bad(n) local t = { x = 1 } none = t for i = 1, n do if i == n then none = nil end none.x = i end end print((pcall(bad, 300)))
end
do -- nil stored where there may be nothing: lists, their ends, fields, other keys, tables that are not made, and `__newindex`.
  local function list(n) local t, h = {}, 0 for i = 1, 64 do t[i] = i end for i = 1, n do local v = nil if i * i % 7 < 3 then v = i end t[i % 64 + 1] = v if t[i % 64 + 1] ~= v then h = -1e9 end if i % 64 == 0 then for j = 1, 64 do h = (h * 3 + (t[j] or 1)) % 1000003 end end end return ("%d"):format(h) end print(list(3000))
  local function ends(n) local t, h = {}, 0 for i = 1, n do for j = 1, 6 do t[j] = i end for j = 8, i % 7, -1 do if j > 0 then t[j] = nil end end h = (h * 3 + #t) % 1000003 t[#t + 1] = i h = (h * 3 + #t) % 1000003 end return ("%d"):format(h) end print(ends(900))
  local function other(n) local t, c = { 1, 2, 3 }, 0 for i = 1, n do t[i + 100] = nil t["k" .. i % 9] = nil t[t] = nil t.x = nil t[-1] = nil if i == n - 50 then t.x = 1 t[-1] = 2 t.k3 = 3 t[t] = 4 end for k in pairs(t) do c = c + 1 end end return c end print(other(400))
  local function new(n) local c = 0 for i = 1, n do local t = { x = i } t.y = nil if t.y == nil then c = c + t.x end t.z = i t.y = i if t.y then c = c + 1 end end return ("%d"):format(c) end print(new(500))
  local log = 0 local m = setmetatable({}, { __newindex = function(t, k, v) log = log + (v == nil and 1 or 100) end }) local function meta(t, n) for i = 1, n do t.x = nil t[i % 5 + 1] = nil t["a" .. i % 3] = nil end return log end print(meta({}, 300), meta(m, 300), meta({ 1, 2, 3 }, 300))
  local function late(n) local t = {} log = 0 for i = 1, n do t.x = nil t[1] = nil t[50] = nil if i == n - 10 then setmetatable(t, getmetatable(m)) end end return log end print(late(500))
end
do -- new number keys: in the hash part, moving to the list, past a cleared end, two names, metatables, and large numbers.
  local function fill(n, m, a) local t, c, h = {}, 0, 0 for i = 1, n do local k = i * a % m if not t[k] then t[k] = i c = c + 1 else h = (h * 3 + t[k]) % 1000003 end end for i = 0, m do h = (h * 3 + (t[i] or 1)) % 1000003 end return ("%d %d"):format(c, h) end print(fill(3000, 1009, 7919), fill(3000, 4001, 31), fill(3000, 1000003, 7919), fill(2000, 50, 7))
  local function two(n) local t, h = {}, 0 local u = t for i = 1, n do local k = i * 611 % 1777 + 5000 t[k] = i u[k] = i + 1 h = (h * 3 + t[k]) % 1000003 t[k + 1] = nil if t[k + 1] == nil then h = h + 1 end end local c = 0 for _ in pairs(t) do c = c + 1 end return ("%d %d"):format(c, h) end print(two(2500))
  local function list(n) local t, h = {}, 0 for i = n, 1, -1 do t[i] = i end for i = 1, n do t[#t + 1] = i t[-i] = i h = (h * 3 + #t + t[-i]) % 1000003 end return ("%d"):format(h) end print(list(700))
  local function kinds(n) local t, o, h = {}, { 7 }, 0 for i = 1, n do local k = i * 100 t[k] = i % 3 == 0 and "s" .. i or i % 3 == 1 and i + 0.5 or o if i % 90 == 0 then collectgarbage() end end for i = 1, n do local v = t[i * 100] h = (h * 3 + (type(v) == "string" and #v or type(v) == "table" and v[1] or v * 2)) % 1000003 end return ("%d"):format(h) end print(kinds(600))
  local function late(n) local t, c = {}, 0 for i = 1, n do if i == n - 20 then setmetatable(t, { __newindex = function(_, k, v) c = c + v end }) end t[i * 1000] = i end return ("%d"):format(c), t[(n - 21) * 1000], t[n * 1000] end print(late(900))
  local function large(n) local t, h = {}, 0 for i = 1, n do local k = i * 77 t[k] = i > n - 9 and 2 ^ 50 + i or i h = (h * 3 + t[k] % 1000) % 1000003 end return ("%d"):format(h) end print(large(900))
end
do -- entries of the hash part that are cleared and filled again, looked at with `next` too.
  local function again(n) local t, h = {}, 0 for i = 1, 40 do t[i * 100] = i end for i = 1, n do local k = i * i % 41 * 100 t[k] = i % 3 ~= 0 and i or nil h = (h * 3 + (t[k] or 5)) % 1000003 if i % 50 == 0 then for _, v in pairs(t) do h = (h + v) % 1000003 end end end return ("%d"):format(h) end print(again(3000))
  local function both(n) local t, h = { [500] = 1 }, 0 local u = t for i = 1, n do t[500] = nil local a = next(t) == nil u[500] = i local b = next(t) == 500 t[600] = i h = h + (a and 1 or 0) + (b and 1 or 0) + u[500] t[600] = nil end return ("%d"):format(h) end print(both(900))
end
do -- a cleared list that is filled again while the hash part has the key after its end: no key may be there twice.
  local s, c = 0, 0 for n = 14, 400, 8 do
    local f = (loadstring or load)("local a, n = {}, ... for i = 1, n do a[1] = nil if i % 2 == 0 then a[i % 4 + 1] = i end end return a")
    for r = 1, 3 do local k, m = 0 for k in next, f(n) do s = s + k c = c + 1 if c > 9999 then break end end end
  end print(s, c)
end
do -- `..` outside loops of its own: all kinds of parts, metamethods, errors, collections, and many parts.
  local function j(a, b) return a .. b end local function k(a, b, c) return a .. "-" .. b .. ":" .. c end local function own(a) local x = "<" .. a local y = x .. ">" return x, y end
  local function many(a, b) return a .. b .. a .. b .. a .. b, a .. b .. a .. b .. a .. b .. a .. b end
  local m = setmetatable({}, { __concat = function(x, y) return (type(x) == "table" and "T" or x) .. (type(y) == "table" and "T" or y) end })
  local h, n = 0, 0 local vals = { "a", "", 7, -12, 0.5, "long text of more than eight", m, 123456789012, 1e15 + 0.5, ("x"):rep(300) }
  for r = 1, 40 do for i = 1, #vals do for l = 1, #vals do for _, s in ipairs { j(vals[i], vals[l]), (k(vals[l], vals[i], r)), (select(2, own(vals[l]))) } do n = n + #s h = (h * 31 + #s + (s:byte(r % (#s + 1) + 1) or 1)) % 1000003 end end end end print(n, h)
  local keep = {} for r = 1, 30000 do keep[r % 50 + 1] = j("t", r) .. j(r, "u") if r % 9000 == 0 then collectgarbage() end end print(keep[1], keep[50], many("p", 3))
  for _, v in ipairs { true, print, {} } do for r = 1, 60 do pcall(j, "a", v) end print((select(2, pcall(j, "a", v))), (select(2, pcall(j, v, 1)))) end
end
do -- `string.format` in itself, after an error, and `%q` with every byte.
  local o = setmetatable({}, { __tostring = function() return ("<%s|%d>"):format("in", 5) end }) local all = {} for i = 0, 255 do all[i + 1] = string.char(i) .. (i % 3 == 0 and "7" or "") end
  local q = ("%q"):format(table.concat(all)) local h = 0 for i = 1, #q do h = (h * 31 + q:byte(i)) % 1000003 end print(#q, h, ("%q %q"):format("", 'a"b\\c'))
  for i = 1, 3 do print(("%s-%d-%s-%5d|%x%c%%"):format("a", i, tostring(o), i, 255, 65), pcall(string.format, "%d %d", 1), (("%s"):rep(4)):format(tostring(o), ("%d"):format(i), "", ("x"):rep(20))) end
  print(pcall(string.format, "%"), pcall(string.format, "%y", 1), pcall(string.format, "%10q", "x"))
end
do -- objects with 5 to 8 fields, some of them nil; `...` passed on by a tail call; assert with an open list; joins of the same strings
  local mt = { __index = function(_, k) return "no " .. k end }
  local function new(a, b, c, d, e) local r = { a = a, b = b, c = c, d = d, e = e } return setmetatable(r, mt) end
  local function big(i) return { a = i, b = nil, c = i, d = nil, e = i, f = nil, g = i % 2 == 0 and i or nil, h = "h" } end
  local function pass(...) return new(...) end
  local function sum(...) local n, s = select("#", ...), 0 for i = 1, n do s = s + (select(i, ...) or 0) end return n, s end
  local function on(...) return sum(...) end
  local function two(i) if i % 3 == 0 then return end return i, i + 1 end
  local function first(...) return on(two(...)) end
  local function check(i, ...) assert(i > 0, two(i)) local x = assert(i, two(i)) assert(...) return x end
  local keep, count, n, s = {}, 0, 0, 0
  for i = 1, 3000 do
    local o = i % 7 == 0 and pass(i) or i % 5 == 0 and pass(i, nil, 3, nil, 5, 6, 7) or pass(i, 2, 3)
    keep[i % 50 + 1] = o
    if o.a ~= i or (i % 7 == 0 and o.b ~= "no b") then print("wrong", i) end
    for k in pairs(o) do count = count + 1 end
    for k, v in pairs(big(i)) do count = count + (v == "h" and 1 or 2) end
    local x, y = on(two(i)) n = n + x s = s + y x, y = first(i) n = n + x s = s + y
    s = s + check(i, i, "m")
    if i % 1000 == 0 then collectgarbage() end
  end
  print(count, n, s, on(), select("#", on(two(3))))
  print(pcall(check, 1), pcall(check, 1, nil, "why"), pcall(check, 1, false))
  local t = {} for i = 1, 230 do t[i] = i end
  local unpack = table.unpack or unpack
  for i = 1, 300 do local a, b = on(unpack(t, 1, i % 230 + 1)) n = n + a s = s + b end
  print(n, s)
  -- numbers are no strings, whatever their bits are
  local p, seen = {}, {} for i = 1, 40 do p[i] = "p" .. i end
  local bad = 0
  for r = 1, 60 do
    for i = 1, 40 do
      local a, b, c, d = p[i] .. p[41 - i], p[i] .. i, i .. p[i], i .. i
      if a ~= "p" .. i .. "p" .. 41 - i or b ~= "p" .. i .. i or c ~= i .. "p" .. i or d ~= tostring(i) .. tostring(i) then bad = bad + 1 end
      for k = 1, 400 do local v = k .. p[i] if v ~= tostring(k) .. "p" .. i then bad = bad + 1 end end
    end
    if r % 20 == 0 then collectgarbage() end
  end
  print(bad)
end
do
-- insert and remove at every place of lists of every small length, against a plain model
local function check(big)
  local bad, h = 0, 0
  for n = 0, 40 do for p = 1, n + 1 do
    local t, m = {}, {}
    local function v(i) local k = i % 6 if k == 0 then return i elseif k == 1 then return i + 0.5 elseif k == 2 then return "s" .. i elseif k == 3 then return i % 4 == 1 elseif k == 4 then return -i end return check end
    for i = 1, n do t[i] = v(i) m[i] = t[i] end
    if big then t[1] = big m[1] = big end
    table.insert(t, p, "new") for i = #m, p, -1 do m[i + 1] = m[i] end m[p] = "new"
    if #t ~= #m then bad = bad + 1 end for i = 1, #m + 2 do if t[i] ~= m[i] then bad = bad + 1 end end
    local q = (p * 7) % #m + 1 local a, b = table.remove(t, q), m[q] for i = q, #m do m[i] = m[i + 1] end
    if a ~= b or #t ~= #m then bad = bad + 1 end for i = 1, #m + 2 do if t[i] ~= m[i] then bad = bad + 1 end end
    while #t > 0 do local x, y = table.remove(t, 1), m[1] for i = 1, #m do m[i] = m[i + 1] end if x ~= y or #t ~= #m or t[1] ~= m[1] or t[#t] ~= m[#m] then bad = bad + 1 end end
    t[1] = 1 h = h + #t
  end end
  return bad, h
end
print(check()) print(check(2 ^ 53 * 4)) print(check(9007199254740993))
local t = {} for i = 1, 9 do t[i] = i end t[4] = nil table.insert(t, 2, "x") table.remove(t, 1) print(t[1], t[2], t[3], t[4], t[8], t[9])
local q, s = {}, 0 for i = 1, 5000 do q[#q + 1] = i if i % 3 == 0 then s = s + table.remove(q, 1) * i end if i % 500 == 0 then collectgarbage() end end print(#q, s)
end
do -- closures made anew on each call of the function with the loop, which calls them
  local total, scale = 0, 3
  local function counter(start) local c = start return function(x) c = c + x return c end end
  local function run(k, n, fixed)
    local s, odd, name = 0, false, "r" .. k
    local function add(i) s = s + i * scale + fixed odd = not odd return odd end
    local function note(i) if add(i) then total = total + 1 end return #name end
    local out = 0
    for i = 1, n do out = out + note(i) end
    local i = 0 while i < n do i = i + 1 add(i) end
    return s, out
  end
  local h = {}
  for k = 1, 80 do
    if k == 40 then scale = 5 end
    local a, b = run(k, 30 + k % 7 * 20, k % 4)
    h[#h + 1] = a * 7 + b
  end
  print(total, table.concat(h, " "))
  -- Other variables each time, and at times another function in the same place.
  local fs = {} for k = 1, 60 do fs[k] = k % 13 == 0 and function(x) return -x end or counter(k) end
  local r = 0
  for round = 1, 4 do for k = 1, 60 do local f = fs[k] for i = 1, 70 do r = (r + f(i)) % 1000003 end end end
  print(r)
  if debug.upvaluejoin then
    local function make(v) local n = v return function() n = n + 1 return n end end
    local one, two, sum = make(0), make(1000000), 0
    for k = 1, 60 do
      if k == 30 then debug.upvaluejoin(one, 1, two, 1) end
      local function get() return one() end
      for i = 1, 70 do sum = sum + get() end
    end
    print(sum)
  end
end
do -- `string.find` without patterns, in loops and in the functions that they call
  local subjects = { "", "a", "abcabc", "City, \"q\" 12", "aaaab", "x%.y^$", "\0a\0b", ("ab"):rep(40) .. "c" }
  local needles = { "", "a", "b", "ab", "abc", "\"", ", ", "c", "zz", "\0a", "aab", "%%", ".", "^", "a.c", "b$", "y^", "%a" }
  local function one(s, p) local i = s:find(p) return i end
  local function two(s, p) local i, j = s:find(p) return i, j end
  local function from(s, p, k) local i, j = s:find(p, k) return i, j end
  local function plain(s, p, k) local i, j = s:find(p, k, true) return i, j end
  local out, h = {}, 0
  local function add(...) for n = 1, select("#", ...) do h = (h * 31 + (select(n, ...) or -7)) % 1000003 end end
  for round = 1, 3 do
    for _, s in ipairs(subjects) do
      for _, p in ipairs(needles) do
        for n = 1, 40 do
          add(one(s, p)) add(two(s, p)) add(plain(s, p, n % 25 - 12))
          add(from(s, p, n % 25 - 12))
          local i, j = s:find(p, n % 9 - 4, true) add(i, j)
          if s:find(p, 1, true) then h = h + 1 end
        end
        out[#out + 1] = h
      end
    end
    print(round, h, #out, table.concat(out, " ", #out - 20))
  end
  -- Another function called `find` in the same place, and arguments of other types.
  local t = { find = function(_, p) return p .. "!" end }
  for i = 1, 100 do h = h + #tostring(one(i % 2 == 0 and t or "xyz", "y")) + #tostring((one("1234321", tostring(i % 3)))) end
  print(h)
end
do -- metamethods in functions that are pasted into recursive callers
  local V = {}
  V.__lt = function(a, b) return a.x < b.x end
  V.__le = function(a, b) return a.x <= b.x end
  V.__eq = function(a, b) return a.x % 7 == b.x % 7 end
  V.__add = function(a, b) return (type(a) == "table" and a.x or a) + (type(b) == "table" and b.x or b) end
  V.__sub = function(a, b) return setmetatable({ x = a.x - (type(b) == "table" and b.x or b) }, V) end
  V.__concat = function(a, b) return "<" .. (type(a) == "table" and a.x or a) .. (type(b) == "table" and b.x or b) .. ">" end
  local vs = {} for i = 1, 37 do vs[i] = setmetatable({ x = i * 11 % 37 }, V) end
  local function lt(a, b) return a < b end
  local function le(a, b) if a <= b then return 1 end return 0 end
  local function eq(a, b) return a == b end
  local function add(a, b) return a + b end
  local function sub(a, b) local c = a - b return c.x end
  local function go(i, n, mix)
    if i > n then return 0 end
    local a, b = vs[i % 37 + 1], vs[i % 31 + 1]
    if mix and i % 50 == 0 then a, b = a.x, b.x end
    local r = 0
    if lt(a, b) then r = 1 end
    r = r * 3 + le(a, b)
    if eq(a, b) then r = r + 100 end
    r = r + add(a, b) + add(i, 2)
    if type(a) == "table" then r = r + sub(a, b) + add(a, 1) + add(1.5, b) + #(a .. b) end
    return r % 100003 + go(i + 1, n, mix)
  end
  local out = {}
  for k = 1, 60 do out[#out + 1] = go(1, 40 + k % 9 * 10, k > 30) end
  print(table.concat(out, " "))
  -- An error from a metamethod that pasted code asked for has the same frames.
  local function boom(i) if i == 0 then return lt(vs[1], {}) end return (boom(i - 1)) end
  for i = 1, 200 do local ok, e = pcall(boom, i % 6) if i % 50 == 0 then print(ok, (tostring(e):gsub("^.-:%d+: ", ""):gsub("table: %x+", "table"))) end end
end
do -- nil stored where there is nothing, in a table with a metatable
  local C = {} C.__index = C
  local function mk(i) local t = setmetatable({ id = i }, C) if i % 3 == 0 then t.a = i end return t end
  local ts = {} for i = 1, 300 do ts[i] = mk(i) end
  local log = 0
  local function reset() for _, t in ipairs(ts) do t.a, t.b = nil, nil t.c = nil end end
  local s = 0
  for round = 1, 30 do
    reset()
    for i, t in ipairs(ts) do if t.a or t.b or t.c then s = s + 1000000 end if (i + round) % 5 == 0 then t.a = round elseif (i + round) % 11 == 0 then t.c = i end end
    for _, t in ipairs(ts) do s = s + (t.a or 0) + (t.c or 0) end
    if round == 10 then C.__newindex = function(t, k, v) log = log + 1 rawset(t, k, v) end end
    if round == 20 then C.__newindex = nil setmetatable(ts[7], { __newindex = function() log = log + 1000 end }) end
  end
  print(s, log)
end
do -- a field that is nowhere, along `__index` tables that end at a metatable without `__index`
  local Base = setmetatable({}, { __call = function(self, i) return setmetatable({ i = i }, self) end })
  Base.__index = Base
  local Mid = setmetatable({}, Base) Mid.__index = Mid
  local os_ = {} for i = 1, 50 do os_[i] = i % 2 == 0 and Base(i) or setmetatable({ i = i }, Mid) end
  local out = {}
  for round = 1, 12 do
    local s = 0
    for k = 1, 20 do for i, o in ipairs(os_) do
      if o.missing then s = s + 1000 + (tonumber(o.missing) or 0) end
      if o.other == nil then s = s + o.i end
    end end
    out[#out + 1] = s
    if round == 3 then getmetatable(Base).__index = { missing = 7 } end
    if round == 6 then getmetatable(Base).__index = nil end
    if round == 8 then Base.missing = 3 end
    if round == 10 then Base.missing = nil getmetatable(Base).__index = function(_, k) if k == "other" then return 1 end end end
  end
  print(table.concat(out, " "))
end
do -- keys added to objects with a metatable, with and without `__newindex`
  local C = {} C.__index = C
  local log = 0
  local objs = {} for i = 1, 200 do local o = setmetatable({ a = 1, b = 2, c = 3, d = 4, e = 5, f = 6, g = 7, h = 8, i = 9 }, C) objs[i] = o end
  local s = 0
  for round = 1, 24 do
    local function put(o, v) o.y = v o.a = nil o.a = v % 5 o["z" .. round] = v end
    for i, o in ipairs(objs) do put(o, i + round) s = s + o.y + o.a + (o["z" .. round] or 0) end
    local key = "k" .. round
    for i, o in ipairs(objs) do o[key] = i o.x = round o.a = nil o.a = i % 5 end
    for i, o in ipairs(objs) do s = s + o[key] + o.x + o.a end
    if round == 8 then C.__newindex = function(t, k, v) log = log + 1 rawset(t, k, v + 1) end end
    if round == 16 then C.__newindex = nil setmetatable(objs[3], { __newindex = function() log = log + 1000 end, __index = function() return 0 end }) end
  end
  print(s, log)
end
do -- `__newindex` that appears in a metatable after stores went past it, also through `rawset` and a weak table
  local M = {}
  local weak = setmetatable({}, { __mode = "k" })
  local function set(o, k, v) o[k] = v end
  local seen = 0
  for round = 1, 30 do
    for i = 1, 100 do local o = setmetatable({ q = 1, r = 2, s = 3, t = 4, u = 5 }, M) set(o, "q", nil) set(o, "q", round) set(o, "new" .. (i % 7), i) set(weak, o, i) seen = seen + (o.q or 0) end
    if round == 10 then M.__newindex = function(t, k, v) seen = seen + 100000 end end
    if round == 15 then M.__newindex = nil end
    if round == 20 then rawset(M, "__newindex", function(t, k, v) seen = seen + 7 rawset(t, k, v) end) end
    if round == 25 then M.__newindex = {} end
  end
  print(seen)
end
do -- substrings of all lengths, made in compiled functions
  local ssub = string.sub
  local function cut(s, i, j) local r = ssub(s, i, j) return r end
  local function from(s, i) local r = s:sub(i) return r end
  local s = "" for i = 1, 300 do s = s .. string.char(33 + i * 7 % 90) end
  local acc, keep = {}, {}
  for round = 1, 40 do
    local n = 0
    for i = 1, 290, 3 do
      local a = cut(s, i, i + (i + round) % 13)
      local b = from(s, i + round % 5)
      local c = cut(s, i, i - 1) .. cut(s, 1, 1) .. cut(s .. round, i, i + 40)
      n = (n + #a * 31 + #b + #c + a:byte(-1) + (b == s:sub(i + round % 5) and 1 or 0)) % 1000003
      if i % 17 == 0 then keep[#keep + 1] = a .. b:sub(1, 9) end
    end
    acc[#acc + 1] = n
    if round % 10 == 0 then collectgarbage() end
  end
  print(table.concat(acc, " "), #keep, keep[1], keep[#keep])
  for _, args in ipairs{ {0, 3}, {-5, -1}, {5, 3}, {1, 1000}, {301, 305}, {-1000, 2}, {2.0, 6.0} } do
    for i = 1, 30 do acc[i] = cut(s, args[1], args[2]) .. "|" .. from(s, args[1]):sub(1, 7) end
    print(args[1], args[2], acc[30])
  end
  print(pcall(cut, s, 1.5, 2), pcall(cut, nil, 1, 2))
  for i = 1, 200 do local t = cut(s, 1, 5 + i % 100) .. i; acc[i] = from(t, -12) end
  print(acc[1], acc[200], select("#", from(s, 2)))
end
do -- a branch that leaves a new table behind for the next round: really made when its trace goes back to the loop
  local out = {}
  for round = 1, 3 do
    local last, pair, deep, s, keep = {}, { 0, 0 }, {}, 0, {}
    for i = 1, 30000 do
      if i % 3 == 0 then last = {} end
      if i % 5 == 1 then pair = { i, i + round } end
      if i % 7 == 2 then deep = { at = i, sub = { i % 4 } } end
      if i % 11 == 3 then last = { n = i } pair = { last } end
      last.seen = (last.seen or 0) + 1
      s = (s + #pair + last.seen + (deep.at or 0) % 13 + (deep.sub and deep.sub[1] or 0)) % 1000003
      if i % 997 == 0 then keep[#keep + 1] = last keep[#keep + 1] = pair end
    end
    local t = 0 for _, k in ipairs(keep) do t = t + (k.seen or 0) + (k.n or 0) + #k end
    out[#out + 1] = s .. " " .. t .. " " .. #keep
  end
  print(table.concat(out, "; "))
  local function walk(n)
    local acc, vals = 0, {}
    for i = 1, n do
      if i % 4 == 0 then vals = {} elseif i % 4 == 1 then vals = { i } end
      vals[#vals + 1] = i
      acc = (acc + #vals + vals[1]) % 1000003
      if i % 512 == 0 then collectgarbage("step") end
    end
    return acc, #vals
  end
  for i = 1, 4 do print(walk(20000 + i)) end
end
do -- `string.char` of one byte in a loop, and out of range
  local char, byte = string.char, string.byte
  for round = 1, 3 do
    local t, s = {}, 0
    for i = 0, 4000 do t[#t + 1] = char((i * 7 + round) % 256) s = s + byte(t[#t]) end
    print(s, #table.concat(t), table.concat(t, "", 1, 300):byte(1, 20))
    local u = "" for i = 60, 90 do u = u .. char(i) end print(u)
    print(pcall(function() for i = 200, 300 do u = char(i) end end), #u)
    print(pcall(function() for i = 100, -100, -1 do u = char(i) end end), byte(u))
    for i = 1, 300 do u = char(65 + i % 3 + 0.0) end print(u, char(66.0), #char(0))
  end
end
do -- a function that calls what it is given, too often another one to paste, with calls as last arguments
  local ok, bit = pcall(require, "bit")
  local max, min, abs, floor = math.max, math.min, math.abs, math.floor
  local band, bor, rshift
  if ok then band, bor, rshift = bit.band, bit.bor, bit.rshift
  else band, bor, rshift = math.max, math.min, math.fmod end
  local fs = { function(x) return x + 1 end, function(x) return x * 2 end, function(x) return x - 3 end }
  local function z(ff, a, s)
    a = max(ff(a), min(a, abs(s - 40)))
    return bor(band(a, rshift(0xFFFFF, s % 7 + 1)), floor(abs(a / 7))) + max(s, min(a % 100, abs(s)))
  end
  local r = 0
  for i = 1, 200000 do r = (r + z(fs[i % 3 + 1], i % 9973, i % 61)) % 1000003 end
  print(r)
  for round = 1, 2 do
    local ok1, a = pcall(function() local t = 0 for i = 1, 3000 do t = t + z(fs[i % 3 + 1], i, i < 2990 and i % 61 or "x") end return t end)
    print(ok1, ok1 and a or tostring(a):find("attempt to perform arithmetic", 1, true) ~= nil)
    max = function(...) local a, b = ... return select("#", ...) + a + (b or 0) end
    r = 0 for i = 1, 20000 do r = (r + z(fs[i % 3 + 1], i % 9973, i % 61)) % 1000003 end print(r)
    max = math.max
  end
end
do -- `string.byte(s, i, i)` where one result is wanted, in loops and compiled functions
  local byte = string.byte
  local s = "héllo, wörld " .. string.char(0, 127, 128, 255)
  local n = #s
  local function at(t, i, j) local x = byte(t, i, j) return x end
  local r = 0
  for k = 1, 30000 do
    local i = k % n + 1
    local x = byte(s, i, i)
    local f = byte(s, i + 0.0, i + 0.0)
    r = (r + x + f * 3 + at(s, i, i) * 7) % 1000003
  end
  print(r)
  local seen = {}
  for k = -40, 40 do seen[#seen + 1] = tostring((byte(s, k, k))) .. "," .. tostring(at(s, k, k)) .. "," .. tostring(at(s, k, k + 1)) .. "," .. tostring(at(s, k, k - 1)) end
  print(table.concat(seen, " "))
  for round = 1, 3 do
    local m = 0 for k = 1, 2000 do local x = byte(s, k % (n + 3) + 1, k % (n + 3) + 1) m = m + (x or 1000) end print(m)
  end
end
do -- `string.byte` whose results all go to the next call, in loops
  local byte, char, select = string.byte, string.char, select
  local abc = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
  local function count(...) return select("#", ...) end
  for round = 1, 3 do
    local t, r = {}, 0
    for i = 1, 4000 do
      t[#t + 1] = char(byte(abc, i % 64 + 1))
      r = r + math.max(1, byte(abc, i % 61 + 1)) + count(byte(abc, i % 70 + 1)) + count(1, byte(abc))
    end
    print(r, table.concat(t):sub(-70))
  end
  print(pcall(function() for i = 1, 100 do local c = char(byte(abc, i)) end return "end" end))
  local m = 0 for i = -80, 80 do m = m + count(i, byte(abc, i)) end print(m)
end
do -- `table.concat` in loops: lists it takes and lists it leaves to the interpreter
  local big = { math.maxinteger or 2^62 }
  local concat, char = table.concat, string.char
  for round = 1, 3 do
    local t, s, n = {}, "", 0
    for i = 1, 3000 do
      t[1], t[2], t[3] = char(65 + i % 26), "-", char(97 + i % 26) .. i % 7
      s = concat(t) n = n + #s + #concat(t, ", ") + #concat(t, "") 
    end
    print(n, s, concat(t, "+"))
    local r = 0
    for i = 1, 2000 do
      local u = {}
      for k = 1, i % 6 do u[k] = "x" .. k end
      r = r + #concat(u, ":")
      if i % 97 == 0 then u[1] = i u[2] = 1.5 r = r + #concat(u) end
      if i % 89 == 0 then u.name = "n" r = r + #concat(u) end
      if i % 83 == 0 then setmetatable(u, { __index = function() return "?" end }) r = r + #concat(u, ",") end
    end
    print(r)
    local v = { "a", "b", "c" } v[3] = nil
    for i = 1, 200 do s = concat(v, i % 2 == 0 and "/" or "") end print(s)
    print(pcall(function() local w = { "a" } for i = 1, 200 do if i == 150 then w[2] = {} end s = concat(w) end end) == false, s)
    local e = {} for i = 1, 200 do s = concat(e, "z") end print(#s)
    local mix = {} for i = 1, 500 do mix[#mix + 1] = "ab" if #concat(mix) ~= 2 * i then print("bad", i) end end print(#concat(mix, "."))
  end
end
do -- a loop clears an entry, adds another key, and writes the cleared one again: the new one must not take its place
  local function sum(t) local s, c = 0, 0 for k, v in pairs(t) do c = c + 1 s = s + v + #tostring(k) end return c, s end
  local names = {} for i = 1, 900 do names[i] = "n" .. i end
  for size = 1, 12 do
    local t = {} for k = 1, size do t[k * 1000] = k end
    local u = {} for k = 1, size do u["k" .. k] = k end
    for i = 1, 300 do t[1000] = nil t[i * 7919] = i t[1000] = i + 0.5 end
    for i = 1, 300 do u.k1 = nil u[names[i]] = i u.k1 = i + 0.5 end
    print(size, sum(t)) print(size, sum(u))
  end
end
do -- a loop must not fill a cleared entry of the hash part once its key is the next one of the list
  local function run(a, b, n)
    for i = 1, n do
      if i % 2 == 0 then a[6] = i else b[10] = i / 2 end
      b[10] = "x"
      a.z = i
      a[i % 7 + 1] = i
      if i % 5 == 0 then a[5] = nil end
    end
  end
  for r = 1, 4 do
    local a, b = {}, { 1, 2, 3 } if r > 2 then b = a end
    run(a, b, r == 4 and 700 or 150)
    local c, s = 0, 0 for k, v in pairs(a) do c = c + 1 s = s + #tostring(k) * (v == "x" and 1 or v) if c > 20 then break end end
    print(r, c, s)
  end
end
do -- `table.insert(t, v)` in loops: lists, and what is not quite one
  local insert, concat = table.insert, table.concat
  local function show(t) local r = {} for k = 1, #t do r[#r + 1] = tostring(t[k]) end return #t .. ":" .. concat(r, ",", 1, math.min(#t, 12)) end
  for round = 1, 3 do
    local a = {} for i = 1, 3000 do insert(a, i * 2) end print(#a, a[1], a[1500], a[3000])
    local m = 0 for i = 1, 400 do local u = {} for k = 1, i % 40 do insert(u, k) end m = m + #u + (u[#u] or 0) end print(m)
    local h = { name = "x" } for i = 1, 300 do insert(h, i) end print(#h, h.name, h[300])
    local g = { 1, 2, 3 } g[5] = 5 g[4] = nil for i = 1, 200 do insert(g, i) end print(show(g))
    local w = {} w[3] = "c" w[2] = "b" for i = 1, 100 do insert(w, i) end print(type(w[50]))
    local holes = {} for i = 1, 500 do insert(holes, i) if i % 7 == 0 then holes[#holes - 1] = nil end if i % 11 == 0 then holes[#holes] = nil end end print(holes[1])
    local n = {} for i = 1, 200 do insert(n, i % 5 == 0 and nil or i) end print(show(n))
    local log = {} local p = setmetatable({}, { __newindex = function(t, k, v) rawset(t, k, v) log[#log + 1] = k end })
    for i = 1, 200 do insert(p, i) end print(#p)
    local s, t = {}, {} for i = 1, 200 do local x = i % 2 == 0 and s or t insert(x, { i }) end print(#s, #t, s[100][1], t[100][1])
    local alias = {} local same = alias for i = 1, 300 do insert(alias, i) assert(#same == i) same[i] = -i end print(show(alias))
  end
  local q = {} for i = 1, 200 do insert(q, i + 0.5) end
end
do -- a sum that needs no look, among sums that go round and do, is not given one (compiling it crashed)
  local function f(n, a, b, c, d)
    local t = { 1, 2, 3 }
    for i = 1, n do
      t[3] = ((math.floor((d * a)) + 0) - (a + (i - d))) d = t[2] if d ~= d or d > 1e100 or d < -1e100 then d = 2 end
      t[2] = ((d + -(i)) + ((i * i) - (math.abs(i) + 0))) b = t[3] if b ~= b or b > 1e100 or b < -1e100 then b = 94906267 end
    end
    return t[1], t[2], t[3], b, d
  end
  print(("%.0f %.0f %.0f %.0f %.0f"):format(f(300, 0xffffffff, 9007199254740993, 9007199254740993, 1)))
end
do -- string.format with nothing but %s and strings is made in compiled code; everything else as before
  local format = string.format
  local big = ("x"):rep(5000)
  local function check(cond, msg) assert(cond, msg) return true end
  local function one(f, a, b) return format(f, a, b) end
  local function loop(f, a, b, n) local r = "" for i = 1, n do r = format(f, a, b) end return r end
  local fmts = { "%s", "<%s|%s>", "%s expects an array", "none", "", "%s%s", "%%s %s", "%d/%s", "%5s", "%-5s|", "%s %q" }
  local args = { { "a", "b" }, { "", "" }, { big, "y" }, { "1", "2" } }
  for r = 1, 80 do
    for _, f in ipairs(fmts) do
      local v = args[r % #args + 1]
      local a, b = v[1], v[2]
      if f == "%d/%s" then a = r end
      local ok1, x = pcall(one, f, a, b)
      local ok2, y = pcall(loop, f, a, b, 30)
      check(ok1 == ok2 and (not ok1 or x == y), format("differs for %s", f))
      if r % 20 == 1 then print(f, ok1, ok1 and #x, ok1 and x:sub(1, 20)) end
    end
    local ok, e = pcall(check, r % 7 ~= 0, format("%s expects %s", "method", "an array" .. r))
    if r % 7 == 0 then print((tostring(e):match("method.*"))) end
    for i = 1, 40 do
      assert(format("<%s>", "k" .. i) == "<k" .. i .. ">")
      assert(format("%s,%s", i, "z") == i .. ",z")
      assert(format("%s", i + 0.5) == i .. ".5" and format("%s", nil) == "nil" and format("%s", true) == "true")
    end
    local t = setmetatable({}, { __tostring = function() return "T" .. r end })
    assert(format("%s", t) == "T" .. r and format("%s-%s", "a", t) == "a-T" .. r)
    assert(not pcall(one, "%s %s %s", "a", "b"))
  end
  print "format done"
end
do -- string.format with whole numbers in compiled code, and what has to leave
  local format = string.format
  local fmts = { "%d", "%5d|", "%05d", "%x", "%X", "%02x", "%08X", "%2d/%s", "%s=%d%%", "<%s>", "%-4d|", "%+d", "%.3d", "%i", "%100d", "%123d", "%0d", "%" }
  local vals = { 0, 7, -7, 255, -255, 123456, 99999999999999, 123456789012345, -(2^31), 2^32 + 5, 3.5, 4.0, "12", "x" }
  local function one(f, a, b) return format(f, a, b) end
  local function run(f, a, b, n) local r for i = 1, n do r = format(f, a, b) end return r end
  local h = 0
  for r = 1, 3 do
    for _, f in ipairs(fmts) do
      for j, a in ipairs(vals) do
        local ok1, x = pcall(one, f, a, j)
        local ok2, y = pcall(run, f, a, j, 60)
        assert(ok1 == ok2 and (not ok1 or x == y), f .. " differs")
        if r == 3 then print(f, a, ok1, ok1 and x) end
      end
    end
  end
  for i = -300, 3000 do
    local s = format("%d:%x:%03d:%s", i, i, i, i)
    h = (h * 31 + #s + s:byte(-1) + s:byte(1)) % 1000003
  end
  print(h)
end
do -- tonumber with a base, in compiled code
  local function one(s, b) return tonumber(s, b) end
  local function run(s, b, n) local r for i = 1, n do r = tonumber(s, b) end return r end
  local all = { "0", "7f", "FF", "-1a", "+10", "  12  ", "\t101\n", "", " ", "-", "g", "1 2", "z", "Zz", "7fffffffffff" }
  for _, s in ipairs(all) do
    for _, b in ipairs { 2, 8, 10, 16, 36 } do
      local x, y = one(s, b), run(s, b, 80)
      assert(x == y, s)
      print(#s, s:sub(1, 12), b, x)
    end
  end
  local h = 0
  for i = 0, 3000 do
    local x = tonumber(string.format("%x", i), 16)
    assert(x == i)
    h = h + x
  end
  print(h, pcall(run, "1", 1, 80), pcall(run, "1", 37, 80))
end
do -- string.char with several numbers, in compiled code
  local function run(n)
    local t, h = {}, 0
    for i = 1, n do
      local a, b, c = i % 256, (i * 7) % 256, (i * 13) % 256
      local s = string.char(a, b)
      local u = string.char(a, b, c, a)
      local w = string.char(c, b, a, 0, 255, i % 256)
      assert(#s == 2 and #u == 4 and #w == 6 and u:byte(3) == c and w:byte(5) == 255)
      t[#t % 16 + 1] = s
      h = (h * 31 + u:byte(1) + w:byte(1) + s:byte(2)) % 1000003
    end
    return h, table.concat(t):len()
  end
  print(run(5000))
  local function fn(a, b, c) return string.char(a, b, c) end
  for i = 1, 3000 do assert(fn(65, 66, i % 26 + 65):byte(1) == 65) end
  print(fn(72, 105, 33), (pcall(fn, 1, 2, 256)), (pcall(fn, -1, 2, 3)))
  local x = 0
  local ok, e = pcall(function() for i = 1, 400 do x = x + #string.char(i % 200, i) end end)
  print(ok, x)
end
do -- a `string.find` that finds nothing gives a `nil` like any other, in compiled code too
  local find = string.find
  local function run(s, p, n) local a, b for i = 1, n do a, b = find(s, p) end return a, b end
  for _, c in ipairs { { "", "%a" }, { "", "a" }, { "xx", "d" }, { "a1", "1" }, { "xx", "q" }, { "xx", "q" } } do
    local a, b = run(c[1], c[2], 70)
    print("nothing found", c[1], c[2], a == nil, b == nil)
  end
end
do -- string.find of one class or set, in compiled code
  local find = string.find
  local function run(s, p, from, n) local a, b for i = 1, n do a, b = find(s, p, from) end return a, b end
  local pats = { "%a", "%A", "%c", "%d", "%D", "%g", "%l", "%p", "%P", "%s", "%S", "%u", "%w", "%W", "%x", "%z", "%.", "%%", "%]", "[abc]", "[^abc]",
    "[%a_]", "[^%s%d]", '["\\]', "[\n\r]", "[a-f]", "[]]", "[^]]", "[a-]", "[-a]", "[%]]", "[\194\216\220]", "[5-1]", "[^0-9%.]" }
  local all = {}
  for i = 0, 255 do all[#all + 1] = string.char(i) end
  local texts = { "", " ", "abc 123", "  \t\n x_Y.9 ]^-%\"\\", "caf\195\169 \194\160", table.concat(all) }
  local h = 0
  for _, s in ipairs(texts) do
    for _, p in ipairs(pats) do
      for _, from in ipairs { 1, 3, -2, 0, 20, 1000 } do
        local a, b = run(s, p, from, 70)
        local x, y = find(s, p, from)
        assert(a == x and b == y, p)
        h = (h * 31 + (a or 0) * 7 + (b or 0)) % 1000003
      end
    end
  end
  print("classes", h)
  local function step(s, p) local at, n = 1, 0 while true do local i, j = find(s, p, at) if not i then return n, at end n = n + j - i + 1 + i at = j + 1 end end
  local s = ("key: value, other = 12; "):rep(30)
  for k = 1, 3 do for _, p in ipairs { "%d", "[,;]", "%s", ", ", "va", "[=:]" } do if p == ", " or p == "va" then print(p, step(s, p)) else print(p, step(s, p)) end end end
  local function var(s, ps) local t = 0 for i = 1, 300 do local a, b = find(s, ps[(i % #ps) + 1], 2) t = t + (a or 0) * 3 + (b or 0) end return t end
  print("turns", var("hello world 42", { "%d", "%s", "[lo]", "o w", "ld" }), var("hello world 42", { "wor", "%w" }))
  print(pcall(run, "abc", "[a", 1, 80) == false, pcall(run, "abc", "%", 1, 80) == false)
end
do -- a tail call of an object with `__call`, in compiled code
  local P = { n = 0 } P.__index = P
  setmetatable(P, { __call = function(c, o, ...) o.more = select("#", ...) return setmetatable(o, c) end })
  local function mk(i) return P{ x = i } end
  local function two(i) return P({ x = i }, i, i) end
  local C = setmetatable({}, { __call = function(self, a, b) return (a or 0) + (b or 0) + (self == nil and 1 or 0) end })
  local function add(a, b) return C(a, b) end
  local s = 0
  for i = 1, 3000 do
    local o = mk(i)
    s = s + o.x + two(i).more + add(i, 2) + (getmetatable(o) == P and 1 or 0)
  end
  print("tail __call", s)
  local function who(i) local t = setmetatable({}, { __call = function(_, k) if k == 2500 then return debug.traceback("t"):match("in [^\n]*") ~= nil, k end return false, k end }) return t(i) end
  local hits = 0
  for i = 1, 3000 do local ok, k = who(i) if ok then hits = hits + k end end
  print("tail __call frames", hits)
  local function bad(i) local t = setmetatable({}, { __call = function(_, k) if k == 2900 then error("boom " .. k) end return k end }) return t(i) end
  local sum = 0
  print(pcall(function() for i = 1, 3000 do sum = sum + bad(i) end end) == false, sum)
end
do -- the old versions take any flag with any conversion
  local flags = { "", "-", "+", " ", "#", "0", "-0", "+0", " 0", "#0", "-+", "00", "-#" }
  local args = { s = "ab", c = 65, d = -42, i = 7, u = 42, o = 64, x = 255, X = 255, f = -3.5, e = 1234.5, g = 0.25, q = "a\"b\n" }
  local h = {}
  for _, conv in ipairs { "s", "c", "d", "i", "u", "o", "x", "X", "f", "e", "g", "q" } do
    for _, f in ipairs(flags) do
      for _, w in ipairs { "", "1", "8", ".0", ".3", "10.2" } do
        local spec = "%" .. f .. w .. conv
        local out
        for i = 1, 90 do local ok, r = pcall(string.format, spec, args[conv]) out = ok and r or "error" end
        print(spec, "[" .. out .. "]")
      end
    end
  end
end
do -- a sum past 2^53 is rounded before a constant is taken off it again, in a loop compiled for other values
  local function f(n, a, b, d)
    local c
    for i = 0, n, 3 do
      c = ((d * a) * ((0x1fffffffffffff * i) * (b - a))) if c ~= c or c > 1e100 or c < -1e100 then c = 33 end
      b = (((0x1fffffffffffff + d) - 70368744177663) + ((b * i) + d)) if b ~= b or b > 1e100 or b < -1e100 then b = 3 end
    end
    return string.format("%.17g %.17g", b, c)
  end
  print(f(300, 0, 65537, 0))
  print(f(150, -3, 2, 2))
  print(f(150, -3, 2, 2))
end

-- `unpack` of a short list in a loop: lists that change, grow, lose an element or have a metatable.
do
local unpack = unpack or table.unpack
local function f(...) return select('#', ...), ... end
local function g(a, b, c) return tostring(a) .. tostring(b) .. tostring(c) end
local lists = { {1,2,3}, {"a","b"}, {}, {1.5}, {true,false,true}, {10,20,30,40,50,60,70,80}, {1,2,3,4,5,6,7,8,9}, setmetatable({4,5},{}), {[1]=1,[2]=2,x=3}, {n=1} }
for round = 1, 3 do
  for li = 1, #lists do
    local t = lists[li]
    local r = {}
    for i = 1, 200 do
      if i == 150 and li == 1 then t[4] = 4 end
      if i == 170 and li == 1 then t[4] = nil t[3] = "x" end
      if i == 180 and li == 2 then t[2] = nil end
      if i == 190 and li == 2 then t[2] = 7 end
      local a, b, c = unpack(t)
      local d = unpack(t)
      r[#r+1] = g(unpack(t)) .. " " .. tostring(a) .. tostring(b) .. tostring(c) .. tostring(d) .. " " .. tostring((f(unpack(t))))
      local u = { unpack(t) }
      r[#r+1] = #u
    end
    local h = 0
    local s = table.concat(r, ";")
    for i = 1, #s do h = (h * 31 + s:byte(i)) % 1000000007 end
    print(round, li, h, r[1], r[#r-1])
  end
end
end

-- A missing key in a table whose metatable has no `__index`, and a constant table as a key.
do
local weak = setmetatable({}, { __mode = "v" })
local plain = setmetatable({}, {})
local keys = {}
for i = 1, 8 do keys[i] = { i } end
for round = 1, 3 do
  local mt = { __mode = "k" }
  local t = setmetatable({}, mt)
  local h = 0
  for i = 1, 3000 do
    local k = keys[i % 8 + 1]
    if weak[k] == nil then h = h + 1 end
    if plain[k] then h = h + 100 end
    local K = keys[3]
    if t[K] then h = h + 7 end
    if weak[keys[2]] then h = h + 3 end
    local v = t[k] or t[i] or t[i + 0.5] or t["s" .. (i % 3)]
    h = h + (v and 1000 or 0)
    if i == 1000 * round then t[keys[3]] = keys[3] weak[keys[2]] = keys[2] plain[keys[5]] = 1 end
    if i == 2000 then mt.__index = function(_, key) return type(key) == "number" and 1 or nil end end
    if i == 2500 then mt.__index = nil t[keys[3]] = nil weak[keys[2]] = nil plain[keys[5]] = nil end
  end
  print(round, h)
end
end

-- The iterator of `ipairs` called by hand in a loop, and `unpack` in a tail call.
do
local unpack = unpack or table.unpack
local gen = ipairs({})
local function step(t, i) return gen(t, i) end
local function last(t) return unpack(t) end
local lists = { {1,2,3}, {"a"}, {}, {2.5, 3.5, 4.5, 5.5}, {1,2,3,4,5,6,7,8,9,10}, setmetatable({4,5},{}), {[1]=1,[2]=2,x=3} }
for round = 1, 3 do
  for li = 1, #lists do
    local t = lists[li]
    local r = {}
    for j = 1, 300 do
      local i = j % 12
      if j == 150 and li == 1 then t[4] = 4 end
      if j == 200 and li == 1 then t[2] = nil end
      if j == 250 and li == 1 then t[2] = 9 end
      local a, b = step(t, i)
      local c = gen(t, i + 0.0)
      local n = select("#", step(t, i))
      local x, y = last(t)
      r[#r+1] = tostring(a) .. tostring(b) .. tostring(c) .. n .. tostring(x) .. tostring(y)
    end
    local h, s = 0, table.concat(r, ";")
    for i = 1, #s do h = (h * 31 + s:byte(i)) % 1000000007 end
    print(round, li, h, r[1], r[#r])
  end
end
end

-- `getmetatable` of what is no table, in compiled functions, before and after numbers get a metatable.
do
local mt = {}
local obj = setmetatable({}, mt)
local hidden = setmetatable({}, { __metatable = "no" })
local vals = { 1, 2.5, obj, {}, hidden, true, "s", -3, print }
local function which(x) local m = getmetatable(x) if m == nil then return 0 elseif m == mt then return 1 elseif type(m) == "string" then return 2 else return 3 end end
local function known(i) local n = i + 1 local m = getmetatable(n) local t = {} local u = getmetatable(t) return (m and 10 or 0) + (u and 100 or 0) end
for round = 1, 4 do
  local h = 0
  for i = 1, 3000 do h = (h * 31 + which(vals[i % #vals + 1]) + known(i)) % 1000000007 end
  print(round, h)
  if round == 2 then debug.setmetatable(0, mt) end
  if round == 3 then debug.setmetatable(0, nil) debug.setmetatable(nil, mt) end
  vals[#vals + 1] = nil
end
end

-- A `__metatable` field is what `getmetatable` gives.
do
  local protected = { __metatable = "locked" }
  local own = {} own.__metatable = own
  local no = { __metatable = false }
  local num = { __metatable = 7 }
  local plain = {}
  local list = { setmetatable({}, protected), setmetatable({}, own), setmetatable({}, no), setmetatable({}, num), setmetatable({}, plain), {} }
  local function kind(v)
    local m = getmetatable(v)
    if m == "locked" then return 1 elseif m == own then return 2 elseif m == false then return 3 elseif m == 7 then return 4 elseif m == plain then return 5 elseif m == nil then return 6 end
    return 7
  end
  for round = 1, 6 do
    local t = {}
    for i = 1, 600 do t[#t + 1] = kind(list[(i + round) % #list + 1]) end
    local s = 0
    for i = 1, #t do s = (s * 8 + t[i]) % 100003 end
    print(round, s)
    local one = list[(round - 1) % #list + 1]
    local u = 0
    for i = 1, 300 do u = u + kind(one) end
    print(u)
    if round == 2 then protected.__metatable = 7 end
    if round == 3 then plain.__metatable = "locked" end
    if round == 4 then protected.__metatable = nil; own.__metatable = own end
    if round == 5 then num.__metatable = protected end
  end
end

-- Objects that a loop makes and keeps: fields are added after `setmetatable`, and one constructor makes several kinds.
do
  local C = {} C.__index = C
  setmetatable(C, { __call = function(self, x, y) local o = setmetatable({}, self) o:init(x, y) return o end })
  function C:init(x, y) self.x = x self.y = y or x end
  local D = setmetatable({}, { __index = C }) D.__index = D
  local function mk(x) return setmetatable({ x = x }, D) end
  local function five(i) local t = {} t.a = i t.b = i + 1 t.c = "s" t.d = i % 3 == 0 t.e = i * 2 return t end
  local function nine(i) local t = {} t.a, t.b, t.c, t.d, t.e, t.f, t.g, t.h, t.i = i, i, i, i, i, i, i, i, i return t end
  for round = 1, 4 do
    local all, s = {}, 0
    for i = 1, 400 do
      all[#all + 1] = C(i, i % 7 > 0 and i * 2 or nil)
      local d = mk(i) d.y = i + 1 d.z = d.x + d.y all[#all + 1] = d
      local f = five(i) all[#all + 1] = f
      if i % 50 == 0 then f.extra = i; f[1] = i end
    end
    for i = 1, #all do local o = all[i] s = (s + (o.x or o.a) + (o.y or o.b) + (o.z or 0) + (o.e or 0) + (o.extra or 0) + (o[1] or 0)) % 1000003 end
    print(round, #all, s)
    local keep, u = {}, 0
    for i = 1, 300 do keep[#keep + 1] = nine(i) end
    for i = 1, #keep do local n = 0 for k, v in pairs(keep[i]) do n = n + v end u = u + n end
    print(u)
    local last = all[#all - 1] local keys = {}
    for k in pairs(last) do keys[#keys + 1] = tostring(k) end
    table.sort(keys) print(table.concat(keys, " "))
  end
end

-- Compiled functions call an `__index` function for a field or a method that a table does not have.
do
  local log = 0
  local Base = { speak = function(self) return self.n end, name = "base" }
  local function look(t, k) log = log + 1 return Base[k] end
  local mt = { __index = look }
  local function make(n) return setmetatable({ n = n }, mt) end
  local function both(o) local s = o:speak() return s + #o.name end
  local function miss(o) return o.nothing end
  local function get(o) return o.name, o.n end
  local all = {}
  for i = 1, 50 do all[i] = make(i) end
  all[51] = { n = 1, speak = Base.speak, name = "own" }
  all[52] = setmetatable({ n = 2 }, { __index = Base })
  for round = 1, 8 do
    local s = 0
    for k = 1, 40 do
      for i = 1, #all do
        local o = all[i]
        s = (s + both(o) + #(get(o))) % 1000003
        if miss(o) ~= nil then s = s + 1000000 end
      end
    end
    print(round, s, log)
    if round == 2 then all[3].name = "mine-own-name" end
    if round == 3 then Base.name = "changed!!" end
    if round == 4 then mt.__index = Base end
    if round == 5 then mt.__index = function(t, k) if k == "speak" then return function() return 7 end end return "f" end end
    if round == 6 then mt.__index = function(t, k) log = log + 1; rawset(t, k, Base[k]) return Base[k] end end
    if round == 7 then mt.__index = function(t, k) if t.n == 20 then error("boom " .. k) end return Base[k] end; all[20] = make(20) end
    if round == 7 then local ok, e = pcall(both, all[20]) print(ok, (tostring(e):gsub(".*boom", "boom"))) break end
  end
  local co = coroutine.wrap(function()
    local o = setmetatable({}, { __index = function(t, k) coroutine.yield(k) return 3 end })
    local function f(x) return x.alpha + x.beta end
    local s = 0 for i = 1, 30 do s = s + f(o) end
    return "done " .. s
  end)
  local last for i = 1, 61 do last = co() end
  print(last)
end

-- A string method in a pasted function, its result passed on as the last argument.
do
  local assert, format = assert, string.format
  local reg = { a = "A" }
  local function chk(class, method) assert(reg[class], ('Wrong %s call of %s.'):format(class, method)) end
  local function obj(x) chk("a", "new(...)") return { x = x, s = ("<%d>"):format(x), u = ("ab"):upper(), r = ("-"):rep(x % 3 + 1) } end
  local function len(x) return #(("%s:%s"):format(x, x + 1)) end
  local function run(n) local s = 0 for i = 1, n do local o = obj(i) s = (s + o.x + #o.s + #o.u + #o.r + len(i)) % 100003 end return s end
  for round = 1, 6 do
    local t = 0
    for i = 1, 200 do t = (t + run(20)) % 100003 end
    print(round, t)
    if round == 3 then string.format = function() return "replaced" end end
    if round == 4 then string.format = format; string.upper = function() return "xyz" end end
    if round == 5 then print(pcall(chk, "missing", "m")) end
  end
end

-- `pairs` of a table with a metatable, which gets a `__pairs` later: the old modes ignore it.
do
  local plain, idx = {}, { __index = function() return 1 end }
  local own = { __pairs = function(t) return function(_, k) if not k then return "z", 9 end end, t, nil end }
  local list = { { a = 1, b = 2 }, setmetatable({ a = 3 }, plain), setmetatable({ a = 4, c = 5 }, idx), setmetatable({ a = 6 }, own), { 7, 8, 9 } }
  local function sum(t) local s = 0 for k, v in pairs(t) do s = s + v * v end return s end
  local function all(n) local r = {} for i = 1, #list do r[#r + 1] = sum(list[(i + n) % #list + 1]) end return table.concat(r, " ") end
  for round = 1, 6 do
    local out
    for i = 1, 300 do out = all(i) end
    local s = 0
    for i = 1, 200 do local t = list[i % #list + 1]; for k, v in pairs(t) do s = (s + v) % 100003 end end
    print(round, out, s)
    if round == 2 then plain.__pairs = own.__pairs end
    if round == 3 then plain.__pairs = nil; idx.__pairs = nil end
    if round == 4 then idx.__pairs = nil; own.__pairs = nil end
  end
end

-- A result passed straight on, from a call that compiled code gives up on (`%q`): what follows is compiled still.
do
local function present(v) return v and v ~= "" end
local function parse(str)
  local a, b, c, rest = str:match("^(%d+)%.?(%d*)%.?(%d*)(.-)$")
  assert(type(a) == 'string', ("Could not extract version number(s) from %q"):format(str))
  local x, y, z = tonumber(a), tonumber(b), tonumber(c)
  return x + y + z + (present(rest) and 1 or 0)
end
local s = 0
local function run(n) for i = 1, n do s = (s + parse("1.2." .. i % 7)) % 100003 end end
for i = 1, 300 do run(100) end
print(s)
end

-- `%q` in compiled code, which leaves for control characters.
do
  local strs = { "", "plain", 'a"b', "a\\b", "two\nlines", "\n", '\\"\n', "cr\r", "nul\0x", "tab\t1", "del\127", "high\200\255", "\"\"\"" , ("x"):rep(300) .. '"' }
  local function quote(s, n) return ("<%q|%s %d>"):format(s, s, n) end
  local h, out = 0, {}
  for r = 1, 400 do
    local s = strs[r % #strs + 1]
    local q = quote(s, r) .. string.format("%q", s .. r % 3)
    for i = 1, #q do h = (h * 31 + q:byte(i)) % 1000003 end
    if r <= #strs then out[#out + 1] = #q end
  end
  print(h, table.concat(out, " "))
end

-- The same text loaded again is another function, with its own variables and environment.
do
  local load = loadstring or load
  local src = "local n = 0 for i = 1, 60 do n = n + (step or 1) end count = (count or 0) + n return function() n = n + 1 return n, count end"
  local fs, r = {}, {}
  for i = 1, 200 do
    local f = load(src, "=again")
    if setfenv and i % 3 == 0 then setfenv(f, { step = i % 5 }) end
    local g = f()
    g()
    fs[i] = g
    if i % 50 == 0 then collectgarbage() end
  end
  for i = 1, 200, 23 do r[#r + 1] = table.concat({ fs[i]() }, ":") end
  print(table.concat(r, " "), count, load(src) ~= load(src), load("x =", "=a"), (select(2, load("x =", "=b"))))
  count = nil
end
-- Functions that others call get another environment, or make way for ones with the same code.
if setfenv then
  local function get() return where end
  local function sum(f) local s = 0 for i = 1, 100 do s = s + f() end return s end
  local r = {}
  for i = 1, 12 do setfenv(get, { where = i }) r[i] = sum(get) + get() end
  print(table.concat(r, " "))
end
do
  local function make(k) return function(x) return x + k end end
  local function use(f, n) local s = 0 for i = 1, n do s = s + f(i) end return s end
  local s = 0
  for i = 1, 400 do s = s + use(make(i), 3) if i % 40 == 0 then collectgarbage() end end
  print(s)
end
-- Inner loops that a `break` leaves, some at once and some later.
do
  local a, n = {}, 0
  for i = 1, 90 do a[i] = i * 37 % 91 end
  for h = 40, 1, -3 do for i = h + 1, 90 do for j = i, h + 1, -h do
    n = n + 1
    if a[j] < a[j - h] then a[j], a[j - h] = a[j - h], a[j] else break end
  end end end
  local bad = 0
  for i = 2, 90 do if a[i] < a[i - 1] then bad = bad + 1 end end
  print(n, bad, a[1], a[45], a[90])
  local s = 0
  for i = 1, 300 do for j = i % 7, 5 do s = s + j if j * i % 4 == 1 then break end end end
  for i = 1, 300 do for j = 1, i % 4 do s = s + j end for j = 5, i % 9, -2 do if j == i % 5 then break end s = s + j * i end end
  print(s)
end
-- Small tables whose keys take each other's places.
do
  local names = { "x", "y", "w", "h", "r", "a", "b", "id", "key", "next", "value", "left", "right", "size", "name", "kind" }
  local sum = 0
  for from = 1, #names do for n = 2, 9 do
    local k = {}
    for i = 1, n do k[i] = names[(from * 5 + i * 3) % #names + 1] end
    local last
    for i = 1, 70 do
      local t = {}
      for j = 1, n do t[k[j]] = i + j end
      t[k[1]] = nil
      t[k[n]] = i
      t[k[2]] = t[k[2]] + 1
      last = t
    end
    local c = 0
    for _, v in pairs(last) do c = c + 1 sum = sum + v end
    sum = sum * 3 % 1000003 + c
  end end
  print(sum)
  local function P(x, y, w, h) local o = setmetatable({}, { __index = names }) o.x = x o.y = y o.w = w o.h = h return o end
  local s = 0
  for i = 1, 300 do local p = P(i, 2, 3, 4) s = s + p.x * p.h + p.y - p.w end
  print(s)
end
-- Inner loops whose step is a variable, down and up, also when it changes its sign or is very large.
do
  local s, n = 0, 0
  for h = 40, 1, -1 do for i = h, 60 do for j = i, h, -h do n = n + 1 s = (s * 3 + j) % 1000003 if (i + j) % 3 == 0 then break end end end end
  print(n, s)
  local steps, r = { 3, -2, 5, -7, -1, 1, 1000000, -1000000, 1099511627776, -1099511627776 }, {}
  for k = 1, 600 do
    local d = steps[(k < 300 and k % 4 or k % #steps) + 1]
    for j = k % 9, d < 0 and -12 or 20, d do n = n + 1 s = (s * 3 + j) % 1000003 end
    for j = 5, 5, d do n = n + j end
    for j = k % 5, k % 7, -(k % 3 + 1) do n = n + j if n % 5 == 0 then break end end
    if k % 60 == 0 then r[#r + 1] = n .. ":" .. s end
  end
  print(table.concat(r, " "))
  local lo, c = math.mininteger or -2 ^ 52, 0
  for k = 1, 200 do
    local d = k < 150 and -k or lo
    for j = 10, lo + 5, k > 140 and k < 150 and d * 1099511627776 or lo do c = c + 1 if c % 7 == 0 then break end end
    for j = 3, lo, lo do c = c + 1 end
  end
  print(c)
end
-- A call that gives no value, as the last argument of a function whose code is put in the caller's: that gets nil.
do
  C = {} C.__index = C function C:add(v) return self.x + v end
  last = function(a, b)
    T[T[none]] = O:add(("7"):byte(96))
    local n
    for i = 1, 0 do
      local x function set_x() c = x end set_x(i)
    end
  end
  T, O = {}, setmetatable({ x = 4 }, C)
  local seen = {}
  for i = 1, 300 do local r = { pcall(last) } local e = r[2]:match("(%w+) value") seen[e] = (seen[e] or 0) + 1 end
  print(seen["nil"], seen["function"])
  C, T, O, last = nil
end

do -- a metatable that gets `__newindex` while loops make objects with it, or has it from the start
  local function run(name, how, store, early, keep)
    local seen, M, last = 0, {}, {} M.__index = M
    local function told(t, k, v) seen = seen + v end
    if early then M.__newindex = how == "table" and setmetatable({}, { __newindex = told }) or told end
    local s = 0
    for i = 1, 300 do
      s = s + store(setmetatable({ d = 7 }, M), i, keep and last)
      if i == 150 then M.__newindex = how == "table" and setmetatable({}, { __newindex = told }) or told end
      if i == 250 then M.__newindex = nil end
    end
    print(name, how, early, keep, s, seen)
  end
  local stores = {
    field = function(o, i, l) o.b = i if l then l[i % 4] = o end return o.b or 0 end,
    two = function(o, i, l) o.b = i o.c = 1 if l then l[i % 4] = o end return (o.b or 0) + (o.c or 0) + o.d end,
    there = function(o, i, l) o.d = i if l then l[i % 4] = o end return o.d end,
    list = function(o, i, l) o[1] = i if l then l[i % 4] = o end return rawget(o, 1) or 0 end,
    number = function(o, i, l) o[i] = i if l then l[i % 4] = o end return rawget(o, i) or 0 end,
    text = function(o, i, l) local k = i % 2 == 0 and "x" or "y" o[k] = i if l then l[i % 4] = o end return o[k] or 0 end,
  }
  for _, n in ipairs { "field", "two", "there", "list", "number", "text" } do
    for _, how in ipairs { "table", "function" } do for _, early in ipairs { false, true } do for _, keep in ipairs { false, true } do run(n, how, stores[n], early, keep) end end end
  end
end

do -- closures of one function that end in calls of each other, below a call of the function by itself
  local function pair(kind, x, y)
    local function make(up)
      local other
      local f
      if kind == 1 then f = function(n) if n == 0 then return up end local v = f(n - 1) return other(n - 1) end
      elseif kind == 2 then f = function(n) if n == 0 then return up, n end local v, w = f(n - 1) return other(n - 1) end
      elseif kind == 3 then f = function(n) if n <= 0 then up = up + 1 return up end local v = f(n - 1) up = up + v % 3 return other(n - 1) end
      elseif kind == 4 then f = function(n, ...) if n == 0 then return up, ... end local v = f(n - 1, ...) return other(n - 1, v, ...) end
      else local function g(n) return other(n) end f = function(n) if n == 0 then return up end f(n - 1) return g(n - 1) end end
      return f, function(g) other = g end
    end
    local a, seta = make(x) local b, setb = make(y) seta(b) setb(a)
    return a, b
  end
  for kind = 1, 5 do
    for _, p in ipairs { { -1, 1.5 }, { 7, 8 }, { 2, 3, true } } do
      local a, b = pair(kind, p[1], p[2])
      local s, last = 0, nil
      for i = 1, 150 do
        local f = p[3] and coroutine.wrap(b) or b
        local ok, x, y = pcall(f, i % 5) s = (s + x * i) % 1000003 last = y
        s = (s + a(i % 4) * 3) % 1000003
      end
      print(kind, s, last)
    end
  end
  -- Through an operator, whose result goes somewhere else.
  local function make(up)
    local other local f f = function(o, n) if type(n) ~= "number" then n = 3 end if n == 0 then return up end local v = f(o, n - 1) return other(o, n - 1) end
    return f, function(g) other = g end
  end
  local a, seta = make(5) local b, setb = make(6) seta(b) setb(a)
  local o, s = setmetatable({}, { __add = b, __index = a, __concat = a, __lt = function(x, y) return a(x, 2) == 5 end }), 0
  for i = 1, 200 do s = s + (o + 1) * i + o[3] + (o .. 2) if o < o then s = s + 1 end end
  print(s)
end

-- Loops that are left where a table or a part of a string is not made yet go on in code that has only the parts of it.
do
  local kept = {}
  local function trim(s) local n = 0 while #s > 0 do if s:sub(1, 1) == "a" then s = s:sub(2) n = n + 1 else s = s:sub(3) n = n + 100 end end return n end
  local s = 0
  for i = 1, 60 do s = s + trim(("aab"):rep(i % 7) .. "aaaa" .. ("b"):rep(i % 5)) end
  print("strings", s)
  -- The table has to stay the same one, with what was changed in it.
  local function count(n, m)
    local t, p = { x = 0, y = 1 }, nil
    for i = 1, n do
      if i % m == 0 then t.x = t.x + 1 p = t else t.y = t.y + 2 end
      if i % 50 == 0 then kept[#kept % 9 + 1] = t if p then assert(rawequal(p, t)) end t = { x = t.x, y = 0 } p = nil end
    end
    return t.x * 1000 + t.y
  end
  for m = 1, 5 do print("tables", m, count(400 + m, m)) end
  s = 0
  for i = 1, 600 do
    local o = setmetatable({ n = i, at = { i, i + 1 } }, kept) local q = o
    if i % 3 == 0 then s = s + o.at[2] q = o.at elseif i % 7 == 0 then kept[i % 4 + 10] = o s = s + (kept[i % 4 + 10] == q and 1 or 0) end
    if i % 2 == 0 then s = s + (rawequal(q, o) and o.n or #q) end
  end
  print("objects", s, kept[11].n, getmetatable(kept[12]) == kept, #kept[10].at)
end

do
  -- Recursion that ends with a tail call of another function: what comes after that in the function pasted into itself.
  local function inc(i) return i + 1 end
  local function twice(f, n) if n == 0 then return f(n) end return twice(f, n - 1) + twice(f, n - 1) end
  local function other(n) if n == 0 then return inc(n) end return other(n - 1) + other(n - 1) end
  local function split(f, lo, hi) if lo == hi then return f(lo) end local mid = (lo + hi - (lo + hi) % 2) / 2 return (split(f, lo, mid) + split(f, mid + 1, hi)) % 1000003 end
  local function last(f, n) if n > 0 then return last(f, n - 1) - last(f, n - 1) + n end return f(n) end
  local function mid(f, n) if n == 0 then return f(n) elseif n == 1 then return inc(n) end local a = mid(f, n - 1) if a > 1e6 then return inc(a) end return a + mid(f, n - 1) end
  print("recursion", twice(inc, 14), other(14), split(inc, 1, 20000) + 0.5, last(inc, 14), mid(inc, 14))
end

do
  -- The same, where each round has new closures of the function and it is entered again in the middle.
  local fuel, out = 0, {}
  local function num(x) if type(x) == "number" then return x end return 1 end
  local function inc(x) return num(x) + 1 end
  local function make(up)
    local function f(n, m)
      fuel = fuel - 1 if fuel < 0 then return 1 end
      n, m = n or 1, m or 2
      if n <= 3.5 then return up end
      if m == 3.5 then return inc(n) end
      local v = f(m - 1, n - 1)
      up = up + n
      return (f(n - 1, up))
    end
    return f
  end
  local a = make(3)
  for i = 1, 120 do
    fuel = 150 local _, x = pcall(a, 2, 7)
    fuel = 150 local _, y = pcall(a, 4, 0, 2^53)
    if i % 7 == 0 then fuel = 150 pcall(a, -1, -1, 0) end
    if i % 29 == 0 then out[#out + 1] = ("%d %d"):format(x, y) end
    if i % 10 == 0 then a = make(i) end
  end
  print("closures", table.concat(out, ", "))
end

-- Nil finds nothing in a table, in functions without a loop too, but `__index` sees it, and it is no key to store at.
do
  local key, empty = {}, {}
  local none, some = { [key] = 1, 2, x = 3 }, setmetatable({}, { __index = function(_, k) return k == nil and "nil" or k end })
  local deep = setmetatable({}, { __index = none })
  local function get(t, k) return t[k] end
  local function set(t, k) t[k] = 1 end
  local function look(i, n)
    if i > n then return end
    local a, b, c, d, e = get(none, nil), get(none, key), get(some, nil), get(deep, nil), get(empty, i % 3 == 0 and key or nil)
    local ok = pcall(set, empty, nil)
    if i == n then print(a, b, c, d, e, ok, get(deep, key), get(deep, 1), next(empty)) end
    return look(i + 1, n)
  end
  look(1, 5) look(1, 300)
  local n = 0 for i = 1, 200 do if none[i % 5 == 0 and key or nil] then n = n + 1 end end print(n)
end

-- Many copies of functions that share variables, which loops know by their code alone.
do
  local function make(k, other)
    local n, kind, t = k, nil, { k }
    local function add(x) n = (n + x) % 1009 return n end
    local function both(x) if other then n = n + 1 other.add(x) n = n + 1 end return add(x) + n end
    local function long(x) for i = 1, 70 do n = (n + i) % 1009 if n % 50 == x % 50 then kind = i end end return n end
    return { add = add, both = both, long = long, t = t, see = function() return n, kind, t[1] end, set = function(x) t[1] = x end }
  end
  for _, count in ipairs { 1, 3, 40 } do
    local all = {} for i = 1, count do all[i] = make(i, all[i - 1]) end
    -- Two names for one, whose variables are the same.
    all[count + 1] = all[1]
    local s = 0
    for i = 1, 400 do
      local o, q = all[i % (count + 1) + 1], all[i % 2 * count + 1]
      s = (s + o.add(i) + o.both(i) - q.add(1)) % 100003 o.set(i) s = s + o.t[1]
      if i % 40 == 0 then s = s + o.long(i) end
    end
    print("copies", count, s, all[1].see()) print(all[count].see())
  end
  -- The variables are still on the stack, of the caller or of another coroutine.
  local function each(f, n) local s = 0 for i = 1, n do s = s + f(i) end return s end
  local s = 0
  for i = 1, 90 do local v = i s = s + each(function(x) v = v + x return v + i end, 30) + v end
  local function run(i) local v = i local f = function(x) v = v + x return v end return coroutine.wrap(function() return each(f, 30) + v end)() + v end
  local function go(i) if i == 0 then return 0 end return run(i) + go(i - 1) end
  print("stack", s, go(60))
  -- Values of other types, and functions.
  local function hold(v) local f = v return { get = function() return f end, put = function(x) f = x end } end
  local hs, c = {}, {} for i, v in ipairs { 1, "a", c, print, 2, false, 3, 4 } do hs[i] = hold(v) end
  local seen = {}
  for i = 1, 400 do local h = hs[i % 8 + 1] local v = h.get() local k = type(v) seen[k] = (seen[k] or 0) + 1 if i % 5 == 0 then h.put(i % 3 == 0 and "b" or i) end end
  print("types", seen.number, seen.string, seen.table, seen["function"], seen.boolean)
end
do -- `match`, `find` and `gsub` with patterns, in loops and in functions, where the pattern, the text and what comes out change
  local texts = { "key = value", "  12, 13;", "", "a-b-c", "(x(y)z) w", ("word "):rep(9), "x=1", "\0z\0" }
  local pats = { "%w+", "^%s*(%w+)%s*=%s*(%w+)", "()%-()", "%b()", "(%d+)[,;]", "x", "=", "%f[%w]%w", "(.-)%s", "", "$", "%s*$", "(a)%-", "zz+" }
  local subs = { "", "<%0>", "%1%1", "-", "%%" }
  local h = 0
  local function add(...) for i = 1, select("#", ...) do local v = select(i, ...) h = (h * 31 + (type(v) == "string" and #v * 7 + (v:byte() or 1) or v or 3)) % 1000003 end end
  local function m1(s, p) local a = s:match(p) return a end
  local function m3(s, p, i) local a, b, c = s:match(p, i) return a, b, c end
  local function f2(s, p, i) local a, b = s:find(p, i) return a, b end
  local function f5(s, p) local a, b, c, d, e = s:find(p) return a, b, c, d, e end
  local function g1(s, p, r) local a = s:gsub(p, r) return a end
  local function g2(s, p, r, n) local a, b = s:gsub(p, r, n) return a, b end
  for k, p in ipairs(pats) do
    for j, s in ipairs(texts) do
      local t, r = 0, subs[(k + j) % #subs + 1]
      for i = 1, 90 do
        local a, b, c = s:match(p) local x, y = s:find(p, i % 12 - 3) local g, n = s:gsub(p, r)
        t = t + (a and 1 or 0) + (b and 2 or 0) + (c and 4 or 0) + (x or 0) + (y or 0) * 3 + #g + n
        if a == "x" then t = t + 5 end
      end
      add(t) for i = 1, 3 do add(m1(s, p)) add(m3(s, p, i * 3 - 5)) add(f2(s, p, i * 4 - 6)) add(f5(s, p)) add(g1(s, p, r)) add(g2(s, p, r, i)) end
    end
    print(p, h)
  end
  -- The pattern changes in the loop, also between ones with and without special characters; and new strings until a collection comes.
  local t = 0
  for i = 1, 3000 do local p, s = pats[i % #pats + 1], texts[i % #texts + 1] local a, b = s:find(p) local c = s:match(p) t = (t * 3 + (a or 0) + (b or 0) * 2 + #tostring(c)) % 1000003 end
  for i = 1, 40000 do local a, b = ("item " .. i .. " of"):match("(%d+) (%a+)") t = (t + a + #b + #(("n" .. i):gsub("%d", "%0,"))) % 1000003 end
  print(t)
  for _, p in ipairs { "(", "a%", "[a", "(()", "a)", "%1", "a%2" } do local ok, e for i = 1, 80 do ok, e = pcall(m1, "xaab", p) end print(p, ok) end
  for _, r in ipairs { "%2", "%9" } do local ok for i = 1, 80 do ok = pcall(g1, "aab", "(a)", r) end print(r, ok) end
end
