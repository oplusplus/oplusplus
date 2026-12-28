-- Strings compared in loops, `math.modf` with one result, and loops whose usual way through is not the one that the first round often fails.
local modf, sub, char = math.modf, string.sub, string.char
local words = { '', 'a', 'b', 'ab', 'abc', 'abd', 'a\0', 'a\0b', '\255', '\127', 'foo1', 'foo10', 'foo2', 'foo10', ('x'):rep(40), ('x'):rep(40) .. 'y', ('x'):rep(39) .. 'z', '9', '10' }
local function count(list, key)
  local lt, le, gt, ge = 0, 0, 0, 0
  for r = 1, 8 do for i = 1, #list do
    local w = list[i]
    if w < key then lt = lt + i end
    if w <= key then le = le + i end
    if w > key then gt = gt + i end
    if not (w >= key) then ge = ge + i end
  end end
  return lt, le, gt, ge
end
for _, k in ipairs(words) do print(count(words, k)) end
-- Parts of strings that are not made for anything else, and strings made in the loop.
local text, n, m = 'the quick brown fox jumps over the lazy dog', 0, 0
for r = 1, 5 do for i = 1, #text - 3 do
  if sub(text, i, i) < 'm' then n = n + i end
  if sub(text, i, i + 2) <= sub(text, i + 1, i + 3) then m = m + i end
  if char(97 + i % 26) .. i > 'k' then n = n + 1 end
end end
print(n, m)
local best = words[1]
for r = 1, 20 do for i = 1, #words do if words[i] > best then best = words[i] end end end
print(best)
-- Something that is no string comes later.
local mixed = {}
for i = 1, 200 do mixed[i] = 'k' .. i end
mixed[180] = 5
print(pcall(function() local c = 0 for i = 1, 200 do if mixed[i] < 'k5' then c = c + 1 end end return c end))
local function whole(x) local i = modf(x) return i end
for _, x in ipairs { 0.5, 3.7, -3.7, 12, 1e15 + 0.5, 2^53 + 2, 1e300, 1/0, -1/0 } do
  local s
  for i = 1, 100 do s = whole(x) if i % 50 == 0 then print(s, whole(i / 7), whole(-i / 7)) end end
end
print(select('#', modf(3.5)), (modf(-2.5)), pcall(whole, {}))
-- A grid in which few cells are alive, in lines of three.
local g = {}
for y = 1, 40 do g[y] = {} for x = 1, 60 do g[y][x] = (y % 13 == 5 and x > 20 and x < 24) and 1 or 0 end end
for t = 1, 12 do
  local new = {}
  for y = 1, 40 do
    local up, row, down, out = g[(y - 2) % 40 + 1], g[y], g[y % 40 + 1], {}
    for x = 1, 60 do
      local l, r = (x - 2) % 60 + 1, x % 60 + 1
      local s = up[l] + up[x] + up[r] + row[l] + row[r] + down[l] + down[x] + down[r]
      out[x] = (s == 2 and row[x]) or (s == 3 and 1) or 0
    end
    new[y] = out
  end
  g = new
end
local alive = 0
for y = 1, 40 do for x = 1, 60 do alive = alive + g[y][x] * (x + y) end end
print(alive)
