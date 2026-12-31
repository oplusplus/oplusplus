-- What the compiler takes and what it says about the rest: each piece between the lines is a source of its own.
-- Beside it is what Luau 0.751 prints for this. Two things are not the same and not here: for some characters that look like ASCII ones Luau says
-- which, and `until` may use a variable that `continue` jumped over in an inner function, if it never changes and is a constant.
local list = [==[
goto a
----
end
----
local function f() end end
----
break
----
continue
----
while true do continue end
----
while true do break print(1) end
----
while true do continue print(1) end
----
while true do local continue = 1 continue() end
----
while true do continue = 1 end
----
while true do continue, x = 1, 2 end
----
return
;
----
return;;
----
;
----
f();; g()
----
a.b:c = 1
----
f() = 1
----
f() += 1
----
f(), x = 1
----
x, f() = 1
----
(x) = 1
----
(x).y = 1
----
x
----
x.y
----
x += 1, 2
----
x, y += 1
----
x +=
----
--[[ abc
----
x = --[[ abc
----
x = [[ abc
----
x = 'abc
----
x = "a
b"
----
x = [=abc
----
x = '\xg1'
----
x = '\300'
----
x = '\u{110000}'
----
x = '\u{}'
----
x = '\u{41}\x41\65\z   b\q\
c'
----
x = 0x
----
x = 0b12
----
x = 1e
----
x = 1__000_
----
x = 1.2.3
----
x = 3x
----
x = 0xfg
----
x = 08
----
x = 1e+
----
x = .5
----
x = 5..2
----
x = ``
----
x = `a{1}b{2}c`
----
x = `a{}`
----
x = `a{1`
----
x = `a{1 2}`
----
x = `a{{1}}`
----
x = `a{1}{{`
----
x = `a
----
x = `a{1}b
----
x = `a{(1}`
----
x = `a{{a=1}.a}`
----
x = `a{ {a=1}.a }`
----
x = `a\q\{{1}\u{41}`
----
f`a`
----
f`a{1}`
----
f(`a{1}`)
----
x = `\xzz`
----
x = `a{1}\xzz`
----
x = `a{1`; y = 2
----
x = `a{f(1`
----
local x: number = 1
----
local x: = 1
----
local x: number? | string = 1
----
local x: number & string | nil = 1
----
local x: | number | string
----
local x: & number
----
local x: (number)
----
local x: (number, string)
----
local x: ()
----
local x: () -> ()
----
local x: () -> (number, ...string)
----
local x: (a: number, b: string) -> nil
----
local x: (a: number)
----
local x: <T>(T) -> T
----
local x: <T>(T)
----
local x: (number): string
----
local x: {number}
----
local x: {number, string}
----
local x: {[string]: number, x: string; y: any}
----
local x: {[string]: number, [number]: string}
----
local x: {["a b"]: number, read x: number, write y: string}
----
local x: {read number}
----
local x: {x: number
----
local x: { x number }
----
local x: typeof(f(1, ...))
----
local x: typeof f
----
local x: a.b<c, ...d>
----
local x: a.b.c
----
local x: T...
----
local x: ...number
----
local x: "a" | 'b' | true | nil
----
local x: `a`
----
local x: `a{1}`
----
local x: function
----
local x: 5
----
local x: @native number
----
local x: number...
----
local x: Array<Array<number>>
----
local x: Array<>
----
local x: Array<number,>
----
local x: Array<(number, string), T...>
----
local x: Array<(number)>
----
local x: Array<(number) -> string>
----
local x: Array<(number)?>
----
local x: (number)?
----
local x: ((number) -> string)?
----
local x: number??
----
type x = number
----
type x
----
type = 1
----
type(x)
----
type x<T> = {T}
----
type x<T, U...> = (T, U...) -> ()
----
type x<T = number, U> = T
----
type x<T...= ...number> = T
----
type x<T... = number> = T
----
type x<T... = (number, string)> = T
----
type x<T..., U> = T
----
type x<> = T
----
export type x = number
----
export x = 1
----
export type
----
do export type x = number end
----
type function f(x) return x end
----
type function f(x) return g(x) end
----
local y type function f(x) return y end
----
type function = 1
----
function f<T>(x: T, ...: number): T end
----
function f<T...>(...: T...): T... end
----
function f(...: ) end
----
function f(x: number) -> number end
----
function f(x): number, string end
----
function f(x): (number, string) end
----
function f(x): (number) -> string end
----
function f(x): (a: number) end
----
function f(x,) end
----
function f(..., x) end
----
function f(x y) end
----
function f(1) end
----
function f(
----
function () end
----
function f.g.h:i() end
----
function f:g.h() end
----
function f[1]() end
----
local function f.g() end
----
local x, y = 1
----
local x <const> = 1
----
local 1
----
local x = 
----
local x = 1 2
----
const x = 1
----
const x
----
const x, y = 1
----
const x, y = f()
----
const x, y = ...
----
const x = 1 x = 2
----
const x = 1 x += 2
----
const x = {} x.y = 2
----
const x = 1 function x() end
----
const x = 1 local x = 2 x = 3
----
const function f() f = 1 end
----
const x = 1 return function() x = 2 end
----
const x = f() return function() x = 2 end
----
const = 1
----
const(1)
----
for i = 1 do end
----
for i = 1, 2 end
----
for i = 1, 2, 3, 4 do end
----
for i in 5 do end
----
for i in 5
----
for i, do end
----
for i, j = 1, 2 do end
----
for i: number, j: string in f do end
----
for i: number = 1, 2 do i = 3 end
----
for 1 = 1, 2 do end
----
for i do end
----
for i.x in 5 do end
----
if x then
----
if x else end
----
if x then elseif y then else end
----
if x then else elseif y then end
----
if x then
  if y then
 end
----
while x do
  if y then
  end
  while z do
end
----
do
  do
   x = 1
end
----
repeat local x until x
----
repeat x = 1
----
repeat until
----
repeat if a then continue end local b = 1 until b
----
repeat if a then continue end local b = 1 until c
----
repeat local b = 1 if a then continue end until b
----
repeat if a then continue end local b = 1 until f(function(b) return b end)
----
repeat if a then continue end local b local c local d until c or b
----
repeat do continue end local b local c until typeof(b)
----
repeat local x = 1 repeat continue until x local y until y
----
x = if a then b else c
----
x = if a then b
----
x = if a then b elseif c then d else e
----
x = if a then b elseif c then d
----
x = if a b else c
----
x = if local y = f() then y else 2
----
if local x = f() then print(x) else end
----
if local x = f() then print(x) elseif local y = g() then print(y) end
----
if local x, y = f() then end
----
if local x then end
----
if const x = f() then x = 1 end
----
if const then end
----
while local x = f() do print(x) end
----
while const x = f() do x = 1 end
----
x = {1, 2, 3; a = 1, [2] = 3}
----
x = {1 2}
----
x = {a = 1 b = 2}
----
x = {a = 1
----
x = {[1] 2}
----
x = {[1 = 2}
----
x = (a = 1)
----
x = (1
----
x = f(1
----
x = f(1,)
----
x = f(1 2)
----
x = a[1
----
x = a:b
----
x = a:b.c
----
a:1()
----
a.1 = 2
----
x = a.
----
x = a.end
----
x = a
(b)()
----
a
(b)()
----
x = a:b
(c)
----
x = a
{b}
----
x = f"a" "b" {} ()
----
x = ("a"):rep(3)
----
x = "a":rep(3)
----
x = a !b
----
x = !a
----
x = a != b
----
x = a && b
----
x = a || b
----
x = a & b
----
x = a | b
----
x = a << b
----
x = a >> b
----
x = a ~ b
----
x = ~a
----
x = a // b
----
x = not not a
----
x = - - a
----
x = -a ^ -b ^ c
----
x = a :: number
----
x = a :: number :: string
----
x = a :: number + 1
----
x = -a :: number
----
x = f() :: any, 2
----
x = ... :: any
----
f() :: any
----
(f() :: any)()
----
a :: number = 1
----
x = f<<number>>(1)
----
x = f<<>>(1)
----
f<<number>>(1)
----
f<<number, string>>
----
x = a:b<<number>>(1)
----
a:b<<number>>(1)
----
x = a < b
----
x = a < < b
----
@native function f() end
----
@native local function f() end
----
@native local x = 1
----
@native x = 1
----
@foo function f() end
----
@native @native function f() end
----
@[native, checked] function f() end
----
@[native, native] function f() end
----
@[] function f() end
----
@ function f() end
----
@[deprecated {use = "x"}] function f() end
----
@[deprecated({use = "x", reason = "y"})] function f() end
----
@[deprecated("x")] function f() end
----
@[deprecated(x)] function f() end
----
@[native
----
@noinline function f() end
----
x = @native function() end
----
x = @native 5
----
@native const function f() end
----
@native
----
export local x = 1
----
export const x = 1
----
export const x
----
export function f() end
----
export local function f() end
----
export const function f() end
----
export x
----
export local x = 1 return x
----
return export local x = 1
----
export local x = 1 export local x = 2
----
do export local x = 1 end
----
export local x, y = 1, 2 x = 3 y += 1 return
----
export const x = 1 x = 2
----
export function f() end f = 1
----
if x then return end export local x = 1
----
function g() return 1 end export local x = 1
----
export type x = number return 1
----
return ...
----
function f() return ... end
----
function f(...) return function() return ... end end
----
local x = function(...) return ... end
----
x = $
----
x = é
----
x = "é"
----
x = a?
----
x = a?.b
----
x = a and b or c and not d
----
x = 1 .. 2 .. 3
----
x = 1 < 2 < 3
----
x = a.b["c"].d{1}.e'x'
----
x = #a
----
x = function end
----
x = function(a, b: number, ...): () end
----
x = function f() end
----
class A end
----
declare x: number
----
declare function f(): number
----
local class = 1 class(2)
----
x == 1
----
x = 1 = 2
----
x = and
----
x = nil.x
----
x = (nil).x
----
x = {}.x
----
x = 'a'.x
----
x = [[a
b]]
----
# comment
----
#!/usr/bin/luau
x = 1
----
x = "a\
b" y = = 1
----
x = [[

]] y = = 1
----
::a::
----
local a <close> = 1
----
x = 1; ; y = 2
----
x = 1 y = 2 z
----
until x
----
else
----
function f() return 1, end
----
return 1,
----
f(function() end end)
----
f(function()
  x = 1
)
----
x = {
  a = function()
    if b then
  end,
}
----
local t = {
  a = 1,
  b = 2
c = 3
]==]
local at = 1
while at do
  local from, to = string.find(list, "\n----\n", at, true)
  local src = string.sub(list, at, (from or #list) - 1)
  local f, e = loadstring(src, "=s")
  print(f and "ok" or e)
  at = to and to + 1
end
-- Nesting, and long names of sources.
local function try(s, name) local f, e = loadstring(s, name or "=s") print(f and "ok" or e) end
for _, n in ipairs({ 199, 990, 1100 }) do
  try("return " .. string.rep("(", n) .. "1" .. string.rep(")", n))
  try(string.rep("do ", n) .. string.rep("end ", n))
  try("return " .. string.rep("-", 1) .. string.rep(" -", n) .. "1")
  try("local x: " .. string.rep("{", n) .. "a" .. string.rep("}", n))
  try("local x: " .. string.rep("a|", n) .. "b")
  try("x = " .. string.rep("if a then b else ", n) .. "c")
end
for _, n in ipairs({ 10, 100, 300 }) do
  local s = "x = = 1 --" .. string.rep("a", n)
  try(s, s) try(s, "=" .. s) try(s, "@" .. s) try("\n" .. s, "a\n" .. s)
end
-- Bytecode is no source.
for _, s in ipairs({ "\27", "\27Lua", "\27LuaU\0\25\147\r\n\26\n", "\27LJ\2" }) do try(s) end
