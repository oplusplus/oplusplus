-- After a peak of objects, those that are left stay whole, and collections do not stay slow.
local kept, few = {}, {}
local function work() local c = os.clock() for i = 1, 1000000 do kept[i % 8 + 1] = { x = i } end return os.clock() - c end
work()
local before = work()
local function peak(size, step)
  local all = {}
  for i = 1, size do
    local n = i % 4
    all[i] = n == 0 and { x = i } or n == 1 and function() return i end or n == 2 and "peak " .. i or { i, i }
  end
  for i = 1, size - 3, step do few[#few + 1] = { i, all[i], all[i + 1], all[i + 2], all[i + 3] } end
end
peak(1500000, 1490000)
collectgarbage()
local after = work()
-- Now some are left all over the place.
peak(300000, 1111)
collectgarbage()
for i = 1, 100000 do kept[i % 8 + 1] = { "new " .. i, function() return i end } end
for _, f in ipairs(few) do
  for k = 0, 3 do
    local i, v = f[1] + k, f[2 + k]
    local n = i % 4
    if n == 0 then assert(v.x == i) elseif n == 1 then assert(v() == i) elseif n == 2 then assert(v == "peak " .. i) else assert(v[1] == i and v[2] == i) end
  end
end
if after > before * 8 + 0.05 then error("slow after a peak: " .. before .. " " .. after) end
print("peaks leave nothing behind")
