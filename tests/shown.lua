-- Strings and numbers with `__tostring`, set, taken away and put back while the code that uses `tostring` and `%s` is hot.
local text = getmetatable("")
local function all()
  local a, b, c = 0, 0, 0
  for i = 1, 300 do
    a = a + #tostring("abc") + #tostring(i)
    b = b + #string.format("%s", "abc") + #string.format("<%s>", i)
    c = c + #string.format("%d", i)
  end
  return a, b, c
end
local function one(x) return tostring(x), (string.format("%s|", x)) end
local function look()
  for i = 1, 100 do one("x") one(i) one(i + 0.5) end
  print(one("x")) print(one(7)) print(one(7.5)) print(all()) print(all())
end
look()
text.__tostring = function(s) return "text" end
look()
text.__tostring = nil
look()
debug.setmetatable(1, { __tostring = function(n) return "a number" end })
look()
debug.setmetatable(1, nil)
look()
text.__tostring = function() return {} end
local a, b = pcall(tostring, "x") local c, d = pcall(string.format, "%s", "x")
text.__tostring = nil
print(a, b, c, d)
print("end", 1, 1.5)

-- Temporary files leave `math.random` alone.
math.randomseed(42) local x = math.random(1e9)
math.randomseed(42) io.tmpfile():close() os.remove(os.tmpname()) print(x == math.random(1e9))
-- `isdst`: run in New York's time, see tests/run.sh.
for _, d in ipairs { { 2026, 11, 1, 1 }, { 2026, 7, 1, 12 }, { 2026, 1, 1, 12 } } do
  for _, dst in ipairs { true, false } do
    local t = { year = d[1], month = d[2], day = d[3], hour = d[4], min = 30, isdst = dst }
    print(os.time(t), t.hour, t.isdst)
  end
end
-- A time that the clocks skip, the zone's name, and years before 1970.
for _, d in ipairs { { 2026, 3, 8, 2 }, { 2018, 3, 11, 2 }, { 2018, 10, 7, 2 }, { 2018, 1, 15, 12 }, { 1950, 7, 1, 0 }, { 2026, 14, -3, 30 } } do
  for _, dst in ipairs { "none", true, false } do
    local t = { year = d[1], month = d[2], day = d[3], hour = d[4], min = 30 }
    if dst ~= "none" then t.isdst = dst end
    local at = os.time(t)
    print(at, t.month, t.day, t.hour, t.min, t.isdst, os.date("%c %Z %z", at), os.date("*t", at).isdst, os.date("!%H %Z %z", at))
  end
end
-- The end of `lines`, lengths that are none, the sign of NaN, and hooks, which other coroutines don't get.
print(select("#", io.lines("/dev/null")()), select("#", io.open("/dev/null"):lines()()))
local f = io.tmpfile() f:write("abc") f:seek("set") print(pcall(f.read, f, -1)) print(pcall(f.read, f, math.maxinteger)) print(f:read(2))
local nan = 0 / 0 print(string.format("%+f|% f|%f|%+.3g|%+8.1f|% e", nan, nan, nan, -nan, -nan, -nan))
local seen, co = 0, coroutine.create(function() for i = 1, 10 do load("return 1")() end end)
debug.sethook(function() seen = seen + 1 end, "c") coroutine.resume(co) debug.sethook() print(seen, debug.gethook())
local co = coroutine.create(function() return debug.gethook() end) debug.sethook(print, "", 1000000) print(coroutine.resume(co)) debug.sethook()
-- `require` when a searcher replaces the list.
local old = package.searchers
local new = { function() package.searchers = { function() return "no" end } collectgarbage() local t = {} for i = 1, 100 do t[i] = { i } end return "first" end }
for i = 1, 5 do new[i + 1] = function() return "then " .. i end end
package.searchers = new new = nil
print(pcall(require, "no.such.module")) package.searchers = old
