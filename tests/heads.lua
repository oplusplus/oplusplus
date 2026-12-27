-- Loops that stay in registers and get code of their own after their function has some, which then goes there.
local function sum(t, n) local s = 0 for i = 1, n do s = s + t[i] end return s end
local function cnt(n) local a, b = 0, 0 for i = 1, n do a = a + i % 3 if i % 7 == 0 then b = b + a end end return a, b end
local function wh(n) local i, s = 0, 0 while i < n do i = i + 1 if i % 5 ~= 0 then s = s + i end end return s, i end
local function fl(n) local x = 0.5 for i = 1, n do x = x * 0.5 + i end return x end
local function hole(t, n) local s, k = 0, 0 for i = 1, n do local v = t[i] if v then s = s + v else k = k + 1 end end return s, k end
local function nest(t, n) local s = 0 for j = 1, 3 do for i = j, n do s = s + t[i] * j end s = s % 100007 end return s end
local t, h = {}, {} for i = 1, 300 do t[i] = i h[i] = i % 11 ~= 0 and i or nil end
for r = 1, 400 do local n = r % 300 + 1
  print(r, sum(t, n), cnt(n), wh(n), fl(n % 20), hole(h, n), nest(t, n)) end

-- A loop whose own code goes, as a table, function or number in it is another now, runs in the function's code until it is recorded
-- anew, and one that is given up stays there. Also when the function runs several times at once, or is in the middle of the loop.
do
  local function sum(t, f, n, deep)
    local s, x = 0, 1
    for i = 1, n do
      s = s + f(i) % 7 x = x + (t[i % #t + 1] or 0)
      if deep > 0 and i % 60 == 0 then local a, b = sum(t, f, n, deep - 1) s = (s + a) % 100003 x = (x + b) % 1009 end
    end
    return s, x
  end
  local out = {}
  for k = 1, 24 do
    local f = k % 3 == 0 and function(i) return i + k end or k % 3 == 1 and math.floor or function(i) return i * 1.5 end
    local t = k % 4 == 0 and { 1.5, 2.5, 3 } or k % 4 == 1 and { 1, 2, 3, 4 } or { k, 0.25 }
    local a, b = sum(t, f, 200 + k, k % 3) out[#out + 1] = a + b
  end
  local given = 0
  for k = 1, 40 do
    -- What is made and called here keeps the loop from being recorded, and in some rounds it is.
    local i = 0 while i < 150 do i = i + 1 local g = i % 50 < k and function() return i end given = given + (g and g() or 1) end
    for w in ("a b c"):rep(k):gmatch("%a") do given = given + #w end
  end
  local text = {} for i = 1, #out do text[i] = ("%.4g"):format(out[i]) end
  print(table.concat(text, " "), given)
end
-- A function that calls itself last: its start counts as the start of a loop. With objects that have the same field in different places.
do
  local M = {} M.__index = M M.__lt = function(a, b) return a.f < b.f end
  local function less(a, b) return a < b end
  local function down(h, i)
    local l, m = 2 * i if l > h.n then return end
    if l + 1 > h.n or less(h[l], h[l + 1]) then m = l else m = l + 1 end
    if not less(h[i], h[m]) then h[i], h[m] = h[m], h[i] h.moves = h.moves + 1 down(h, m) end
  end
  local seed = 5 local function rnd(n) seed = seed * 16807 % 2147483647 return seed % n end
  local h, out = { n = 0, moves = 0 }, 0
  for r = 1, 60 do
    h.n = 40
    for i = 1, 40 do
      local o = setmetatable({}, M) if i % 2 == 0 then o.x = 1 o.y = 2 end if i % 3 == 0 then o.p = 1 o.q = 2 o.r = 3 end
      o.f = rnd(1000) if i % 5 == 0 then o.x = nil o.z = 1 o.w = 2 end h[i] = o
    end
    for i = 20, 1, -1 do down(h, i) end
    while h.n > 0 do out = (out * 3 + h[1].f) % 1000003 h[1] = h[h.n] h[h.n] = nil h.n = h.n - 1 down(h, 1) end
  end
  print(out, h.moves)
  local function forever(t, i) t.c = i forever(t, i + 1) end
  local function fails(t, i) t.c = i if i == 60 then error("at 60", 0) end fails(t, i + 1) end
  for k = 1, 5 do local t = {} print(pcall(forever, t, 1) == false, t.c > 1000) print(pcall(fails, t, 1)) end
  print(select(2, debug.traceback("x"):gsub("\n", "")))
end
