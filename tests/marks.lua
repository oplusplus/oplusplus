-- A store through a changing text key may set `__index`, so loops look at the table once more, after its last other use.
local function count(t, n) for i = 1, n do local k = "k" .. i % 50 t[k] = (t[k] or 0) + i end return t end
for r = 1, 4 do
  local t, c, s = count({}, 50000), 0, 0
  for _, v in pairs(t) do c = c + 1 s = s + v end
  assert(c == 50 and s == 50000 * 50001 / 2)
end
print("marks ok")
