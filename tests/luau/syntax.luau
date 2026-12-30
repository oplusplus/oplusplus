--!strict
-- What Luau's own syntax does when it runs. Beside it is what Luau 0.751 prints for this.
type Point = { x: number, y: number }
export type List<T, U... = ...any> = { read [number]: T, n: number?, call: (T, U...) -> (T?, U...) }
type function Id(t) return t end

-- Assignments with an operator look the target up once.
local log = {}
local function note(...) for i = 1, select("#", ...) do log[#log + 1] = tostring((select(i, ...))) end return ... end
local t = { a = 1, l = { 5, 6, 7 }, s = "s" }
note(t).a += 2 t.a *= 5 t.a -= 1 t.a //= 3 t.a ^= 2 t.a /= 4 t.a %= 3 t.s ..= "x" .. 1
print(t.a, t.s, #log)
local up = 1
local function bump(by: number?): number up += by or 1 up *= 2 return up end
print(bump(), bump(3), up)
g = 3 g += 4 g ..= "!" print(g)
t.l[note(2)] += t.l[1] print(t.l[2])

-- `continue`, in each kind of loop, with variables that inner functions keep.
local kept = {}
for i = 1, 6 do local j = i * 10 if i % 2 == 0 then continue end kept[#kept + 1] = function() j += 1 return j end end
for _, f in ipairs(kept) do print(f(), f()) end
local n = 0
while n < 5 do n += 1 if n == 2 then continue end if n == 4 then break end print("while", n) end
n = 0
repeat n += 1 local m = n if m == 2 then continue end print("repeat", m) until m >= 3
repeat local done = true if done then continue end print("never") until done
for i = 1, 3 do for j = 1, 3 do if j == i then continue end if j == 3 then break end print(i, j) end end
local fs = {}
n = 0
repeat n += 1 local v = n fs[n] = function() return v end if v < 3 then continue end until (function() return v end)() > 3
print(fs[1](), fs[2](), fs[4]())

-- Words that are names everywhere else.
local continue, type_, export, const = 1, 2, 3, 4
continue = 5 export += 1 const = export
print(continue, type_, export, const, type(type))
local type = function(x) return x end
print(type(1), type "a")

-- `if` as a value.
local function pick(a, b) return if a then "a" elseif b then "b" else "c" end
print(pick(1), pick(nil, 1), pick(), (if false then 1 else 2), 3)
print(if n > 100 then 1 else if n then n else 3, #(if n then { 1, 2 } else {}))
print(({ if n then 5 else 6 })[1] == 5, ({ if n then 5 else 6, 7 })[2])
local function first(...) return if ... then (...) else "none" end
print(first(), first(nil, 1), first(3, 4))
local w = (if n == 1 then t else kept) :: any
print(w == kept, -(if n then 2 else 3) ^ 2, "x" .. if n then "y" else "z")

-- `if local`, `while local`.
local function pop(l: { any }) local v = l[#l] l[#l] = nil return v end
local stack: { any } = { 1, 2, 3 }
while local top = pop(stack) do if top == 2 then continue end print("top", top) end
if local a = pop(stack) then print("no") elseif const b = t.s then print("yes", b) end
if local a = pop(stack) then print("no") else print("none") end
print(if local a = t.a then a else 0, if local a = nil then a else "nil")
local keep = {}
for i = 1, 3 do keep[i] = if local v = i * 2 then function() v += 1 return v end else print end
print(keep[1](), keep[1](), keep[2](), keep[3]())
local a, b = if local x = 1 then x + 1 else 0, if local x = nil then 1 else if local y = 7 then y else 2
print(a, b)

-- Texts with values in them.
local obj = setmetatable({}, { __tostring = function() return "obj" end })
print(`a{1}b{"c"}{nil}{true}`, `{`{`{obj}`}`}!`, `\{{1 + 1}\}\n\u{48}\x49`, #`{""}`)
print(`{ ({1, 2})[2] == nil }` .. "." .. `{t.s}` .. 5, `` == "", `{1}{2}` == "12")
local order = {}
local function o(x) order[#order + 1] = x return x end
print(`{o(1)} {o(2)}` .. o(3), order[1], order[2], order[3])
do local tostring = nil print(`{12}`) end

-- `const`.
const c1, c2 = 5, { 1 }
c2[1] += c1 print(c2[1], (function() return c1 + 1 end)())
const function fact(x: number): number if x < 2 then return 1 end return x * fact(x - 1) end
print(fact(10))

-- Types are read and forgotten, but `::` leaves one value.
local function two() return 1, 2 end
local function gen<T, U...>(x: T, ...: U...): (T, U...) return x, ... end
print((two() :: any), two() :: number, two())
print(gen<<number, string>>(1, "a", "b"))
print(select("#", ... :: any), select("#", two() :: any), select("#", two()))
local p: Point = { x = 1, y = 2 } :: Point
local f: ((number) -> (number, string))? | nil = nil
local v: typeof(two(p, (function() return p end)())) = 3
print(p.x + p.y, f, v)
local obj2 = { m = function<T>(self, x: T): T return x end }
print(obj2:m<<number>>(4), obj2:m("s"))

-- Assignments to several: values first, then from left to right, variables last.
local i, l = 1, {}
i, l[i] = i + 1, 20
print(i, l[1], l[2])
local q = { 1 }
q, q[1], q[2] = nil, 2, 3
print(q)
do local a a, a, a = 1, 2, 3 print(a) end
local x, y, z = (function() return 1, 2, 3 end)()
x, y, z = z, x, y
print(x, y, z)
print(#{ two(), two() }, #{ two(), [10] = 1, two() }, ({ [1] = "a", "b" })[1], ({ "b", [1] = "a" })[1])

-- Numbers.
print(0b1011, 0xFF, 1_000_000, 0b1_0, 0x_f, 1e2, .5, 3., 0xffff_ffff, 7 // 2, -7 // 2, 7 % -3, 2 ^ 10)
print(0x7fffffffffffffff == 2 ^ 63, 0xffffffffffffffffff == 2 ^ 64, 9007199254740993 == 2 ^ 53)

-- Attributes.
@native local function fast(x) return x * 2 end
@[checked, deprecated { use = "fast", reason = "old" }] function slow(x) return x + x end
print(fast(4), slow(4), (@noinline function() return 1 end)())

-- No tail calls: a call without end is an error, not an endless loop.
local function loop(x) return loop(x + 1) end
print((pcall(loop, 1)))
local depth = 0
local function down(x) depth += 1 if x == 0 then return "end" end return down(x - 1) end
print(down(1000), depth)

-- Long strings and escapes.
print([[
first line is left out]], [==[a]]b]==], "a\z
      b\65\x42\u{20AC}\'\"\q", '\u{0}' == "\0", #"\
")
goto_ = 1
local t2 = { a = 1; b = 2, 3; [4] = 5, }
print(t2.a, t2.b, t2[1], t2[4]);
(print)("parenthesis")
do return end
