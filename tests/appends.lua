-- Packed lists get several entries at a time and are then cleared or dropped.
local function make(a, b, c, d, e, f, g, h)
  return {a, b, c, d, e, f, g, h}
end
local s = 0
for i = 1, 5000 do
  local t = make(i, i + 1, i + 2, i + 3, i + 4, i + 5, i + 6, i + 7)
  assert(#t == 8 and t[1] == i and t[8] == i + 7)
  s = s + t[1] + t[2] + t[7] + t[8]
end
print(s)
local t = {}
local check = 0
for i = 1, 3000 do
  t[#t + 1] = i
  t[#t + 1] = i + 0.5
  t[#t + 1] = "x" .. (i % 7)
  t[#t + 1] = {i}
  if i % 13 == 0 then
    local n = #t
    t[n] = nil
    t[n - 1] = nil
    t[n - 2] = nil
  end
  if i % 101 == 0 then t = {} end
  check = check + #t + i % 3
end
print(#t, check, t[#t] and t[#t][1])

-- A packed list grown in a constructor after entries were overwritten.
local rows = {}
for i = 1, 2000 do
  local x = {i, i * 2, i * 3}
  x[2] = i + 1
  local y = {x[1], x[2], x[3], i, i + 1, i + 2, i + 3, i + 4}
  rows[i] = y
end
local sum = 0
for i = 1, 2000 do sum = sum + rows[i][1] + rows[i][2] + rows[i][8] end
print(sum)

-- Several entries a round with keys next to each other, `base + 1`, `base + 2` and so on, share one look at the room.
-- Entries cleared at the end leave room of both parities before the next ones.
local function fill(n, extra)
  local t = {}
  for i = 0, n - 1 do
    t[i * 4 + 1] = i
    t[i * 4 + 2] = i + 0.5
    t[i * 4 + 3] = -i
    t[i * 4 + 4] = i * 2
  end
  for _ = 1, extra do t[#t] = nil end
  local m = #t
  for i = 1, 40 do
    t[m + 1] = i
    t[m + 2] = i
    t[m + 3] = i
    m = m + 3
  end
  local s = 0
  for i = 1, #t do s = s + t[i] * (i % 7) end
  return #t, s
end
for e = 0, 9 do
  for k = 1, 30 do fill(100 + k, e) end
  local n, s = fill(333, e)
  assert(n == 333 * 4 - e + 120)
  print(n, s)
end
