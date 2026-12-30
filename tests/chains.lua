-- Two chains together exceed the stack lending queue. Check the values
-- across a yield, stack reuse and collection, including object identity.
local wrap, yield = coroutine.wrap, coroutine.yield
local function link(next, i)
  return wrap(function(seed)
    local held = {seed + i}
    local n, obj = next(seed)
    local delta = yield(n + held[1], obj)
    local last, other = next(delta)
    assert(obj == other)
    return last + held[1] + delta, obj
  end)
end
-- A resume without arguments can return into a statement, a fixed result
-- list (filled with nils), or an open list (no results).
local function producer()
  for i = 1, 1000 do
    yield(i)
    local a, b = yield(i + 1)
    assert(a == nil and b == nil)
    assert(select('#', yield(i + 2)) == 0)
  end
end
local nextval = wrap(producer)
for i = 1, 1000 do
  assert(nextval() == i)
  assert(nextval() == i + 1)
  assert(nextval() == i + 2)
end
assert(nextval() == nil)
-- A suspended frame can be reused across interpreter calls, but newly
-- installed hooks must still run and a collected stack must be reacquired.
local function counter()
  local t = {n = 0}
  while true do
    t.n = t.n + 1
    yield(t.n)
  end
end
local co = coroutine.create(counter)
local function advance(first, last)
  for i = first, last do
    local ok, n = coroutine.resume(co)
    assert(ok and n == i)
  end
end
advance(1, 500)
if debug and debug.sethook then
  local seen = 0
  debug.sethook(co, function() seen = seen + 1 end, "", 1)
  advance(501, 510)
  debug.sethook(co)
  assert(seen > 0)
else
  advance(501, 510)
end
advance(511, 1000)
if collectgarbage then collectgarbage() collectgarbage() end
advance(1001, 1500)
-- The wrapped coroutine keeps its single upvalue as before, and keeps it alive.
if debug and debug.getupvalue then
  local w = coroutine.wrap(function(x) while true do x = coroutine.yield(x + 1) end end)
  local _, v = debug.getupvalue(w, 1)
  assert(type(v) == "thread")
  assert(debug.getupvalue(w, 2) == nil)
  collectgarbage() collectgarbage()
  assert(w(1) == 2 and w(10) == 11)
end
local function chain(depth, obj)
  local f = wrap(function(n) local d = yield(n, obj) return d, obj end)
  for i = 1, depth do f = link(f, i) end
  return f
end
for k = 1, 12 do
  local a, b = {}, {}
  local x, y = chain(140, a), chain(110, b)
  local function check(f, obj, depth, seed, delta)
    local n, t = f(delta or seed)
    assert(t == obj)
    assert(n == depth * (seed + (depth+1)/2) + (delta and (depth+1)*delta or seed))
  end
  check(x,a,140,k)
  check(y,b,110,k+1)
  if collectgarbage and k%3 == 0 then collectgarbage() end
  check(x,a,140,k,2)
  check(y,b,110,k+1,3)
end
-- An `__index` table that is the metatable itself is cached; changing it must
-- be seen by compiled field lookups in every mode.
local Class = {}
Class.__index = Class
function Class:get() return self.v end
local instance = setmetatable({v = 42}, Class)
local function get(t) return t:get() end
local a = 0
for _ = 1, 200 do a = a + get(instance) end
assert(a == 8400)
for _ = 1, 200 do
  local v = Class.__index
  Class.__index = {get = function() return 7 end}
  a = a + get(instance)
  Class.__index = v
  a = a + get(instance)
end
assert(a == 8400 + 200 * 49)
Class.__index = Class
assert(get(instance) == 42)
print("chains ok")
