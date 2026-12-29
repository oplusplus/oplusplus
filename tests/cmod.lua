-- Modules written in C: prints the same in O++ and C Lua. cmod.so has to be in package.cpath.
local c = require("cmod")
local function show(...) local t = table.pack(...) for i = 1, t.n do t[i] = tostring(t[i]):gsub("0x%x+", "ADDR") end print(table.concat(t, " ")) end
print(c.name, require("cmod.sub"), c.later, package.loaded.cmod == c, select("#", require("cmod")))
print(c.values(1, 2.5, 3.0, "7", "0x10", " 5 ", "x", nil, true, false, {}, print, c.sum, show, io.stdout, coroutine.create(print)))
show(c.stack())
local t = setmetatable({ 10, 20, 30, k = "kv" }, { __index = function(_, k) return "auto " .. k end, __len = function() return 77 end })
local r = c.tables(t)
show(r.x, r[1], r[2], r.raw, r.p, r.len, r.len2, r.rawlen, r.sum, r.sub.nine)

local p = c.point(1.5, "first") + c.point(2)
show(p:get()) show(c.point(4, "tag"):get())
show(pcall(p.get, 1)) show(pcall(p.get, io.stdout)) show(pcall(c.point, "x")) show(pcall(function() return p.x.y end))
p = nil
for _ = 1, 100 do c.point(1) end
collectgarbage() collectgarbage()
show(c.freed())

local n = c.counter(10, 5)
show(n()) show(n()) show(pcall(c.counter, 1)) show(pcall(c.counter, 1, 1.5)) show(debug.getupvalue(n, 1)) show(debug.setupvalue(n, 2, 100)) show(n())
show(c.sum == c.sum, c.counter(1, 1) == c.counter(1, 1), rawequal(c.sum, c.fail), debug.getinfo(c.sum, "S").what)
for i = 1, 7 do show(pcall(c.fail, i)) show(table.concat(c.protect(c.fail, i), " ", 1, 3)) end
show(pcall(c.fail, 5, "three")) show(c.fail(5, "one"))
for _, f in ipairs { function(a, b) return a, b, 3 end, function() error("e") end, function() error({}) end, function() error() end, function() return end } do
  local q = c.protect(f, 1, 2)
  show(q[1], q[2], q[3], q[5], q[6], q[7])
end
local function back(i, f) if i % 2 == 0 then return c.depth(i, back) end return select(1, c.depth(i, f)) end
show(pcall(back, 40, back)) show(pcall(c.depth, 3, function(...) return ... end))
local function deep(i) return c.depth(i + 2, deep) end
local ok, e = pcall(deep, 1) show(ok, e:match("C stack overflow") or e)
show(c.load("return 1 + 1")) show(c.load("return +")) show(c.load("return 6 * 7") == 0, select(2, c.load("return 6 * 7"))())
local b = c.buffers(50000) show(#b, b:sub(1, 30), b:sub(-20))
show(c.refs("a")) local function named(first) show(c.who()) end named("local value")
show(c.dump(function(a) return a * 2 end)(21))

local co = coroutine.wrap(function(...) local a, b = c.yield(...) show("resumed", a, b) return c.yield(a + b) end)
show(co(1, 2, 3)) show(co(4, 5)) show(co("last"))
show(pcall(c.yield, 1)) show(coroutine.wrap(function() return pcall(c.protect, c.yield) end)())
local function closer(name) return setmetatable({}, { __close = function(_, e) print("close", name, e) end }) end
show(c.closing(closer("a"), closer("b")))
show(pcall(c.closing, {}, nil))
show(c.closing(nil, false))
-- An error closes what is pending too, the last one first, and an error while closing takes the place of the one before.
local function bad(name) return setmetatable({}, { __close = function(_, e) print("close", name, e) error("from " .. name, 0) end }) end
for how = 1, 5 do show(pcall(c.failing, how, closer("a"), closer("b"), function() error("called", 0) end)) end
show(pcall(c.failing, 1, closer("a"), bad("b"))) show(pcall(c.failing, 1, bad("a"), bad("b"))) show(pcall(c.failing, 5, closer("a"), bad("b")))
show(pcall(c.failing, 2, closer("a"), closer("b"), function() return c.failing(1, closer("inner a"), closer("inner b")) end))
do local ok, e = pcall(function() local x <close> = closer("outer") c.failing(1, closer("a"), closer("b")) end) show(ok, e) end
for i = 1, 300 do pcall(c.failing, 1, setmetatable({}, { __close = function() collectgarbage("step") end }), nil) end
show(coroutine.wrap(function() return pcall(c.failing, 1, closer("a"), closer("b")) end)())
show(c.keep("precious " .. 1))
collectgarbage("generational") show(c.keep("precious " .. 2)) collectgarbage("incremental")
show(pcall(string.rep)) show(table.unpack(table.pack(c.sum(table.unpack({ 1, 2, 3.5 })))))

-- Coroutines from C.
local function drive(...) local t, th = c.drive(...) for i = 1, #t do show(t[i]) end show(type(th), coroutine.status(th)) return th end
drive(function(...) show("started", ...) local a, b = coroutine.yield(1, 2.5) show("got", a, b) show(coroutine.yield("s", a + b)) return "end", nil, 3 end, 10, nil, 20)
drive(function() return end) drive(print, "native", 1) drive(c.sum, 1, 2) drive(c.yield, 5, "x")
drive(function() local x <close> = closer("x") for i = 1, 100 do coroutine.yield(i) end end)
drive(function(a) local function inner(v) error("oops " .. v) end coroutine.yield() inner(a) end, 5)
drive(function() local x <close> = closer("y") error("in y", 0) end)
drive(function() for i = 1, 3 do local t, th = c.drive(function(v) coroutine.yield(v) return v * 2 end, i) show(#t, t[1], t[3], coroutine.yield(i)) end end)
drive(function() show(pcall(coroutine.yield, "in pcall")) show(select(2, pcall(error, "e"))) show(c.sum(coroutine.yield(4), 1)) end)
drive(coroutine.wrap(function() coroutine.yield(1) return 2 end)) drive("not a function") drive(setmetatable({}, { __call = function(self, a) return a, coroutine.yield(a) end }), 9)
show(c.again(function(i) local s = 0 for k = 1, i % 7 do s = s + k end return s end, 5000)) show(c.again(c.sum, 100)) show(pcall(c.again, function(i) if i == 50 then error("at 50") end return i end, 99))
show(c.spare(function() return "called" end)) show(c.spare(function() error("bad", 0) end))
local waiting = coroutine.create(function(p) local q = 5 coroutine.yield(p, q) error("later") end)
show(c.look(waiting)) show(c.resume(waiting, "arg")) show(c.look(waiting)) show(pcall(c.look, 1)) show(c.look((coroutine.running())))
show(coroutine.resume(waiting)) show(c.look(waiting)) show(c.resume(waiting)) show(coroutine.resume(waiting))
local gen = coroutine.create(function(n) for i = 1, n do n = n + coroutine.yield(i) end return "over", n end)
for i = 1, 6 do show((i % 2 == 0 and c.resume or coroutine.resume)(gen, 3)) end
show(c.resume(coroutine.create(function() return c.resume(coroutine.running()) end)))
local self self = coroutine.create(function() local ok = c.resume(coroutine.create(function() return c.resume(self) end)) return ok end) show(c.resume(self))
do -- many at once, with garbage in between
  local list, total = {}, 0
  for i = 1, 300 do list[i] = coroutine.create(function(a) local t = { a } while true do t[#t + 1] = coroutine.yield(#t + t[1]) end end) end
  for r = 1, 30 do for i = 1, 300 do local _, v = (r % 3 == 0 and coroutine.resume or c.resume)(list[i], i) total = total + v end end
  show(total)
  for i = 1, 3000 do c.drive(function(v) coroutine.yield({ v }) return { v } end, i) end
end

-- A callback in a loop that gets compiled.
local s = 0
for i = 1, 200000 do s = s + c.sum(i, 1) end
show(s)
show(package.loadlib("/no/such.so", "f") == nil, select(3, package.loadlib("/no/such.so", "f")))
local file = package.searchpath("cmod", package.cpath)
show(select(3, package.loadlib(file, "missing")), package.loadlib(file, "luaopen_cmod_sub")(), package.loadlib(file, "*"))
