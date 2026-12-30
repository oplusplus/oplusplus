-- Code that runs often enough to be compiled. Beside it is what Luau 0.751 prints for this.
local out, gsub, tostring, select, concat = print, string.gsub, tostring, select, table.concat
local function print(...) local t = { ... } for i = 1, select("#", ...) do t[i] = gsub(gsub(tostring((select(i, ...))), "%-nan", "nan"), "0x%x%x%x%x%x%x%x%x+", "0x") end out(concat(t, "\t")) end
do
--!strict
-- hot code: frozen tables, inserts, NaN steps, tostring, iteration, metamethods, inside functions and at the top
local function show(...) print(...) end
local fr = table.freeze({1, 2, 3, x = 1})
local function ins(t, v) table.insert(t, v) end local function set(t, k, v) t[k] = v end local function setx(t, v) t.x = v end local function rem(t) return table.remove(t) end
local function push(t, v) t[#t + 1] = v end local function pop(t) t[#t] = nil end local function up(t) t.x += 1 end
local l = {} for i = 1, 400 do ins(l, i) push(l, i) set(l, 1, i) pop(l) rem(l) push(l, 5) local o = {x = 0, y = 1} setx(o, i) up(o) end show(#l, l[1], l[400])
for _, f in {ins, push, setx} do show(pcall(f, fr, 9)) end show(pcall(set, fr, 1, 2)) show(pcall(set, fr, "new", 2)) show(pcall(pop, fr)) show(pcall(rem, fr)) show(pcall(up, fr)) show(pcall(rawset, fr, 1, 1)) show(#fr, fr.x)
local function late(n) local t = {1, 2, 3, x = 0} local ok, e = pcall(function() for i = 1, n do t.x = i t[2] = i if i == n - 5 then table.freeze(t) end end end) return ok, e, t.x, t[2] end
show(late(400)) show(late(50)) show(late(10))
local function late2(n) local t = {} local ok, e = pcall(function() for i = 1, n do t[#t + 1] = i if i == n - 5 then table.freeze(t) end end end) return ok, e, #t end show(late2(400)) show(late2(5000))
local function late3(n) local t = {} local ok, e = pcall(function() for i = 1, n do table.insert(t, i) if i == n - 5 then table.freeze(t) end end end) return ok, e, #t end show(late3(400))
local nan = 0/0 local function steps(a, b, s) local n = 0 for i = a, b, s do n += 1 if n > 5 then break end end return n end
for i = 1, 300 do steps(1, 3, 1) end show(steps(1, 3, nan), steps(3, 1, nan), steps(1, nan, 1), steps(nan, 1, 1), steps(1, 1, nan), pcall(steps, 1, 2, 0)) show(steps(1, 2, 0.3), steps(2, 1, -0.3), steps(1, 1/0, 1), steps(1, -1/0, -1))
local function count(t) local n = 0 for k, v in t do n += v end return n end for i = 1, 300 do count({1, 2, i}) count({a = 1, b = 2}) end show(count({1, 2, 3}), count({a = 5}), count(table.freeze({1, 2})), pcall(count, nil), pcall(count, 5))
local it = setmetatable({}, {__iter = function(t) return next, {10, 20, 30} end}) local s = 0 for i = 1, 300 do s += count(it) end show(s)
local gen = setmetatable({}, {__call = function(self, st, c) c = (c or 0) + 1 if c <= 3 then return c, c * 2 end return nil end}) s = 0 for i = 1, 300 do for a, b in gen do s += b end end show(s)
show(pcall(count, setmetatable({}, {__iter = function() error("in iter") end}))) show(pcall(count, setmetatable({}, {__iter = function() return 5 end}))) show(pcall(count, setmetatable({}, {__iter = 7})))
local eqs = 0 local E = {__eq = function(a, b) eqs += 1 return a.v == b.v end} local p, q = setmetatable({v = 1}, E), setmetatable({v = 1}, E) local function same(a, b) return a == b end local c = 0 for i = 1, 300 do if same(p, q) then c += 1 end if same(p, p) then c += 1 end if p ~= p then c += 1000 end if p == p then c += 1 end end show(c, eqs)
s = "" for i = 1, 300 do s = tostring(i * 0.1) .. tostring(-0.0 * i) .. tostring(2^53 + i) .. i * 1e14 end show(s)
for i = 1, 300 do local a = i % 7 s = if a > 3 then "big" elseif a == 3 then "three" else `small {a}` end show(s)
local mods = 0 for i = -300, 300 do mods += i % -7 + i // -7 + i % 0.75 - i // 0.3 end show(mods) for i = 1, 300 do local m, f = math.modf(i / 7) mods += m * f + math.fmod(i, -7) + math.round(i / 3) end show(mods)
local function loopw(t) for i, v in t do t[i] = v + 1 if i == 2 then t[2] = nil end end return t end local w for i = 1, 300 do w = loopw({1, 2, 3}) end show(w[1], w[2], w[3], #w)
local ln = setmetatable({}, {__len = function() return 7 end}) s = 0 for i = 1, 300 do s += #ln end show(s) for i = 1, 300 do s = #"abc" + select("#", table.unpack({1, nil, 3}, 1, 3)) end show(s)
for i = 1, 300 do s = tonumber(if i == 299 then "-0" else "12") if i > 297 then show(s, 1 / s) end end

end
do
local t = {1}
print(pcall(function() setmetatable(t, { __len = rawlen }) return #t end))
print(pcall(function() setmetatable(t, { __len = function() return 42 end }) return #t end))
local function n() return #t end
for i = 1, 300 do assert(n() == 42) end
for i = 1, 300 do assert(#t == 42) end

end
