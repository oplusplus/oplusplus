-- Buffers at their ends, NaN keys, freezing while a loop writes, errors in __iter, and loops that wait. Beside it is what Luau 0.751 prints for this.
local out, gsub, tostring, select, concat = print, string.gsub, tostring, select, table.concat
local function print(...) local t = { ... } for i = 1, select("#", ...) do t[i] = gsub(gsub(tostring((select(i, ...))), "%-nan", "nan"), "0x%x%x%x%x%x%x%x%x+", "0x") end out(concat(t, "\t")) end
local function t(f, ...) print(pcall(f, ...)) end
-- NaN keys
local nan = 0/0
t(function() local a = {} a[nan] = 1 end) t(function() return ({})[nan] end) t(function() return rawset({}, nan, 1) end) t(table.find, {nan}, nan) t(function() return {[nan] = 1} end)
t(function() local a = {} for i = 1, 300 do a[i > 290 and nan or i] = i end end)
-- buffers
for _, n in {0, 1, 7, 8, 9} do local b = buffer.create(n)
  for _, k in {"i8","u8","i16","u16","i32","u32","f32","f64"} do for _, o in {0, 1, n - 1, n - 8, n, -1, 2^31, 2^31 - 1, 2^32, 2^32 - 1, 2^53, 1e300, nan, 0.5, -0.5, 1/0} do
    local ok, e = pcall(buffer["read" .. k], b, o) local ok2, e2 = pcall(buffer["write" .. k], b, o, 1) if not ok or not ok2 then print(n, k, o ~= o and "nan" or o, ok, e, ok2, e2) end end end
  for _, x in {{0, 0}, {0, 8}, {1, 2^32 - 1}, {2^31, 2^31}, {n, 0}, {n, 1}, {-1, 1}, {0, -1}} do t(buffer.readstring, b, x[1], x[2]) t(buffer.fill, b, x[1], 65, x[2]) t(buffer.copy, b, x[1], b, 0, x[2]) t(buffer.writestring, b, x[1], "abc", x[2]) t(buffer.readbits, b, x[1], 5) t(buffer.writebits, b, x[1], 32, 77) end
end
t(buffer.create, -1) t(buffer.create, 2^31) t(buffer.create, 2^30 + 1) t(buffer.create, nan) t(buffer.create, "8") t(buffer.fromstring, "") t(buffer.len, buffer.fromstring(""))
-- in compiled loops, one step past the end
local function sum(b, n) local s = 0 for i = 0, n do s += buffer.readu8(b, i) end return s end
local function put(b, n, v) for i = 0, n do buffer.writei32(b, i, v) end end
local b = buffer.create(400) for i = 1, 50 do sum(b, 399) put(b, 396, i) end t(sum, b, 400) t(put, b, 397, 5) t(sum, buffer.create(0), 0) print(sum(b, 399))
local function far(b, a, n) local s = 0 for i = 1, n do s += buffer.readu32(b, a) a += 2^31 end return s end t(far, b, 0, 1) t(far, b, 0, 100) t(far, b, -2^31, 100)
-- freezing while a loop writes
local function fill(a, at) for i = 1, 500 do a[i] = i if i == at then table.freeze(a) end end return #a end
for i = 1, 60 do fill({}, 0) end local a = {} t(fill, a, 333) print(#a, table.isfrozen(a))
local function set(o, at) for i = 1, 500 do o.x = i if i == at then table.freeze(o) end end end for i = 1, 60 do set({x = 0}, 0) end a = {x = 0} t(set, a, 400) print(a.x)
local function ins(o, at) for i = 1, 500 do table.insert(o, i) if i == at then table.freeze(o) end end end for i = 1, 60 do ins({}, 0) end a = {} t(ins, a, 401) print(#a)
local function up(o, at) for i = 1, 500 do o.n += 1 if i == at then table.freeze(o) end end end for i = 1, 60 do up({n = 0}, 0) end a = {n = 0} t(up, a, 77) print(a.n)
-- continue in repeat with a local of the condition
local n = 0 repeat n += 1 local done = n > 5 if n % 2 == 0 then continue end n += 1 until done print(n)
-- errors in __iter, in the iterator, and none
local function over(x) local c = 0 for k, v in x do c += 1 end return c end
for i = 1, 100 do over({1, 2, 3}) end
t(over, setmetatable({}, {__iter = function() error("no") end})) t(over, setmetatable({}, {__iter = function() end})) t(over, setmetatable({}, {__iter = 5})) t(over, setmetatable({}, {__iter = function() return 5 end}))
t(over, setmetatable({1, 2}, {__iter = function(s) return next, s end})) t(over, setmetatable({}, {__iter = function() return function(_, i) i = (i or 0) + 1 if i == 90 then error("at 90") end return i end end}))
t(over, 5) t(over, nil) t(over, "x") t(over, setmetatable({}, {__call = function() return nil end})) t(over, newproxy(true)) t(over, print and function() end)
-- coroutines in loops without pairs
local co = coroutine.wrap(function() for k, v in {10, 20, x = 5} do coroutine.yield(k, v) end for k, v in setmetatable({}, {__iter = function() return coroutine.wrap(function() for i = 1, 3 do coroutine.yield(i, i * i) end end) end}) do coroutine.yield(k, v) end return "end" end)
for i = 1, 7 do print(co()) end
for _ = 1, 100 do local s = 0 for i, v in coroutine.wrap(function() for i = 1, 40 do coroutine.yield(i, 2) end end) do s += i * v end if _ == 100 then print(s) end end
-- changing while going over it
local l = {1, 2, 3, 4, 5} for i, v in l do l[i] = nil if i == 2 then l[4] = 40 end end print(next(l)) l = {1, 2, 3} for i, v in l do if i < 200 then l[#l + 1] = i end end print(#l)
l = {a = 1, b = 2, c = 3, d = 4} local c = 0 for k in l do l[k] = nil c += 1 end print(c, next(l))
t(function() local l = {a = 1} for k in l do l.a = nil for i = 1, 100 do l["n" .. i] = i end end return 1 end)
-- 2^31, 2^53
print(2^53 + 1, 2^53 - 1 + 1 + 1, bit32.band(2^32, 1), bit32.bor(2^31, 0), bit32.lshift(1, 31), bit32.arshift(2^31, 31), bit32.lrotate(2^31, 1))
for _, n in {2^26 + 1, 2^31, -1} do t(table.create, n) end
