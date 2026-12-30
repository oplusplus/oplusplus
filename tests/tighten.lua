-- Arithmetic ranges near the 2^46 base guard and the old-mode 2^53 exactness limit.
local function offsets(x, n)
  local s = 0
  for i = 1, n do
    local y = x + i * 131
    local a = y + 1
    local b = y + 2
    local c = y - 3
    s = s + (a % 1000003) * 3 + (b % 999983) * 5 + (c % 999979) * 7
    if i % 97 == 0 then s = s - (y % 97) end
  end
  return s
end
local function products(x, n)
  local s = 0
  for i = 1, n do
    local y = x * 3
    local a = y + 1
    local b = y + 2
    s = s + (a % 1000003) + (b % 999983) * 11
  end
  return s
end
local function span(x, n)
  local s = 0
  for i = 1, n do
    local y = x + i
    local a = y + 1
    local b = y + 2
    local c = y + 3
    s = s + (a % 65537) + (b % 65521) + (c % 65497)
  end
  return s
end
local xs = {0, 1, -1, 0x3fffffffffff, 0x400000000000, 0x10000000000000, 0x1fffffffffffff}
for _, x in ipairs(xs) do
  print(offsets(x, 400), products(x, 400), span(x, 400))
  print(offsets(-x, 400), products(-x, 400), span(-x, 400))
end
