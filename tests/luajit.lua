-- LuaJIT mode. luajit.txt has what LuaJIT 2.1 prints for this.
local function show(...) local t = {} for i = 1, select("#", ...) do t[i] = tostring((select(i, ...))) end print(table.concat(t, " ")) end
local function fails(f, ...) return (pcall(f, ...)) end

-- Numerals and numbers.
show(0b1111, 0B0, -0b11, tonumber("0b101"), tonumber(" -0b11 "), tonumber("0b"), tonumber("0b102"), tonumber("0b1.1"), tonumber("0b1", 16), "0b10" + 1)
show(loadstring("return 0b12") == nil, loadstring("return 0b") == nil, loadstring("goto x do return 1 end ::x:: return 2")())
local nums = { 0.1, 1, 5.3, -5.5, 2.5, 360, 1e15, 0.3, -7, 1e300, 3, -0.25, 1 / 3, 2 ^ 40 }
local function mod(a, b) return a % b end
for round = 1, 60 do
  for i = 1, #nums do for k = 1, #nums do
    local r = mod(nums[i], nums[k])
    assert(r ~= r or r == nums[i] - math.floor(nums[i] / nums[k]) * nums[k])
    if round == 1 or round == 60 then io.write(("%.17g "):format(r + 0)) end
  end end
end
print()
local s = 0 for i = 1, 2000 do s = s + (i * 0.7) % 0.1 + i % 7 + (i + 0.5) % 360 end show(("%.10g"):format(s), 1 % 0.1, 5.3 % 0.1, 5 % 3, -5 % 3)

-- jit, table.new and table.clear.
show(jit.version:match("^LuaJIT 2%.1") ~= nil, jit.version_num, jit.arch:gsub("arm64", "x64"):sub(1, 3), require("jit") == jit, require("jit.opt") == jit.opt, type(jit.opt.start), (jit.status()), type(jit.os))
jit.off(show) jit.on(show, true) jit.flush() jit.off() show((jit.status())) jit.on() show((jit.status()))
show((jit.arch == "arm64") == not select(2, jit.status()):find("SSE"))
show(table.new, table.clear)
local new, clear = require("table.new"), require("table.clear")
local t = new(10, 10) for i = 1, 10 do t[i] = i t["k" .. i] = i end show(#t, t.k7, fails(new, 1), fails(clear, 1))
clear(t) show(#t, next(t), t.k7) t[1] = "again" show(#t, t[1])
show(bit.bxor(5, 3), type(debug.upvalueid), math.log(8, 2) == 3, select(2, xpcall(function(...) return select("#", ...) end, print, nil, nil)))

-- Buffers.
local buffer = require("string.buffer")
local b = buffer.new()
show(type(b), #b, b:tostring() == "", getmetatable(b), b == b, buffer.new(100) ~= b)
show(b:put("a", 1, 2.5, 1e100, "", "x") == b, b, #b)
show(b:get(2), b:get(1, 3), #b) show(b:get(0) == "", b:get(1000), #b, b:get() == "")
show(b:putf("%d-%s|%5.2f", 5, "z", 1 / 3) == b, b, b:skip(2), b:skip(1000), #b)
show(b:set("abc"), b .. "d", "d" .. b, b:reset() == b, #b, b:free())
b:put(setmetatable({}, { __tostring = function() return "OBJ" end }), buffer.new():put("B"), "q") show(b, b.nope, b:get(nil))
show(fails(b.put, b, {}), fails(b.put, b, nil), fails(b.put, b, true), fails(b.put, b, b), fails(b.put, 1), fails(b.get, b, -1), fails(b.skip, b, -1), fails(b.get, b, "y"), fails(b.putf, b), fails(function() b.x = 1 end))
for i = 1, 3000 do b:put(i, " ") if i % 3 == 0 then b:get(5) end end show(#b, b:get(30)) b:reset()
for i = 1, 200 do local x = buffer.new() x:put(("y"):rep(i * 50)) if i % 50 == 0 then collectgarbage() show(#x, x:get(3)) end end

-- Serialization. Only the order of keys may differ.
local function hex(v) return (buffer.encode(v):gsub(".", function(c) return ("%02x"):format(c:byte()) end)) end
for _, v in ipairs { 1, -1, 1.5, 0.1, "", "hi", 2 ^ 31, 2 ^ 40, -2 ^ 31, 1 / 0, true, false, {}, { 1, 2, 3 }, { a = 1 }, { 1, x = true }, { { "deep", { 1 } } } } do show(hex(v)) end
show(hex(nil), #buffer.encode(("s"):rep(191)), #buffer.encode(("s"):rep(192)), #buffer.encode(("s"):rep(300)), #buffer.encode(("s"):rep(8127)), #buffer.encode(("s"):rep(8128)), #buffer.encode(("s"):rep(70000)))
local function same(x, y) if type(x) ~= "table" then return x == y end for k, v in pairs(x) do if not same(v, y[k]) then return false end end for k in pairs(y) do if x[k] == nil then return false end end return true end
for _, v in ipairs { { 1, nil, 3 }, { [0] = 5 }, { [0] = 5, 6 }, { [1.5] = "x", [true] = false, [-3] = {} }, { ("k"):rep(400), a = ("v"):rep(9000), b = { c = { d = {} } } } } do show(same(v, buffer.decode(buffer.encode(v)))) end
local many = {} for i = 1, 9000 do many[i] = i many["k" .. i] = -i end show(same(many, buffer.decode(buffer.encode(many))))
show(buffer.decode("\6\254\255\255\255"), buffer.decode("\10\3\1\2\0")[1])
for _, bad in ipairs { "", "\255", "\1\1", "\6\1", "\7", "\9\1", "\40abc", "\224" } do show(fails(buffer.decode, bad)) end
local loop = {} loop.l = loop show(fails(buffer.encode, print), fails(buffer.encode), fails(buffer.encode, loop))
show(b:encode(1):encode("a"):put("rest"):decode(), b:decode(), b)

do -- table constructors: constant items first, then the others in their order
local function s(t) local r = {} for i = 1, 6 do r[i] = tostring(t[i]) end r[7] = tostring(t.a) return table.concat(r, " ") end
local x, k = "x", 1 local function f(...) return ... end
print(s{ false, [1] = true }, s{ [1] = true, false }, s{ x, [1] = true }, s{ [1] = true, x })
print(s{ 1, [1] = x }, s{ [1] = x, 1 }, s{ x, [k] = 5 }, s{ [k] = 5, x }, s{ 7, [k] = 5 })
print(s{ 1, 2, 3, [2] = x, [3] = "c" }, s{ f(1, 2, 3), [2] = "z" }, s{ [2] = "z", f(1, 2, 3) }, s{ [2] = x, f(1, 2, 3) })
print(s{ a = x, a = 1 }, s{ a = 1, a = x }, s{ a = 1, a = 2 }, s{ a = nil, a = 3 }, s{ a = 3, a = nil }, s{ [1] = nil, 4 }, s{ 4, [1] = nil }, s{ x, [1] = nil }, s{ nil, [1] = 6 }, s{ [1] = 6, nil })
print(s{ [1.0] = x, 2 }, s{ 2, [1.0] = 3 }, s{ x, x, [2] = f(9), [k + 1] = 8 }, s{ [2] = f(9), x, x }, s{ -1, [1] = 3 }, s{ (f(1)), [1] = 3 }, s{ function() end and 1, [1] = 2 })
end
