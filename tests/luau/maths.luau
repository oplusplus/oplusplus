-- Luau's math functions in compiled code, for numbers at their edges.
local xs = { 0, 1, -2.5, 0.5, -0.5, 0.3, -0.3, 0.49999999999999994, -1e300, 1/0, 0/0, 4503599627370497.5, 7, "3", -0.0 }
local function s(x) return if x ~= x then "nan" else `{x}` end
local fs = {
  function(a, b, c) return math.clamp(a, b, c) end, function(a) return math.round(a) end, function(a) return math.sign(a) end,
  function(a, b, c) return math.lerp(a, b, c) end, function(a, b) return math.pow(a, b) end, function(a) return math.isnan(a) end,
  function(a) return math.isfinite(a) end, function(a) return math.isinf(a) end, function(a) return math.deg(a) end, function(a) return math.rad(a) end,
  function(a, b, c) return math.map(a, b, c, 0, 1) end, function(a, b, c) return math.noise(a, b, c) end, function(a) return math.noise(a) end, function(a) return math.log10(a) end,
}
for k, f in fs do for _, a in xs do local line = {} for _, b in { 0, 1.5, 2 } do for _, c in { 1, 2.5 } do
  local r, ok, n = nil, true, 0
  for i = 1, 70 do ok, r = pcall(f, a, b, c) end
  line[#line + 1] = if type(r) == "number" then s(r) elseif ok then tostring(r) else "error"
end end print(k, a, table.concat(line, " ")) end end
for k, f in { math.round, math.sign, math.isnan } do for _, m in { 1, 0.5, 0.3 } do local t = {} for i = -100, 100 do t[#t + 1] = tostring(f(i * m)) end print(k, m, table.concat(t, " ")) end end
local h = 0 for i = 1, 20000 do h += math.noise(i * 0.13, i * 0.07, i / 50) + math.clamp(i % 300, 50, 200.5) + math.round(i / 7) + math.sign(i - 700) end print(string.format("%.6f", h))
