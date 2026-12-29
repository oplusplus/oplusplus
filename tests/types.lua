-- Small functions that are compiled for one value and then get all kinds of others.
local out = {}
local function p(...) local r = {} for i = 1, select("#", ...) do r[i] = tostring((select(i, ...))) end out[#out + 1] = table.concat(r, " ") end
local vals = { 1, 2.5, -0.0, "10", "0x10", "abc", 2^31, 2^53, -2^53, 1e15, 1e16, 123456789012, 0.1, -7, 3, "", " 5 ", 1/3, 1e100, -1e-7, 255 }
local function try(f, ...) local ok, a, b = pcall(f, ...) return ok, ok and a or (tostring(a):gsub("^[^:]*:%d+: ", "")), b end
local fs = {
  function(x) return x .. "|" .. x end, function(x) return tostring(x) end, function(x) return tonumber(x) end, function(x) return x + 1 end, function(x) return x % 3 end, function(x) return -x end,
  function(x) return x * x end, function(x) return x / 3 end, function(x) return x ^ 2 end, function(x) return #x end, function(x) return x == 3 end, function(x) return x < 5 end,
  function(x) return string.format("%s;%s", x, x) end, function(x) return string.format("%.3f", x) end, function(x) return string.format("%d", x) end, function(x) return string.format("%g", x) end, function(x) return string.format("%5s|%-5s", x, x) end,
  function(x) return math.floor(x) end, function(x) return math.ceil(x) end, function(x) return math.abs(x) end, function(x) return math.max(x, 2) end, function(x) return math.min(x, 2, 7) end, function(x) return math.fmod(x, 3) end, function(x) return math.modf(x) end,
  function(x) return string.rep(x, 3) end, function(x) return string.sub(x, 2) end, function(x) return string.byte(x) end, function(x) return string.upper(x) end, function(x) return string.reverse(x) end, function(x) return string.len(x) end, function(x) return string.find(x, "0") end, function(x) return string.match(x, "%d+") end, function(x) return string.gsub(x, "%d", "#") end,
  function(x) local t = {} t[x] = 1 return t[x], next(t) end, function(x) local t = { x, x, n = x } return #t, t[1], t.n end, function(x) return ({ 10, 20, 30 })[x] end, function(x) local s = 0 for i = 1, x do s = s + 1 if s > 5 then break end end return s end, function(x) for i = x, 5 do return i end end, function(x) for i = 1, 3, x do return i end end,
  function(x) return select(x, "a", "b", "c", "d") end, function(x) return x and not x end, function(x) return type(x) end, function(x) return rawequal(x, x), rawget({ [3] = "r" }, x) end, function(x) return table.concat({ x, x }, ",") end, function(x) local a, b = pcall(error, x) return a, b end,
}
if _VERSION == "Lua 5.5" then
  local more = load [[return function(x) return x // 3 end, function(x) return x & 255 end, function(x) return x << 3 end, function(x) return x >> 1 end, function(x) return ~x end, function(x) return x | 1 end, function(x) return x ~ 5 end, function(x) return math.type(x) end, function(x) return math.tointeger(x) end, function(x) return x // 0.0 end, function(x) return 7 // x end, function(x) return 7 % x end, function(x) return x % -3 end, function(x) return x // -2 end]]
  for _, f in ipairs { more() } do fs[#fs + 1] = f end
elseif bit then for _, n in ipairs { "tobit", "bnot", "tohex", "bswap" } do fs[#fs + 1] = function(x) return bit[n](x) end end fs[#fs + 1] = function(x) return bit.band(x, 255), bit.lshift(x, 3) end end
for k, f in ipairs(fs) do
  for warm = 1, #vals do -- first hot with one value, then all of them
    local x = vals[warm]
    if warm == 1 or warm % 5 == 0 then for i = 1, 150 do pcall(f, x) end end
    p(k, warm, try(f, x))
  end
  local n = 0 for r = 1, 30 do for i = 1, #vals do local ok, a = pcall(f, vals[i]) if ok and a then n = n + 1 end end end
  p(k, n)
end
print(table.concat(out, "\n"))
