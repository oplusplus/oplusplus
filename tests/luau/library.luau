-- The library: what functions give and what they say about wrong arguments. Beside it is what Luau 0.751 prints for this.
local out, gsub, tostring, select, concat = print, string.gsub, tostring, select, table.concat
local function print(...) local t = { ... } for i = 1, select("#", ...) do t[i] = gsub(gsub(tostring((select(i, ...))), "%-nan", "nan"), "0x%x%x%x%x%x%x%x%x+", "0x") end out(concat(t, "\t")) end
do
local function show(...) local t = table.pack(...) for i = 1, t.n do t[i] = type(t[i]) == "table" and "table" or tostring(t[i]) end print(table.concat(t, " ", 1, t.n)) end
local function try(...) show(pcall(...)) end
for _, lib in {"bit32","buffer","coroutine","debug","math","os","string","table","utf8"} do
  local l = getfenv()[lib]; local n = {} for k, v in pairs(l) do if not k:find("vector") then n[#n+1] = k .. ":" .. type(v) end end table.sort(n); print(lib, table.isfrozen(l), table.concat(n, " "))
end
local n = {} for k, v in pairs(_G) do if k ~= "vector" then n[#n+1] = k .. ":" .. type(v) end end table.sort(n) print(table.concat(n, " "))
show(getfenv() == _G, rawget(getfenv(), "print"), _VERSION, type(getmetatable(getfenv())), getmetatable("").__index == string, table.isfrozen(_G), table.isfrozen(getmetatable("")))
try(function() _G.x = 1 end) try(function() string.x = 1 end) try(rawset, string, "x", 1) try(setmetatable, string, {})
print(-0.0, 0/0, 1/0, -1/0, 1e15, 1e21, 1e22, 1.5e300, 123456789012345678, 0.1, 1e-5, 1e-6, 1e-7, 5e-324, 1/3, 100, 2^53, 1e100, -1.25e-9, 123456.789e3)
local z, m = 0, -1
print(z*m, -z, math.floor(-0.0), math.ceil(-0.5), z//1, -0.0//1, 0 % -1, -4 % 2, 1/(z*m), math.floor(-0.5), math.ceil(0.5), math.floor(2.7), -7 // 2, 7.5 // 2, 1//0, -1//0, 5 % -3, 5.5 % -3, 5 % math.huge, -5 % math.huge)
-- bit32
show(bit32.band(), bit32.bor(), bit32.bxor(), bit32.btest(), bit32.bnot(0), bit32.band(-1, 0xff), bit32.bor(2^32, 5), bit32.bnot(-1), bit32.band(2^53, 7), bit32.band(1.9))
for _, s in {-33, -32, -31, -1, 0, 1, 31, 32, 33} do show(s, bit32.lshift(0x80000001, s), bit32.rshift(0x80000001, s), bit32.arshift(0x80000001, s), bit32.lrotate(0x80000001, s), bit32.rrotate(0x80000001, s)) end
show(bit32.extract(0xabcd, 4), bit32.extract(0xabcd, 4, 8), bit32.replace(0xabcd, 0xf, 4, 4), bit32.countlz(0), bit32.countlz(1), bit32.countrz(0), bit32.countrz(8), bit32.byteswap(0x01020304), bit32.extract(-1, 0, 32))
try(bit32.extract, 1, -1) try(bit32.extract, 1, 1, 0) try(bit32.extract, 1, 30, 3) try(bit32.replace, 1, 2, 31, 2) try(bit32.band, "x") try(bit32.band, nil) try(bit32.bnot) try(bit32.lshift, 1) try(bit32.band, "0x10", 255) show(bit32.band(0/0), bit32.band(1e300), bit32.bnot(1e19), bit32.lshift(1, 1e10))
-- buffer
local b = buffer.create(16) show(type(b), typeof(b), buffer.len(b), string.match(tostring(b), "^buffer: 0x") ~= nil)
buffer.writeu32(b, 0, 0xdeadbeef) show(buffer.readu8(b, 0), buffer.readi8(b, 0), buffer.readu16(b, 0), buffer.readi16(b, 0), buffer.readu32(b, 0), buffer.readi32(b, 0))
buffer.writef32(b, 4, 0.1) buffer.writef64(b, 8, -0.0) show(buffer.readf32(b, 4), buffer.readf64(b, 8), buffer.readbits(b, 3, 7), buffer.readbits(b, 0, 32), buffer.readbits(b, 5, 0))
buffer.writebits(b, 3, 32, 0x12345678) show(buffer.readbits(b, 3, 32), buffer.readu32(b, 0), buffer.readu8(b, 4))
buffer.writei8(b, 0, 300) buffer.writeu16(b, 2, -1) show(buffer.readu8(b, 0), buffer.readu16(b, 2)) buffer.writeu32(b, 4, 1e10) show(buffer.readu32(b, 4))
for _, f in {"readu8", "readi16", "readf32", "readf64", "readu32"} do try(buffer[f], b, 16) try(buffer[f], b, -1) try(buffer[f], b, 13) end
try(buffer.writeu8, b, 16, 1) try(buffer.writeu8, b, 1) try(buffer.readu8) try(buffer.readu8, {}, 1) try(buffer.create, -1) try(buffer.readstring, b, 0, -1) try(buffer.readstring, b, 10, 7) try(buffer.writestring, b, 0, "abc", 4) try(buffer.writestring, b, 14, "abc") try(buffer.writestring, b, 0, "abc", -1)
try(buffer.readbits, b, 0, 33) try(buffer.readbits, b, -1, 3) try(buffer.readbits, b, 127, 2) try(buffer.readbits, b, 0, -1) try(buffer.fill, b, 0, 1, 17) try(buffer.copy, b, 0, b, 0, 17) try(buffer.copy, b, 1, b)
local c = buffer.fromstring("hello world") buffer.copy(c, 2, c, 0, 5) show(buffer.tostring(c)) buffer.fill(c, 1, 65, 3) show(buffer.tostring(c), buffer.readstring(c, 1, 4)) buffer.fill(c, 5, 66) show(buffer.tostring(c)) buffer.writestring(c, 0, "xyz", 2) show(buffer.tostring(c))
show(buffer.len(buffer.create(0)), buffer.tostring(buffer.create(0)) == "", buffer.create(1) == buffer.create(1), b == b) try(buffer.readu8, buffer.create(0), 0) try(function() return b.x end) try(function() return #b end) try(function() b.x = 1 end)

end
