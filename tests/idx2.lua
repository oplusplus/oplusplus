-- `__index` replaced through a variable key, in compiled functions called from a loop that is not compiled itself.
local C = {} C.__index = C
function C.get() return 1 end
local D = {get = function() return 2 end}
local o = setmetatable({}, C)
local function get(t, k) return t[k] end
local function put(t, k, v) t[k] = v end
local function round(d)
  if d > 0 then
    put(C, "__index", C)
    local a = get(o, "get")()
    put(C, "__index", D)
    local b = get(o, "get")()
    local x, y = round(d - 1)
    return x + (a == 1 and 0 or 1), y + (b == 2 and 0 or 1)
  end
  return 0, 0
end
for _ = 1, 5 do print(round(100)) end
