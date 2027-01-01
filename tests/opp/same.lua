-- Valid Lua 5.5. tests/opp.sh runs it as .lua, as .opp and with --opp, and all have to print the same.
print(_VERSION, #arg, ...)
print(math.maxinteger, math.mininteger, math.maxinteger + 1 == math.mininteger, math.type(2^53), 10 / 2, 7 // 2, 7.0 // 2, 1 << 63, 3 | 4, math.maxinteger + 0.0)
print(9007199254740993, 0x7fffffffffffffff + 1, math.tointeger(3.0), "10" + 5, 5 % -3, -5 // 2)
-- Names that are words elsewhere, or may become some.
local global = 5
local continue, const, type_, class, match = function() return "called" end, 1, 2, 3, 4
print(global, continue(), const, type_, class, match, global ~= 4)
do
  global *
  shared = global_value or "a global"
  print(shared)
end
do
  global print <const>, counter
  counter = 3
  print(counter)
end
-- Results, varargs and closures.
local function many(...) return select("#", ...), ... end
print(many(1, nil, 3), (many(1, 2)), many())
local function named(...rest) return rest.n, rest[2] end
print(named("a", "b"))
local fs = {} for i = 1, 3 do fs[i] = function() return i end end
print(fs[1](), fs[2](), fs[3]())
-- Cleanup.
local function closing(name) return setmetatable({}, { __close = function(_, e) print("close", name, e) end }) end
do local a <close> = closing("a") local b <close> = closing("b") print("inside") end
print(pcall(function() local c <close> = closing("c") error("oops", 0) end))
for i = 1, 3 do local d <close> = closing(i) if i == 2 then break end end
-- Metatables, coroutines and errors.
local V = {} V.__index = V V.__add = function(a, b) return a.x + b.x end V.__call = function(s, n) return s.x * n end
local v = setmetatable({ x = 21 }, V) print(v + v, v(3))
local co = coroutine.wrap(function(a) local b = coroutine.yield(a + 1) local c <close> = closing("co") coroutine.yield(b * 2) end)
print(co(1), co(10), co())
print(pcall(error, { code = 1 }) == false, select("#", pcall(error)), pcall(string.rep))
print(pcall(function() local t = nil return t.x end))
print(select(2, pcall(function() return 1 < "2" end)))
print(debug.getinfo(1, "l").currentline, debug.getinfo(1, "S").what)
-- Text that the program loads, with the same rules: none of these are Lua 5.5, nor O++ so far.
for _, text in ipairs {
  "return `a`", "local x: number = 1", "const x = 1", "return 0b1",
  "goto inside local a ::inside:: print(a)", "global a b = 1", "local c <const> = 1 c = 2",
} do print(load(text, "=text")) end
print(load("local global = 1 global = global + 1 return global, 1 // 1")())
print(load(string.dump(function() return 7 // 2 end), "b", "b")())
-- Modules: once each, with two results the first time.
package.path = "./?.lua"
print(select("#", require("module")), select(2, require("module")), require("module") == require("module"), package.loaded.module.loads())
-- The message goes on with the files, and O++ tries more.
print(select(2, pcall(require, "none")):match("[^\n]*"))
package.path = "./?.opp;" .. package.path
print(select(2, require("only")), require("only").name, dofile("module.lua").loads(), assert(loadfile("only.opp"))("x").name)
-- Long enough to be compiled.
local sum, big, text = 0, math.maxinteger - 50, {}
for i = 1, 300000 do sum = sum + i % 7 * 0.5 big = big + 1 if i % 100000 == 0 then text[#text + 1] = i // 1 .. "" end end
print(sum, big, table.concat(text, " "))
local function fib(n) if n < 2 then return n end return fib(n - 1) + fib(n - 2) end
print(fib(24), fib(20.0))
io.stderr:write("to stderr\n")
