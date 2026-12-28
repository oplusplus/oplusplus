-- Objects of one kind that have their fields in different places: a loop that was made for the first ones is made anew and
-- looks for the fields (`Vm.spread`). Whatever the strings' numbers are, some of these orders differ in where fields go.
local makers = {
  function(i) return { x = i, y = 1, vx = 2, vy = 3 } end,
  function(i) return { vy = 3, vx = 2, y = 1, x = i } end,
  function(i) local o = { id = i, x = i, y = 1 } o.vx = 2 o.vy = 3 return o end,
  function(i) local o = { sprite = true, life = 5, vx = 2 } o.vy = 3 o.x = i o.y = 1 return o end,
  function(i) local o = { a = 1, b = 2, c = 3, d = 4, x = i, y = 1, vx = 2, vy = 3, e = 5 } o.a = nil return o end,
}
local Class = {} Class.__index = Class
function Class:step(k) if self.x > 100 then self.vx = -self.vx elseif self.x < 0 then self.vx = k end self.x = self.x + self.vx self.y = self.y + self.vy return self.y end
local function rounds(list, n)
  local sum = 0
  for k = 1, n do for i = 1, #list do local o = list[i] sum = sum + o:step(k) if o.life then o.life = o.life - 1 if o.life == 0 then o.life = nil end end end end
  return sum
end
for mix = 1, 31 do
  local list = {}
  for i = 1, 60 do
    local k = i + mix * 7
    repeat k = k % 5 + 1 until math.floor(mix / 2 ^ (k - 1)) % 2 == 1
    list[i] = setmetatable(makers[k](i), Class)
  end
  local a, b = rounds(list, 40), 0
  for i = 1, #list do local o = list[i] b = b + o.x * i + o.vx + (o.life or 0) end
  print(mix, a, b)
  -- A field that is missing in some, and one of another type.
  list[7].vy = nil list[9].x = 0.5
  local ok, e = pcall(rounds, list, 5) print(ok, (tostring(e):gsub("^.-:%d+: ", "")))
end
