-- Loops with more values alive at once than there are registers, up to more than there are places in memory.
local function make(n, float)
  local s = { "return function(rounds)\n" }
  -- 200 local variables at most: the rest is in tables.
  for i = 1, n do s[#s + 1] = ("local v%d = %d%s\n"):format(i, i * 7 % 31, float and i % 3 == 0 and " + 0.5" or "") end
  s[#s + 1] = "local out = 0\nfor r = 1, rounds do\n"
  for i = 1, n do
    s[#s + 1] = ("v%d = (v%d * 3 + v%d + r) %% 1009\n"):format(i, i, i * 5 % n + 1)
  end
  s[#s + 1] = "if v1 > 1000 then out = out + v2 end\nend\nlocal sum = out\n"
  for i = 1, n do s[#s + 1] = ("sum = sum * 3 %% 1000003 + v%d\n"):format(i) end
  s[#s + 1] = "return sum\nend\n"
  return assert((loadstring or load)(table.concat(s)))()
end
for _, n in ipairs { 5, 20, 40, 60, 100, 150, 190 } do
  print(n, ("%.3f"):format(make(n)(300)), ("%.3f"):format(make(n, true)(300)))
end
