local C = {} C.__index = C
C.x = 1
local D = {x = 2}
local o = setmetatable({}, C)
local names = {"__index", "other"}
local bad = 0
for i = 1, 3000 do
  local k = names[i % 2 + 1]
  C[k] = i % 4 < 2 and C or D
  local want = C.__index == C and 1 or 2
  if o.x ~= want then bad = bad + 1 end
end
print("wrong", bad)
