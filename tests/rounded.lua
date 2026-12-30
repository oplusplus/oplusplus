-- Whole numbers that no float has, compared with floats: also in a loop that was made with one and then gets others.
local big, small, odd = math.maxinteger, math.mininteger, (1 << 53) | 1
local ops = {
  function(n, b, k) local c = 0 for i = 1, k do if n >= n - b then c = c + 1 end end return c end,
  function(n, b, k) local c = 0 for i = 1, k do if n < n + b then c = c + 1 end end return c end,
  function(n, b, k) local c = 0 for i = 1, k do if n == n - b then c = c + 1 end end return c end,
  function(n, b, k) local c = 0 for i = 1, k do if n - b ~= n then c = c + 1 end end return c end,
  function(n, b, k) local c = 0 for i = 1, k do if n <= b then c = c + 1 elseif n > b + 1 then c = c - 1 end end return c end,
  function(n, b, k) local c = 0 for i = 1, k do n = n ~ i if n >= n - b then c = c + i end end return c end,
  function(n, b, k) for i = 1, k do if n >= n - b then n = big else b = math.sin(b) end end return n end,
  function(n, b, k) if n >= n - b then return k end return n < b end,
}
local ns = { big, 5, small, odd, -odd, 1 << 53, -(1 << 53), big - 1, 0 }
for which, f in ipairs(ops) do
  -- Another number first each time, in a function of its own.
  for first = 1, #ns do
    local g = load(string.dump(f), "", "b", _ENV)
    if which == 7 then debug.setupvalue(g, 1, big) debug.setupvalue(g, 2, _ENV) end
    local out = {}
    for i = 0, #ns - 1 do
      local n = ns[(first + i - 1) % #ns + 1]
      for _, b in ipairs { 0.0, 1.0, 2.0 ^ 63, 0.5 } do out[#out + 1] = tostring(g(n, b, 150)) end
    end
    print(which, first, table.concat(out, " "))
  end
end
