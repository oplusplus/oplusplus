-- Compiled for a built-in function, then called with something else in its place: nothing, a number, a table, a Lua function.
local load = loadstring or load
local lib = { modf = math.modf, floor = math.floor, abs = math.abs, max = math.max, sin = math.sin, atan = math.atan, fmod = math.fmod, random = math.random, sub = string.sub, byte = string.byte, char = string.char, rep = string.rep,
  upper = string.upper, find = string.find, match = string.match, gsub = string.gsub, format = string.format, len = string.len, unpack = unpack or table.unpack, insert = table.insert, remove = table.remove, concat = table.concat, select = select, type = type,
  tostring = tostring, tonumber = tonumber, rawget = rawget, rawequal = rawequal, getmetatable = getmetatable, setmetatable = setmetatable, pairs = pairs, ipairs = ipairs, next = next, assert = assert, pcall = pcall }
local args = { sub = "'abc', 2", byte = "'abc'", char = "65", rep = "'a', 2", upper = "'a'", find = "'abc', 'b'", match = "'abc', 'b'", gsub = "'abc', 'b', 'c'", format = "'%d', 1", len = "'abc'", unpack = "t", insert = "t, 1", remove = "t",
  concat = "s", select = "1, t", rawget = "t, 1", rawequal = "t, t", getmetatable = "t", setmetatable = "t, nil", pairs = "t", ipairs = "t", next = "t", pcall = "f, 1", max = "1, 2", fmod = "7, 3" }
local names = {} for k in pairs(lib) do names[#names + 1] = k end table.sort(names)
local shapes = { "return lib.%s(%s)", "local x = lib.%s(%s) return x", "lib.%s(%s) return 1", "return (lib.%s(%s))", "local a, b = lib.%s(%s) return b, a", "return 1, lib.%s(%s)", "return f(lib.%s(%s))", "for i = 1, 3 do local x = lib.%s(%s) end return 2" }
local function shown(x) return type(x) == "table" and "table" or type(x) == "function" and "function" or tostring(x) end
local called = setmetatable({}, { __call = function(_, x) return "called", x end })
for _, k in ipairs(names) do
  local out = {}
  for _, shape in ipairs(shapes) do
    local go = load("local lib, t, s, f = ... " .. shape:format(k, args[k] or "1"))
    local s, f = { 1, 2 }, function(...) return ... end
    for i = 1, 80 do assert(pcall(go, lib, { 1, 2, 3 }, s, f)) end
    for _, new in ipairs { false, 5, "x", s, called, function(x) return "lua", x end } do
      local ok, a, b = pcall(go, { [k] = new or nil }, 7, 8, f)
      out[#out + 1] = ok and "ok " .. shown(a) .. " " .. shown(b) or "error"
    end
  end
  print(k, table.concat(out, ","))
end
