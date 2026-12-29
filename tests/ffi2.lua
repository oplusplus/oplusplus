-- More that only LuaJIT has: tests/ffi2.txt is what it prints.
local buffer = require "string.buffer"
local ffi = require "ffi"
local function p(...) print((select("#", ...)), ...) end
-- References and lengths that are none.
p(pcall(function() ffi.new("int &", 5) end)) p(tostring(ffi.new "int &"))
for i = 1, 100 do local ok, e = pcall(ffi.string, "abc", -1) if i == 1 or i == 100 then p(ok, e) end end
p(pcall(ffi.sizeof, "int[?]", -1)) p(ffi.abi(5)) p(ffi.offsetof("struct { int a; }", 1))
-- What C data is does not change with its metatable.
local x = ffi.new("int[1]", 7) debug.setmetatable(x, debug.getmetatable(x)) p(x[0], tonumber(ffi.sizeof(x)))
-- Numbers.
p(1 / tonumber(ffi.new("double", -0.0)), 1 / ffi.new("double[1]", -0.0)[0], 1 / ffi.new("struct { double x; }", -0.0).x, 1 / tonumber(ffi.new("float", -0.0)))
p(ffi.new("uint64_t", 2 ^ 64), ffi.new("uint64_t", 2 ^ 63), ffi.new("uint64_t", 2 ^ 64 + 2 ^ 20))
ffi.cdef "enum { E2A = 0xffffffffu, E2B = -1, E2C = 3 }; typedef enum { E2D = 0xffffffffu, E2E = 4 } e2; typedef enum { E2F = 0xffffffffu, E2G = -1 } e3;"
p(tonumber(ffi.new("e3", "E2F")), ffi.new("e3", "E2F") == ffi.new("e3", "E2G"), tonumber(ffi.new("e2", "E2D")))
p(ffi.C.E2A == ffi.C.E2B, tonumber(ffi.C.E2A), ffi.C.E2C, tonumber(ffi.C.E2D))
-- Buffers as memory.
local b = buffer.new():put("hey you") p(ffi.string(b, 3), ffi.cast("const char *", b)[4]) b:skip(4) p(ffi.string(b, 3))
-- `format` and `__tostring`.
p(string.format("%q %q %q", true, nil, 1.5))
local function o(v) return setmetatable({}, { __tostring = function() return v end }) end
p(string.format("%s %s %s", o(true), o(12), o "x"), (string.format("%s", o(string)):gsub("0x%x+", "")), string.format("%q", o "y"))
p(string.format("%c%c%c", 65, 321, 66.7), string.format("%c%c%c%c", 1 / 0, 0 / 0, 1e100, 4294967295):byte(1, -1))
p(string.format("%+f|% f|%f|%+.3g|%+8.1f", 0 / 0, 0 / 0, 0 / 0, -(0 / 0), 0 / 0))
p(debug.gethook())
-- The end of `lines`, and lengths that are none.
local name = os.tmpname() io.open(name, "w"):close()
p(io.lines(name)()) p(io.open(name):lines()()) os.remove(name)
local f = io.tmpfile() f:write("abc") f:seek("set") p(pcall(f.read, f, -1)) p(f:read(2))
-- `string.format` takes 64-bit integers for numbers, but no other C data and none that are `const`.
for _, v in ipairs { 5LL, -1ULL, ffi.new("long", 9), ffi.new("const int64_t", 9), ffi.new("volatile uint64_t", 9), ffi.new("int", 7), ffi.new("double", 2.5), ffi.new("int[2]"), ffi.new("struct { const int64_t x; }", { 3 }).x } do
  for _, f in ipairs { "%d", "%5d", "%x", "%u", "%c", "%g", "%s", "%q" } do local ok, s = pcall(string.format, f, v) p(f, ok, (s:gsub("0x%x+", "P"):gsub("to '.-'", "to 'format'"))) end
end
-- The upvalues that built-in functions show.
for _, f in ipairs { print, type, pairs, ipairs, tostring, next, math.floor } do
  local r = {} for i = -1, 16 do local n, v = debug.getupvalue(f, i) if n then r[#r + 1] = n .. "=" .. (type(v) == "function" and (v == next and "next" or v == ipairs {} and "step" or "?") or tostring(v)) end end
  p(debug.getinfo(f, "u").nups, #r, table.concat(r, " "), select("#", debug.getupvalue(f, 1)))
end
do local x, y = 1, 2 local function f() return x, y end local id = debug.upvalueid
  p(type(id(print, 1)), id(print, 1) == id(print, 1), id(type, 1) ~= id(type, 2), id(f, 1) ~= id(f, 2), pcall(id, f, 3) == false, pcall(id, print, 2) == false, pcall(id, print, 0) == false) end
