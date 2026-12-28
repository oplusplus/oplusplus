-- `assert` puts the caller's position before a message that is a string, like `error`.
do
  local function fails(...) assert(false, ...) end
  local _, text = pcall(fails, "text")
  assert(text:find("calls%.lua:%d+: text$"))
  local t = {}
  assert(select(2, pcall(fails, t)) == t)
  assert(select(2, pcall(assert, false, "text")) == "text")
end

-- `pcall` nests about 200 deep, however often it is used and left, and by an error or not.
do
  local function deep(n) local ok, r = pcall(deep, n + 1) if ok then return r end return n, r end
  local function deepx(n) local ok, r = xpcall(deepx, type, n + 1) if ok then return r end return n end
  local function thrown(n) local ok, r = pcall(thrown, n + 1) error(ok and 0 or type(r) == "number" and r or n, 0) end
  for i = 1, 20 do
    pcall(error) pcall(pcall, error) pcall(thrown, 1)
    local n = deep(1)
    assert(n > 190 and n < 205, n)
    assert(math.abs(deepx(1) - n) < 3)
    local co = coroutine.wrap(function() pcall(coroutine.yield) return deep(1) end) co()
    assert(math.abs(co() - n) < 3)
  end
  local n, e = 0
  local function last(k) local ok, r = pcall(last, k + 1) if not ok then e = e or r end end
  last(1)
  assert(e == "C stack overflow", e)
end

-- The loop checks its math calls, but the recursive tail call isn't inlined.
-- Replacing its upvalue must invalidate the compiled call.
do
  local abs = math.abs
  local function descend(n)
    local sum = 1
    for i = 1, n do
      sum = sum + abs(i) + abs(i)
      if i == n then return descend(n - 1) end
    end
    return sum
  end
  local original = descend
  for i = 1, 100 do assert(original(2) == 1) end
  debug.setupvalue(original, 2, function(n) return n end)
  assert(original(40) == 39)
end
-- Functions that call themselves return straight to where that was.
do
  local function fib(n) if n < 2 then return n end return fib(n - 1) + fib(n - 2) end
  for _ = 1, 3 do assert(fib(20) == 6765) end
  -- Numbers that stop being whole, first outside and then within.
  assert(fib(10.0) == 55 and fib(10.5) == 99.5, fib(10.5))
  local function half(n) if n == 1 then return 1 end if n < 1 then return n end return half(n - 1) + half(n / 2) end
  for _ = 1, 3 do assert(half(12) == half(12.0)) end
  local function ack(m, n) if m == 0 then return n + 1 end if n == 0 then return ack(m - 1, 1) end return ack(m - 1, (ack(m, n - 1))) end
  for _ = 1, 5 do assert(ack(2, 9) == 21 and ack(2.0, 9) == 21) end

  -- Two closures of one function call each other from the same place, each with its own variables.
  local function make(id, log)
    local other, own
    local function f(n)
      if n == 0 then return id end
      local r = (n % 3 == 0 and other or own)(n - 1)
      log[#log + 1] = id
      return r * 2 + id
    end
    own = f
    return f, function(g) other = g end
  end
  local l1, l2 = {}, {}
  local f, setf = make(1, l1) local g, setg = make(5, l2)
  setf(g) setg(f)
  local want
  for _ = 1, 200 do local r = f(17) want = want or r assert(r == want) end
  assert(#l1 + #l2 == 200 * 17 and #l1 > 0 and #l2 > 0)

  -- One closure after another, which code made for the first one also runs.
  local function fresh(a) local function f(n) if n < 1 then return a end return f(n - 1) end return f end
  local function plain(a) local function f(n) if n < 1 then return a end local r = f(n - 1) return r + 1 end return f end
  for i = 1, 300 do local f, g = fresh(i), plain(i) for _ = 1, i == 1 and 300 or 3 do assert(f(5) == i and g(5) == i + 5) end end

  -- One, none or several results wanted at different places, and too few or too many arguments.
  local seen = 0
  local function many(n, a, b)
    seen = seen + (b and 1 or 0)
    if n <= 0 then return 7, 8, 9 end
    many(n - 1)
    local x = many(n - 2, 1, 2, 3)
    local y, z, w, v = many(n - 3, 1)
    assert(x == 7 and y == 7 and (z == 8 and w == 9 or z == nil and w == nil) and v == nil)
    return x
  end
  for _ = 1, 20 do assert(many(9) == 7) end
  assert(seen > 0)

  -- Called by `pcall`, a metamethod, `table.sort` and a coroutine in between, with errors and collections on the way.
  local t = setmetatable({}, { __index = function(_, k) return k end })
  local function deep(n, how)
    if n == 0 then if how == "error" then error("end", 0) end return 0 end
    if n % 5 == 0 then local ok, r = pcall(deep, n - 1, how) if not ok then error(r, 0) end return r + 1 end
    if n % 7 == 0 then return coroutine.wrap(function() coroutine.yield() return deep(n - 1, how) end) and deep(n - 1, how) + 1 end
    if n % 11 == 0 then local c = coroutine.wrap(deep) return c(n - 1, how) + 1 end
    if n % 13 == 0 then local r table.sort({ 2, 1 }, function(a, b) r = r or deep(n - 1, how) return a < b end) return r + 1 end
    if n % 17 == 0 then collectgarbage("step") end
    return deep(n - 1, how) + t[1]
  end
  for _ = 1, 30 do assert(deep(60) == 60) local ok, e = pcall(deep, 60, "error") assert(not ok and e:find("end$")) end

  -- The variable gets another function while calls of the old one wait.
  local swap
  local count = 0
  function swap(n) if n == 0 then return 1 end count = count + 1 if count == 5000 then swap = function() return 100 end end return swap(n - 1) + 1 end
  local first = swap
  for _ = 1, 499 do assert(first(10) == 11) end
  assert(first(10) == 110 and first(3) == 101)
end

-- Whole numbers and floats that are equal, in code that is no recorded loop.
do
  local big = 2^53
  local function same(a, b) return a == b, a ~= b, a == 3, a == 3.0, a == 2.5, a ~= 0.0 end
  local function show(...) local s = "" for i = 1, select("#", ...) do s = s .. (select(i, ...) and "t" or "f") end return s end
  local cases = { { 3, 3.0, "tfttft" }, { 3.0, 3, "tfttft" }, { 3, 3.5, "ftttft" }, { 2.5, 2, "ftfftt" }, { 0, -0.0, "tfffff" }, { -0.0, 0, "tfffff" },
    { 0 / 0, 1, "ftffft" }, { 1, 0 / 0, "ftffft" }, { big, big, "tfffft" }, { true, {}, "ftffft" }, { {}, false, "ftffft" }, { "3", 3, "ftffft" }, { nil, 0.0, "ftffft" }, { 1e300, 7, "ftffft" }, { 1 / 0, 7, "ftffft" } }
  for _ = 1, 100 do for i = 1, #cases do local c = cases[i] assert(show(same(c[1], c[2])) == c[3], i) end end
  if _VERSION == "Lua 5.5" then
    local m, n = math.tointeger(big), math.maxinteger
    for _ = 1, 100 do
      assert(show(same(m, big)) == "tfffft" and show(same(m + 1, big)) == "ftffft" and show(same(big, m + 1)) == "ftffft")
      assert(show(same(n, 2^63)) == "ftffft" and show(same(math.mininteger, -2^63)) == "tfffft" and show(same(n, n + 0.0)) == "ftffft")
    end
  end
end
-- Loops know the functions that they call by number: one with other variables, made where an old one was, is not the same.
do
  local function make(k) local n = 0 return function(x) n = n + k return x + n * k end, function() return n end end
  local function loop(f, times) local s = 0 for i = 1, times do s = s + f(i) end return s end
  for k = 1, 60 do
    local f, get = make(k % 7)
    local times, j = 150 + k, k % 7
    assert(loop(f, times) == times * (times + 1) / 2 * (1 + j * j) and get() == times * j, k)
    f, get = nil, nil
    if k % 5 == 0 then collectgarbage() end
  end
  -- Those that a loop knows are still collected.
  local gone = setmetatable({}, { __mode = "k" })
  for k = 1, 5 do local f = make(k) loop(f, 300) gone[f] = true end
  collectgarbage() collectgarbage()
  if _VERSION == "Lua 5.5" then assert(next(gone) == nil) end
  if debug.upvaluejoin then
    local one, two = 1, 1000
    local function f(x) return x + one end
    local function g() one = one + 0 two = two + 0 return two end
    local function run() local s = 0 for i = 1, 400 do s = s + f(0) end return s end
    assert(run() == 400 and run() == 400)
    local at = debug.getupvalue(g, 1) == "two" and 1 or 2
    debug.upvaluejoin(f, 1, g, at)
    assert(run() == 400000)
  end
end
-- Returns out of the function that a way through a loop began in: to other places, with other results, and what comes after.
do
  local function walk(t, f, d)
    local n, last = 0, nil
    for i, c in ipairs(t) do
      if type(c) == "table" then
        local a, b = walk(c, f, d + 1)
        n = n + a
        last = b or last
      else n = n + f(c, d) last = c end
    end
    return n, last
  end
  local function tree(d, w) local t = {} for i = 1, w do t[i] = d > 0 and i % 2 == 0 and tree(d - 1, w) or i end return t end
  local big = tree(4, 7)
  local function one(x) return x end
  local want = walk(tree(4, 7), one, 0)
  for _ = 1, 20 do local n, l = walk(big, one, 0) assert(n == want and l == 7) end
  -- Another type of result, now and then.
  local k = 0
  local function odd(x, d) k = k + 1 if k % 501 == 0 then return x + 0.5 end return x end
  for _ = 1, 20 do k = 0 local n = walk(big, odd, 0) assert(n >= want and n < want + 10) end
  -- From several places, which want different numbers of results.
  local function leaf(t, m) local s = 0 for i = 1, #t do if t[i] == m then return s, i, "found" end s = s + 1 end return s end
  local function places(t, m)
    local a = leaf(t, m)
    local b, c = leaf(t, m)
    local d, e, f = leaf(t, m)
    leaf(t, m)
    local g = { leaf(t, m) }
    local h = select("#", leaf(t, m))
    return a, b, c, d, e, f, #g, h, (leaf(t, m))
  end
  local list = {} for i = 1, 60 do list[i] = i end
  for r = 1, 200 do
    local m = r % 3 == 0 and 100 or r % 60 + 1
    local a, b, c, d, e, f, g, h, i = places(list, m)
    if m == 100 then assert(a == 60 and b == 60 and c == nil and d == 60 and e == nil and f == nil and g == 1 and h == 1 and i == 60)
    else assert(a == m - 1 and b == a and c == m and d == a and e == m and f == "found" and g == 3 and h == 3 and i == a) end
  end
  -- An error long after a return, with the right variables and lines; and from inside a `pcall`.
  local function deep(t, bad, d)
    local s = 0
    for _, c in ipairs(t) do
      if type(c) == "table" then s = s + deep(c, bad, d + 1) else s = s + c end
      if s == bad then error("at " .. d .. " " .. s, 0) end
    end
    return s
  end
  for _ = 1, 30 do deep(big, -1, 0) end
  local errs = {}
  for bad = 1, 60 do local ok, e = pcall(deep, big, bad, 0) errs[#errs + 1] = ok and "ok" or e end
  local says = {}
  for bad, e in ipairs(errs) do if e ~= "ok" then says[#says + 1] = e:match("^at (%d+) " .. bad .. "$") .. ":" .. bad end end
  assert(table.concat(says, " ") == "0:1 4:3 4:6 4:10 4:15 4:21 4:28 3:29 3:32 3:60")
  -- A coroutine whose own first function returns.
  local function gen(t, d) for _, c in ipairs(t) do if type(c) == "table" then gen(c, d + 1) else coroutine.yield(c * 10 + d) end end end
  for _ = 1, 10 do local s = 0 for v in coroutine.wrap(function() gen(big, 0) end) do s = s + v end assert(s == 31756) end
  -- Methods, and results that are objects.
  local node = {} node.__index = node
  function node.new(v, ...) return setmetatable({ v = v, ... }, node) end
  function node:max(best) if not best or self.v > best.v then best = self end for _, c in ipairs(self) do best = c:max(best) end return best end
  local function grow(d, s) if d == 0 then return node.new(s % 101) end return node.new(s % 97, grow(d - 1, s * 3 + 1), grow(d - 1, s * 5 + 2), grow(d - 1, s * 7 + 3)) end
  local root = grow(6, 1)
  local m = root:max() for _ = 1, 40 do assert(root:max() == m) end
  assert(m.v == 96)
  -- Variables of the functions around that closures have.
  local function outer(t) local seen = 0 local function add(x) seen = seen + x end local function go(u) for _, c in ipairs(u) do if type(c) == "table" then go(c) else add(c) end end end go(t) return seen end
  for _ = 1, 20 do assert(outer(big) == want) end
end
-- Functions with "..." that call themselves or return from a loop, with and without extra arguments.
do
  local function count(n, ...) if n == 0 then return select("#", ...) end return 1 + count(n - 1) + select("#", ...) end
  local function sum(t, ...) local s = 0 for _, c in ipairs(t) do if type(c) == "table" then s = s + sum(c) else s = s + c end end return s + select("#", ...) end
  local function find(t, m, ...) for i, v in ipairs(t) do if v == m then return i end end return -1 end
  local tree, list = { 1, { 2, { 3, 4 }, 5 }, { 6, { 7 } } }, {}
  for i = 1, 40 do list[i] = i end
  for r = 1, 3000 do
    local m = r % 40 + 1
    assert(count(3) == 3 and sum(tree) == 28 and find(list, m) == m)
    if r > 1500 then assert(count(3, 1, 2) == 5 and count(0, 1, 2) == 2 and sum(tree, 9, 9) == 30 and find(list, m, 1, 2, 3) == m and find(list, m, nil) == m) end
  end
end
print("errors and nested calls are as in the reference")
do -- a stack overflow is raised in the caller, at its call: that names the message handler
  local o = { y = 1 }
  function o:m(p) local w = self:m((0.5 // self.y)) return w end
  local function g(n) local v = g(n + 1) return v end
  local function h() local d = debug.getinfo(1, "n") print(d.name, d.namewhat) return "x" end
  print(xpcall(function() return o:m(1) end, h))
  print(xpcall(function() return g(1) end, h))
end
do -- how deep calls may go: Lua counts a function's real registers, 20 slots for a built-in one, and what pcall holds
  local n, t = 0, {}
  local function plain() n = n + 1 return 1 + plain() end
  local function args(a, b, c) n = n + 1 local x, y, z = a, b, c return 1 + args(x, y, z) end
  local function native() n = n + 1 table.insert(t, 1) return 1 + native() end
  local function wide() n = n + 1 local l = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10 } return 1 + wide() end
  local function guarded() return pcall(pcall, xpcall, plain, print) end
  for _, f in ipairs { plain, args, native, wide, guarded } do
    for i = 1, 2 do n = 0 local ok, e = coroutine.resume(coroutine.create(f), 1, 2, 3) t = {} print(ok, n) end
  end
  -- A tail call close to the limit takes no more room.
  local function tail(k) if k == 0 then return "end" end return tail(k - 1) end
  local function near() n = n + 1 if n == 333320 then return tail(5000) end local r = near() return r end
  n = 0 print(coroutine.wrap(near)())
  -- But it needs room above its caller's registers first, so that can be where the calls stop.
  local o = { x = 1 }
  function o:a(p) n = n + 1 return (self:b(p + self.x)) end
  function o:b(p) n = n + 1 local x, y, z = p, p, p return self:c(x, y, z) end
  function o:c(p) n = n + 1 return self:a(p + 1) end
  for _, f in ipairs { "a", "b", "c" } do
    for i = 1, 2 do n = 0 print(n, coroutine.resume(coroutine.create(o[f]), o, 1)) print(n) end
  end
end
do -- calls at a depth where the stack has to grow, the ends of lists that go away, and fields that are cleared and set again
  local S = { l = {}, m = { 1, 2, 3, nil, 5 }, moved = 0 }
  function S:push(v) if v == -1 then error "no" end self.l[#self.l + 1] = v end
  function S:pop() local l = self.l local n = #l local v = l[n] l[n] = nil return v end
  function S:down(d, a, b) if d == 0 then self:push(a) self.moved = self.moved + self:pop() else self:down(d - 1, b, a) self:push(d) self:down(d - 1, a, b) self.moved = self.moved + self:pop() end end
  local function deep(n) if n == 0 then S:down(7, 1, 2) return 0 end return 1 + deep(n - 1) end
  for _, n in ipairs { 0, 3, 9, 20, 40, 90 } do for _ = 1, 3 do deep(n) end print(n, S.moved, #S.l) end
  for i = 1, 5 do print(coroutine.wrap(function() return deep(i * 11), S.moved, #S.l end)()) end
  local function clear(t, k) t[k] = nil end
  local s = 0
  for i = 1, 300 do
    local t = { 1, 2, 3, 4, 5 }
    clear(t, 3) clear(t, 4) clear(t, 5) s = s + #t clear(t, 2) clear(t, 1) s = s * 2 % 1009 + #t t[1] = i s = s + #t
  end
  print(s)
  local told = 0
  local plain, class, watched = { x = 1 }, setmetatable({ x = 1 }, { __index = { x = 9 } }), setmetatable({ x = 1 }, { __newindex = function(t, k, v) told = told + 1 rawset(t, k, v) end })
  for _, o in ipairs { plain, class, watched } do
    local sum = 0
    for i = 1, 500 do sum = sum + (o.x or 3) o.x = nil sum = sum + (o.x or 5) o.x = i end
    print(sum, told)
  end
end
do -- built-in functions as the last argument of a call, also once the guesses about types were wrong too often
  local max, min, abs, atan = math.max, math.min, math.abs, math.atan
  local function count(...) return select('#', ...) end
  local function span(p, q, k)
    local x, y = (p.x - q.x) * k, (p.y - q.y) * k
    local lo = max(min(x, y), min(1, abs(y)))
    return max(lo, min(p.x, max(q.y, x))), count(abs(x)), count(1, max(x, y, k)), min(9, atan(0, abs(k)))
  end
  local a, b, c = { x = 1, y = 2 }, { x = 0.5, y = -3 }, { x = 7, y = 7.5 }
  local function go(n, k) if n == 0 then return 0 end local r, m, o, z = span(n % 3 == 0 and a or b, n % 2 == 0 and c or a, k) return r + m + o + z + go(n - 1, k) end
  local s = 0
  for i = 1, 200 do s = s + go(40, 0.5) end
  for i = 1, 200 do s = s + go(40, i % 2 == 0 and 2 or 0.5) end
  print(s, pcall(span, a, { x = 1, y = {} }, 1) == false, pcall(span, a, b, '2'))
  local old = min
  min = function(p, q) return p, q end
  print(go(30, 2), go(30, 0.5))
  min = old
  print(go(30, 2))
  local tostring = tostring
  local function id(...) return ... end
  local function text(x) return id(tostring(x)) end
  for i = 1, 300 do s = text(i) end
  tostring = setmetatable({}, { __call = function(_, x) return x, 2 end })
  for i = 1, 300 do s = count(text(i)) + text(i) end
  print(s)
end
do -- a function that calls itself, pasted into itself, and ends with a built-in function that becomes another one
  for _, first in ipairs { math.max, math.min, math.floor } do
    local last = first
    local function down(n, a) if n == 0 then return last(a, 1) end return (down(n - 1, a)) end
    local function sum(n, a) if n == 0 then local r = last(a, 1) return r end return 1 + sum(n - 1, a) end
    local function go() local s = 0 for i = 1, 300 do s = s + down(i % 30, 2.5) + sum(i % 13, 2.5) end return s end
    local before = go()
    last = function(a, b) return a - b end
    print(before, go())
    last = setmetatable({}, { __call = function(_, a, b) return a * b end })
    print(go())
    last = nil
    print(pcall(go) == false)
    last = first
    print(go() == before)
  end
end
