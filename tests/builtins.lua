-- Built-in functions that the interpreter does in place, and the cases it leaves to the call.
local function p(...) print(...) end
local function try(f, ...) print(pcall(f, ...)) end
local vals = {0, 1, -1, 2.5, -2.5, -0.0, 1/0, -1/0, 1e100, math.maxinteger, math.mininteger, "3", "x"}
for _, v in ipairs(vals) do
  try(function() local a = math.abs(v) return a, math.type(a) end)
  try(function() local a = math.floor(v) return a, math.type(a) end)
  try(function() local a = math.ceil(v) return a, math.type(a) end)
  try(function() local a = math.sqrt(v) return a == a and a or "nan" end)
  try(function() local a = math.sin(v) local b = math.cos(v) return a == a and a or "nan", b == b and b or "nan" end)
  for _, w in ipairs(vals) do
    try(function() local a, b = math.max(v, w), math.min(v, w) return a, b end)
  end
end
p(math.max(0/0, 1) ~= math.max(0/0, 1), math.max(1, 0/0), math.min(1, 0/0))
try(function() local a = math.max() return a end)
try(function() local a = math.floor() return a end)
local function sel(i, ...) local v = select(i, ...) return v end
local function count(...) local v = select('#', ...) return v end
for _, i in ipairs({1, 2, 3, 4, 9, -1, -3, "#", "2", 2.0}) do try(sel, i, "a", "b", "c") end
try(sel, 0, "a") try(sel, -4, "a") try(sel, "x", "a") try(sel, 1.5, "a")
p(count(), count(nil), count(1, nil, nil))
local t = {}
for i = 1, 100 do table.insert(t, i) end
table.insert(t, nil) table.insert(t, "z")
p(#t >= 100, t[100], t[102])
local u = {1, 2, 3}
for i = 1, 4 do local v = table.remove(u) p(v, #u) end
local log = {}
local m = setmetatable({}, {__newindex = function(s, k, v) log[#log+1] = k rawset(s, k, v) end})
table.insert(m, "a") table.insert(m, "b") p(#log, m[2])
local v = table.remove(m) p(v, #m)
local h = {[1] = "a", [2] = "b"} table.insert(h, "c") local w = table.remove(h) p(w, #h)
try(function() table.insert(5, 1) end)
try(function() table.insert({}, 1, 2, 3) end)
try(function() local v = table.remove(5) return v end)
do -- `rep` against joining the pieces one by one.
  local bad = 0
  for _, s in ipairs { "", "x", "ab", "\0", "abc\0d", ("long "):rep(9) } do
    for _, sep in ipairs { "", ",", "\0", "; ", ("-"):rep(33) } do
      for _, n in ipairs { -1, 0, 1, 2, 3, 4, 5, 7, 8, 9, 31, 32, 33, 100 } do
        local t = {}
        for i = 1, n do t[i] = s end
        local want = table.concat(t, sep)
        if s:rep(n, sep) ~= want then bad = bad + 1 end
        if sep == "" and s:rep(n) ~= want then bad = bad + 1 end
      end
    end
  end
  print(bad, #("ab"):rep(1000001, ","), (("ab"):rep(1000001, ","):gsub("ab,", "")), pcall(string.rep, "x", 1 << 60))
end

-- Whole numbers with nothing but a width in the specification.
do
  local out = {}
  local values = { 0, 1, 9, 10, 255, 4096, 123456789, 2^31, 2^52, -1, -9, -255, -2147483648 }
  for _, c in ipairs { "d", "i", "x", "X", "o", "u" } do
    for _, w in ipairs { "", "0", "1", "2", "3", "08", "5", "12", "020", "30", "99" } do
      for _, v in ipairs(values) do
        local ok, s = pcall(string.format, "[%" .. w .. c .. "]", v)
        out[#out + 1] = ok and s or "error"
      end
    end
  end
  print(table.concat(out))
end

-- Patterns are translated once they come up again: every class and many sets on all bytes, before and after that, and mistakes.
do
  local all = {} for i = 0, 255 do all[i + 1] = string.char(i) end
  local text = table.concat(all)
  local function look(p)
    local n, h = 0, 0
    for r = 1, 2 do n = 0 for i = 1, 256 do if all[i]:find(p) then n = n + 1 h = (h * 31 + i) % 1000003 end end end
    return n, h, #text:gsub(p, "")
  end
  local ps = { "[a-c]", "[c-a]", "[]]", "[^]]", "[]-a]", "[a-]", "[-a]", "[%a-z]", "[a-%%]", "[\128-\255]", "[^\1-\200]", "[%]-a]", "[^^]", "[%^a]", "[%-%]]" }
  for c = 33, 126 do
    local ch = string.char(c)
    if not ch:find("[%dbfg]") then for _, w in ipairs { "%%%s", "[%%%s]", "[^%%%s_]", "[!-%%%sx]" } do ps[#ps + 1] = w:format(ch) end end
  end
  for _, p in ipairs(ps) do print(p, look(p)) end
  local function try(f, ...) for i = 1, 5 do local ok, a, b, c = pcall(f, ...) if i == 5 then print(ok, ok and a, b and ok, c) end end end
  for _, p in ipairs { "a%", "a[b", "a)", "(a", "a%f", "a%b(", "a%1", "(a)%1", "(a)%2", "b%", "b[", "b)", "(b", "x-)", "a*)", "(x-)b", "(a*)b", "a-$", "^a", "", "()", "()a()", "%f[%w]%w+", "%b()", "x?%b()", ".-%b()" } do
    try(string.find, "ab(aa(b)) ab", p) try(string.match, "ab(aa(b)) ab", p, 3) try(string.gsub, "ab(aa(b)) ab", p, "<%0>")
  end
  -- The same pattern as another string after collections, and one used inside of its own `gsub`.
  local n = 0
  for r = 1, 40 do local p = ("[%c-c]+"):format(97 + r % 3) for i = 1, 5 do n = n + #("abcabd"):match(p) end if r % 10 == 0 then collectgarbage() end end
  print(n, (("aXbXc"):gsub("%a", function(a) return (("xyz"):gsub("%a", a)) end)))
end
