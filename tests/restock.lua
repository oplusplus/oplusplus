-- Loops that make objects stay fast after larger ones were made at the same place.
local kept = {}
local function make() return {} end
local function small(n)
  local s = 0
  for i = 1, n do local o = make() o.x = i o.y = 1 kept[i % 8 + 1] = o s = s + o.x + o.y end
  return s
end
local function large(n)
  local s = 0
  for i = 1, n do local o = make() o.a = i o.b = 1 o.c = 2 o.d = 3 kept[i % 8 + 1] = o s = s + o.a + o.d end
  return s
end
local function time()
  local best = math.huge
  for _ = 1, 5 do
    local t = os.clock()
    assert(small(600000) == 600000 * 600001 / 2 + 600000)
    best = math.min(best, os.clock() - t)
  end
  return best
end
local before = time()
assert(large(200000) == 200000 * 200001 / 2 + 600000)
local after = time()
if after > before * 2 + 0.002 then error(("slower: %.1f ms, then %.1f"):format(before * 1000, after * 1000)) end
print("loops find tables of the size that they want")
