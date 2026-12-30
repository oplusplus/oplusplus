-- Objects are taken out of the front and the middle of long lists while the collector is at work. All that are left have to stay alive and in order.
-- With `mix`, some also go into the middle, after which the collector looks at the whole list again: that alone would hide a mistake.
local function check(n, rounds, at, mix)
  local t, want, bad = {}, {}, 0
  for i = 1, n do t[i] = { i }; want[i] = i end
  local last, junk = n, nil
  for r = 1, rounds do
    local p = at(r, #t)
    local x, w = table.remove(t, p), table.remove(want, p)
    if type(x) ~= "table" or x[1] ~= w then bad = bad + 1 end
    last = last + 1
    if mix and r % 3 == 0 then table.insert(t, p, { last }) table.insert(want, p, last) else t[#t + 1] = { last } want[#want + 1] = last end
    for k = 1, 4 do junk = { k, r, "x" } end
  end
  for i = 1, #want do if type(t[i]) ~= "table" or t[i][1] ~= want[i] then bad = bad + 1 end end
  return bad, #t
end
local function good(bad, n) assert(bad == 0, bad) return n end
local function first() return 1 end
local function any(r, n) return r * 7 % n + 1 end
for _, mix in ipairs { false, true } do
  print(good(check(20, 3000, first, mix)))
  print(good(check(300, 3000, any, mix)))
end
print(good(check(60000, 40000, first)))
-- `table.move` into lists that the collector has already seen, from lists that nothing else has.
local move = table.move
if move then
  local keep, lost = {}, 0
  for i = 1, 40 do keep[i] = {} for k = 1, 16 do keep[i][k] = { 0 } end end
  for round = 1, 20000 do
    local new = {}
    for k = 1, 8 do new[k] = { round + k } end
    local at, to = keep[round % 40 + 1], round % 9 + 1
    move(new, 1, 8, to, at)
    new = nil
    local old = keep[(round * 7) % 40 + 1]
    for k = 1, 16 do if type(old[k]) ~= "table" or type(old[k][1]) ~= "number" or #old[k] ~= 1 then lost = lost + 1 end end
  end
  assert(lost == 0, lost)
end
