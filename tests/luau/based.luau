-- tonumber with a base among the arguments of another call, in compiled code.
local function all(s) return tostring(tonumber(s, 2)) .. tostring((tonumber(s, 16))) end
local function two(s, n) return math.max(tonumber(s, 2) or -1, tonumber(s, n) or -1), select("#", 1, tonumber(s, n)) end
for i = 1, 300 do
  local a, b, c = all("101"), all("zz"), all("-11")
  local x, y = two("77", 8)
  if i % 100 == 0 then print(a, b, c, x, y, tonumber("10", 36), tonumber("8", 8), pcall(tonumber, "1", 99)) end
end
