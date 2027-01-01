-- An event bus: handlers are optional, one that fails does not stop the others, and each run is closed.
local Bus = {}
Bus.__index = Bus
function Bus.new() return setmetatable({ handlers = {}, count = {} }, Bus) end
function Bus:on(name, f)
  if self.handlers[name] == nil then self.handlers[name] = {} end
  self.handlers[name][#self.handlers[name] + 1] = f
end
function Bus:emit(name, ...)
  local list = self.handlers[name]
  if list == nil then return 0 end
  local done = 0
  for _, f in ipairs(list) do
    local run <close> = setmetatable({}, { __close = function() self.count[name] = (self.count[name] or 0) + 1 end })
    local ok, err = pcall(f, ...)
    if ok then
      done = done + 1
    elseif self.log ~= nil then
      self.log(type(err) == "table" and err.code or err)
    end
  end
  return done
end

local bus = Bus.new()
bus:on("add", function(a, b) print(a + b) end)
bus:on("add", function() error({ code = 42 }) end)
bus:on("add", function(...) print(select("#", ...), ...) end)
print(bus:emit("add", 1, 2), bus:emit("none"), bus.count.add)
bus.log = function(x) print("log", (tostring(x):gsub("^.-:%d+: ", ""))) end
print(bus:emit("add", 1, nil), bus.count.add)
