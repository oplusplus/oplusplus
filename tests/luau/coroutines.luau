-- Coroutines, debug.info, tracebacks and environments. Beside it is what Luau 0.751 prints for this.
local out, gsub, tostring, select, concat = print, string.gsub, tostring, select, table.concat
local function print(...) local t = { ... } for i = 1, select("#", ...) do t[i] = gsub(gsub(tostring((select(i, ...))), "%-nan", "nan"), "0x%x%x%x%x%x%x%x%x+", "0x") end out(concat(t, "\t")) end
do
-- coroutines
local function show(...) print(select("#", ...), ...) end
local co
co = coroutine.create(function(a, b) local c = coroutine.yield(a + b) local d, e = coroutine.yield(c * 2) return d, e, "end" end)
show(coroutine.resume(co, 1, 2)) show(coroutine.resume(co, 10)) show(coroutine.resume(co, 7, 8)) show(coroutine.resume(co)) print(coroutine.status(co))
co = coroutine.wrap(function() error("in wrap") end) show(pcall(co)) show(pcall(co))
co = coroutine.wrap(function() error({}) end) print(type(select(2, pcall(co))))
co = coroutine.wrap(function() error(12, 0) end) show(pcall(co))
co = coroutine.wrap(function() return coroutine.resume(coroutine.running()) end) show(co())
local a a = coroutine.create(function() local b = coroutine.create(function() return coroutine.resume(a) end) return coroutine.resume(b) end) show(coroutine.resume(a))
show(pcall(coroutine.resume, 1)) show(pcall(coroutine.resume)) show(pcall(coroutine.create, 1)) show(pcall(coroutine.create, print)) show(pcall(coroutine.wrap, nil)) show(pcall(coroutine.status, {})) show(pcall(coroutine.close, nil))
show(coroutine.close(coroutine.create(print))) co = coroutine.create(function() error("x") end) coroutine.resume(co) show(coroutine.close(co)) show(coroutine.close(co))
show(pcall(coroutine.close, coroutine.running()))
co = coroutine.create(function() local t = setmetatable({}, {__index = function(t, k) return coroutine.yield(k) end}) return t.x end) show(coroutine.resume(co)) show(coroutine.resume(co, 5))
co = coroutine.create(function() table.sort({3, 2, 1}, function(a, b) coroutine.yield() return a < b end) end) show(coroutine.resume(co))
co = coroutine.create(function() for i in function() return coroutine.yield("it") end do print("got", i) end return "done" end) show(coroutine.resume(co)) show(coroutine.resume(co, 1)) show(coroutine.resume(co, nil))
co = coroutine.create(function() return pcall(coroutine.yield, 1) end) show(coroutine.resume(co)) show(coroutine.resume(co, "z"))
co = coroutine.create(function() return xpcall(function() coroutine.yield(1) error("late") end, function(m) return "h:" .. m end) end) show(coroutine.resume(co)) show(coroutine.resume(co))
-- finally
co = coroutine.create(function() coroutine.yield() return 1, 2 end)
coroutine.finally(co, function(...) show("a", ...) end) coroutine.finally(co, function(...) show("b", ...) coroutine.yield("from finalizer") end)
show(coroutine.resume(co)) local out = coroutine.create(function() return coroutine.resume(co) end) show(coroutine.resume(out)) show(coroutine.resume(out))
co = coroutine.create(print) coroutine.finally(co, function(...) show(...) end) show(coroutine.close(co)) print(coroutine.status(co))
co = coroutine.create(function() error("bad") end) coroutine.finally(co, function(...) show(...) error("worse") end) show(coroutine.resume(co))
co = coroutine.wrap(function() coroutine.finally(coroutine.running(), print) return 5 end) show(pcall(co))
-- names
print(debug.traceback()) print(debug.traceback("msg")) print(debug.traceback("msg", 1)) print(debug.traceback(co and coroutine.create(print)))
local function named() print(debug.info(1, "slnaf")) print(debug.info(2, "sl")) print(debug.traceback("in named", 2)) end named()
print(debug.info(print, "slna")) print(debug.info(named, "na")) print(pcall(debug.info, 1, "x")) print(pcall(debug.info, 1)) print(debug.info(50, "s")) print(pcall(debug.info, "a", "s")) print(pcall(debug.info, -1, "s"))
co = coroutine.create(function() local function inner() coroutine.yield() end inner() end) coroutine.resume(co) print(debug.traceback(co)) print(debug.traceback(co, "m", 1)) print(debug.info(co, 1, "sln"))
-- env
local env = setmetatable({}, {__index = getfenv()}) local function f() x = 1 return x, y end setfenv(f, env) y = 9 show(f()) print(rawget(env, "x"), x) print(getfenv(f) == env, getfenv(1) == getfenv(), getfenv(print) == getfenv(0))
show(pcall(setfenv, print, {})) show(pcall(setfenv, 1)) show(pcall(getfenv, -1)) show(pcall(getfenv, 100)) show(pcall(setfenv, 100, {}))
setfenv(1, {print = print, pcall = pcall, show = show}) print(string) print(pcall(function() return string.rep end))

end
