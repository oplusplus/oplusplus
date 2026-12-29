-- A walk over a list that the loop replaces by one that is never made.
local function walk(n, k, short)
  local l, s = { 1, 2, 3 }, 0
  for i = 1, n do
    for a, b in ipairs(l) do s = (s + a * b) % 5003 l = short and { s, 3 } or { i, s, 3 } end
    if i % k == 0 then l = { 5, 6, 7, i } end
  end
  return s, #l, l[1]
end
print(walk(3000, 7), walk(3000, 100000), walk(30000, 11, true))
local function many(n) local s, l = 0, { 1, 2, 3 } for i = 1, n do for a, b in ipairs(l) do s = s + a * b % 7 if a == 3 then l = { b, a, 3 } end end end return s end
for _, n in ipairs({ 500, 5000, 50000 }) do print(many(n)) end
local function gen(n) local l, s = { 4, 5, 6 }, 0 for i = 1, n do for _, x in ipairs(l) do s = s + x l = { s % 9, x, i } end end return s end
print(gen(100), gen(20000))
