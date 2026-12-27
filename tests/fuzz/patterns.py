"""Random patterns, good and bad, on random texts: find, match, gmatch and gsub with all kinds of replacements."""
import sys
print("local seed = %d" % (int(sys.argv[1]) % 2147483000 + 1))
print(r'''local function R(n) seed = (seed * 16807) % 2147483647 return seed % n + 1 end
local A = { "%a", "%d", "%s", "%W", "%S", "%x", "%u", ".", "a", "b", "\"", "\\", "[ab]", "[^a%d]", "[a-c1]", "[%c\"\\]", "[^%s,]", "[]]", "[^]]", "[%]-]", "[a-]", "%.", "%%", "%bab", "%b()", "%f[%w]", "%f[^a]", "$", "^", "\200", "[\128-\255]" }
local Q, bad = { "", "", "", "*", "+", "-", "?" }, { "[", "[a", "[^", "%", "%b", "%ba", "%f", "%fa", "%1", "%2", "(", ")", "[%", "[a-" }
local letters = { "a", "b", "a", "b", "c", "1", "2", " ", "_", ".", "\n", "(", ")", "\"", "\\", ",", "]", "-", "%", "\200", "Z", "$" }
local function text(n) local t = {} for i = 1, R(n) - 1 do t[i] = letters[R(#letters)] end return table.concat(t) end
local h, errors = 0, 0
local function add(...) for i = 1, select("#", ...) do local x = tostring((select(i, ...))) for k = 1, #x do h = (h * 31 + x:byte(k)) % 1000000007 end h = (h * 31 + 7) % 1000000007 end end
local function try(f, ...)
  local r = { pcall(f, ...) }
  -- LuaJIT words some errors in another way.
  if not r[1] then errors = errors + 1 r[2] = "error" end
  add(r[1], r[2], r[3], r[4], r[5])
end
local function all(s, p, n) local c = 0 for a, b, d in s:gmatch(p) do add(a, b, d) c = c + 1 if c > n then break end end return c end
local pats = { "a", "%a+", "b", "()", "%s*" }
local function one(s, p) local a, b, c, d = s:find(p) return a, b, c, d end
local function two(s, p, i) local a, b = s:match(p, i) return a, b end
for round = 1, 400 do
  local p, open, caps = {}, 0, 0
  if R(10) == 1 then p[1] = "^" end
  for i = 1, R(4) do
    local k = R(14)
    if k <= 2 then p[#p + 1] = "(" open = open + 1 caps = caps + 1 elseif k == 3 and open > 0 then p[#p + 1] = ")" open = open - 1
    elseif k == 4 then p[#p + 1] = "()" caps = caps + 1 elseif k == 5 and R(3) == 1 then p[#p + 1] = bad[R(#bad)] else p[#p + 1] = A[R(#A)] .. Q[R(#Q)] end
  end
  if R(30) > 1 then p[#p + 1] = (")"):rep(open) end
  p = table.concat(p)
  local other = A[R(#A)]
  for k = 1, 5 do
    local s = text(k == 1 and 4 or k == 5 and 90 or 20)
    try(string.find, s, p) try(string.match, s, p) try(string.find, s, p, R(24) - 6) try(string.match, s, p, R(12)) try(all, s, p, 60)
    try(string.gsub, s, p, "<%0>") try(string.gsub, s, p, "x") try(string.gsub, s, p, "%1", R(4) - 1) try(string.gsub, s, p, "")
    try(string.gsub, s, p, { a = "A", b = 1, [" "] = false, ["1"] = "one" })
    try(string.gsub, s, p, function(a, b) if a == "a" then return end return "{" .. tostring(b) .. "}" end)
    try(string.gsub, s, p, function(a) return (tostring(a):gsub(other, "[%0]")) .. (("a,b"):gsub(p, "-")) end)
  end
  -- The same in loops and in functions of their own, where the calls are compiled: the text changes, and at times the pattern.
  pats[round % 5 + 1] = p
  if round % 8 == 0 then
    local texts = { text(20), text(6), text(40), "a b", "" }
    local m = "%1"
    if not pcall(string.gsub, "ab", p, m) or R(3) == 1 then m = "<%0>" end
    local mix = R(4) == 1
    local function run()
      for i = 1, 70 do
        local s, q = texts[i % 5 + 1], mix and pats[i % 5 + 1] or p
        local a, b, c = s:match(q) local d, e, g = s:find(q, i % 9 - 2) local k, n = s:gsub(q, m)
        add(a, b, c, d, e, g, k, n, one(s, q), two(s, q, i % 7)) local z = s:gsub(q, "-", 1) local u, v = s:find(q) add(z, u, v)
      end
    end
    try(run)
    -- A plain one while the loop is recorded, then another.
    try(function() local t = 0 for i = 1, 160 do local q = i > 80 and i % 3 > 0 and p or "b" local u, v = texts[i % 3 + 1]:find(q) if u then t = t + u * 3 + v end end add(t) end)
  end
  if round % 100 == 0 then print(("%d %d"):format(h, errors)) end
end''')
