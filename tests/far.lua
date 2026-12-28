-- One function of about 200 KB to several MB of machine code, with jumps over all of it; and more code than fits.
for _, n in ipairs { 2000, 8000, 16000 } do
  local s = { "local t, a, b = ... local x = 0 for r = 1, 60 do if r % 2 == 0 then x = x + 1 else " }
  for i = 1, n do s[#s + 1] = ("if a[%d] ~= b then x = x + a[%d] * %d end "):format(i % 7 + 1, i % 5 + 1, i % 9) end
  s[#s + 1] = " end if x > 1e12 then break end end return x"
  local f = assert((loadstring or load)(table.concat(s)))
  print(n, f({}, { 1, 2, 3, 4, 5, 6, 7 }, 3), f({}, { 1.5, 2, 3, 4, 5, 6, 7 }, 3))
end
local sum, load = 0, loadstring or load
for k = 1, 1500 do
  local f = load(("local a, b = ... local s = %d for i = 1, 40 do "):format(k) .. ("if a[i % 3 + 1] > b then s = s + a[1] else s = s - a[2] * 2 end "):rep(60) .. " end return s")
  for i = 1, 25 do sum = (sum + f({ 1, 2, 3 }, 2)) % 1000003 end
  if k % 300 == 0 then print(k, sum) end
end
