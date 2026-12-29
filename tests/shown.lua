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
