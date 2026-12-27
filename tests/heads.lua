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
