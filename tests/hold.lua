-- Built-in functions that hold a value while they call Lua, which collects garbage. `sort` lost those from `__index`, up to 0.6.
local function junk() for i = 1, 300 do local t = { i, tostring(i) .. "x" } end collectgarbage() for i = 1, 300 do local t = { tag = -i } end end
local function proxy(n) return setmetatable({}, { __len = function() return n end, __index = function(_, k) local v = { tag = k, s = "s" .. k } junk() return v end, __newindex = function(t, k, v) junk() rawset(t, k, v) end }) end
local function P(name, f) print(name, pcall(f)) end
local function tags(...) local r = {} for i = 1, select("#", ...) do local v = select(i, ...) r[i] = type(v) == "table" and tostring(rawget(v, "tag")) .. tostring(rawget(v, "s")) or tostring(v) end return table.concat(r, " ") end
P("sort", function() local t = proxy(5) local bad = 0 table.sort(t, function(a, b) if type(a.tag) ~= "number" or a.tag < 1 or type(b.tag) ~= "number" or b.tag < 1 then bad = bad + 1 return false end return a.tag > b.tag end) local r = {} for i = 1, 5 do r[i] = rawget(t, i) end return bad, tags(table.unpack(r, 1, 5)) end)
P("unpack", function() return tags(table.unpack(proxy(4))) end)
P("remove", function() local t = proxy(4) return tags(table.remove(t, 2), rawget(t, 2), rawget(t, 3)) end)
P("insert", function() local t = proxy(4) table.insert(t, 2, { tag = "new", s = "" .. 1 }) return tags(rawget(t, 2), rawget(t, 3), rawget(t, 5)) end)
P("move", function() local d = setmetatable({}, { __newindex = function(t, k, v) junk() rawset(t, k, v) end }) table.move(proxy(4), 1, 4, 1, d) return tags(d[1], d[2], d[4]) end)
P("concat", function() local t = setmetatable({}, { __len = function() return 4 end, __index = function(_, k) local s = ("e" .. k):rep(10) junk() return s end }) return table.concat(t, ("," .. 5):rep(2)) end)
P("gsub fn", function() return ("abcd"):gsub("%w", function(c) local s = (c .. c):rep(12) junk() return s end) end)
P("gsub tab", function() return ("abcd"):gsub("%w", setmetatable({}, { __index = function(_, c) local s = (c .. "-"):rep(12) junk() return s end })) end)
P("gmatch", function() local r = {} for a, b in (("ab "):rep(5) .. "cd"):gmatch("(%w)(%w)") do junk() r[#r + 1] = a .. b end return table.concat(r, ",") end)
P("format", function() local function o(k) return setmetatable({}, { __tostring = function() local s = ("o" .. k):rep(15) junk() return s end }) end return string.format("%s|%s|%s", o(1), o(2), o(3)) end)
P("tostring", function() return tostring(setmetatable({}, { __name = "N" .. 1, __tostring = function() local s = ("z" .. 1):rep(20) junk() return s end })) end)
P("concat op", function() local m = {} m.__concat = function(a, b) local v = setmetatable({ s = (type(a) == "table" and a.s or a) .. (type(b) == "table" and b.s or b) }, m) junk() return v end return (("x" .. 1):rep(3) .. ("y" .. 2) .. setmetatable({ s = "z" .. 3 }, m) .. ("w" .. 4)).s end)
P("ipairs", function() local r = {} for i, v in ipairs(setmetatable({}, { __index = function(_, k) if k < 5 then local v = { tag = k, s = "i" .. k } junk() return v end end })) do junk() r[i] = tags(v) end return table.concat(r, " ") end)
P("pairs", function() local r = {} for k, v in pairs(setmetatable({}, { __pairs = function() local s = { tag = "st" .. 1 } junk() return function(s, k) k = (k or 0) + 1 if k < 4 then local v = { tag = k, s = s.tag } junk() return k, v end end, s, nil end })) do r[#r + 1] = tags(v) end return table.concat(r, " ") end)
P("load", function() local n = 0 return load(function() n = n + 1 local s = ({ "return ", "'abc", "def' .. ", "'gh'" })[n] s = s and (s .. " "):sub(1, -2) junk() return s end)() end)
P("xpcall", function() return tags(select(2, xpcall(function() error({ tag = "e" .. 1, s = "" }) end, function(e) junk() return e end))) end)
P("close", function() local log = {} local ok, e = pcall(function() local a <close> = setmetatable({}, { __close = function(_, e) junk() log[#log + 1] = e.tag end }) local b <close> = setmetatable({}, { __close = function(_, e) junk() log[#log + 1] = e.tag error({ tag = "in" .. 2 }) end }) error({ tag = "out" .. 1 }) end) return e.tag, table.concat(log, " ") end)
P("closeret", function() local function f() local a <close> = setmetatable({}, { __close = function() junk() end }) return { tag = 1, s = "r" .. 1 }, { tag = 2, s = "r" .. 2 } end return tags(f()) end)
P("wrap", function() local co = coroutine.wrap(function(a) while true do junk() a = coroutine.yield({ tag = a.tag + 1, s = "c" .. a.tag }) end end) local v = { tag = 0 } for i = 1, 5 do v = co(v) junk() end return tags(v) end)
P("eq lt", function() local m = {} m.__lt = function(a, b) junk() return a.v < b.v end m.__index = function(_, k) junk() return "d" .. k end local t = {} for i = 1, 9 do t[i] = setmetatable({ v = i * 7 % 9 }, m) end table.sort(t) local r = {} for i = 1, 9 do r[i] = t[i].v end return table.concat(r, " "), t[1].zz end)
P("next", function() local t = setmetatable({}, { __newindex = function(t, k, v) junk() rawset(t, k, v) end }) for i = 1, 5 do t["k" .. i] = { tag = i, s = "n" .. i } end local n = 0 for k, v in next, t do junk() n = n + v.tag end return n end)
P("os.time", function() return os.time(setmetatable({}, { __index = function(_, k) junk() return ({ year = "20" .. 20, month = "0" .. 1, day = "1" .. 1, hour = "1" .. 2 })[k] end })) end)
P("open", function() return tostring(select(2, pcall(require, "no.such" .. 1))):sub(1, 30) end)
