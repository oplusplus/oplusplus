-- How many values fit, long messages, and metamethods that are no functions. Beside it is what Luau 0.751 prints for this.
local out, gsub, tostring, select, concat = print, string.gsub, tostring, select, table.concat
local function print(...) local t = { ... } for i = 1, select("#", ...) do t[i] = gsub(gsub(tostring((select(i, ...))), "%-nan", "nan"), "0x%x%x%x%x%x%x%x%x+", "0x") end out(concat(t, "\t")) end
do
-- After "too many results to resume" a coroutine is dead here and "suspended" there.
for _, n in {7990, 7997, 7998, 7999, 8000} do
  local v = table.create(n, 2)
  local function u() return table.unpack(v) end
  local co = coroutine.create(function(...) return ... end)
  local function short(...) local a, b = ... print(n, select("#", ...), a, type(b) == "string" and b or type(b)) end
  short(pcall(u))
  short(pcall(function() return coroutine.resume(co, u()) end)) if n ~= 7999 then print(coroutine.status(co)) end
  co = coroutine.create(function() return u() end) short(pcall(coroutine.resume, co)) if n ~= 7999 then print(coroutine.status(co)) end
  co = coroutine.create(function() coroutine.yield(u()) end) short(pcall(coroutine.resume, co)) if n ~= 7999 then print(coroutine.status(co)) end short(pcall(coroutine.resume, co))
  co = coroutine.wrap(function() return u() end) short(pcall(co))
  co = coroutine.wrap(function(...) coroutine.yield(u()) end) short(pcall(co))
  co = coroutine.create(function(...) short("in", coroutine.yield()) end) coroutine.resume(co) short(pcall(function() return coroutine.resume(co, u()) end))
  short(pcall(function() return string.byte(string.rep("a", n), 1, -1) end)) short(pcall(function() return utf8.codepoint(string.rep("a", n), 1, -1) end))
  short(pcall(function() return select(1, u()) end)) short(pcall(function() return string.char(string.byte(string.rep("a", n), 1, -1)) end))
  short(pcall(function() return unpack({}, 1, n) end)) short(pcall(function() return string.unpack(string.rep("b", n), string.rep("a", n)) end))
end
print(pcall(unpack, {}, 1, 1e8)) print(pcall(unpack, {}, -2^31, 2^31-1)) print(pcall(unpack, {}, 0, 2^31-1))

end
do
for n = 7995, 8001 do local s = string.rep("a", n)
print(n, pcall(function() return (select("#", string.byte(s, 1, -1))) end)) print(n, pcall(function() return (select("#", utf8.codepoint(s, 1, -1))) end)) 
print(n, pcall(function() return (select("#", string.byte(s, 1, -1, 5))) end)) print(n, pcall(function() return select("#", utf8.codepoint(s, 2, -1)) end)) end

end
do
local s = string.rep("x", 600)
local function n(...) local ok, e = pcall(...) print(ok, #e, e:sub(1, 30), e:sub(-10)) end
n(function() assert(false, s) end) n(function() error(s) end) n(function() local t = nil return t[s] end) n(function() assert(false, "a\0b") end)
n(string.rep, {}, s) n(function() string.format("%" .. s) end) n(function() return s + 1 end) n(function() return {} .. s end) n(assert, false, s) n(loadstring(s .. "=nil " .. s .. "()"))
print(#select(2, loadstring(s))) print(#select(2, loadstring("x = = " .. s))) n(function() local t = table.freeze({}) t[s] = 1 end) n(function() return ({})[s][s] end) n(function() ({})[s]() end)

end
do
print(pcall(function() assert(nil) end)) print(pcall(function() assert() end)) print(pcall(assert, false)) print(pcall(function() assert(false, "epic") end))
print(pcall(function() assert(false, 5) end)) print(pcall(function() assert(false, {}) end)) print(pcall(function() assert(false, nil) end))
local t = {1}
setmetatable(t, { __len = 42 }) print(pcall(function() return #t end))
setmetatable(t, { __index = 42 }) print(pcall(function() return t.x end))
setmetatable(t, { __add = 42 }) print(pcall(function() return t+1 end))
setmetatable(t, { __eq = 42 }) print(pcall(function() return t=={} end))
setmetatable(t, { __lt = 42 }) print(pcall(function() return t<t end))
setmetatable(t, { __concat = 42 }) print(pcall(function() return t.."x" end))
setmetatable(t, { __newindex = 42 }) print(pcall(function() t.x=1 end))
setmetatable(t, { __call = 42 }) print(pcall(function() t() end))
setmetatable(t, { __iter = 42 }) print(pcall(function() for x in t do end end))
setmetatable(t, { __unm = 42 }) print(pcall(function() return -t end))
setmetatable(t, { __tostring = 42 }) print(pcall(function() return tostring(t) end))
local co = coroutine.create(function() end) coroutine.resume(co)
print(pcall(coroutine.finally, co, print))

end
