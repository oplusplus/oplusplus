-- Totals for each customer from lines of text, where some are empty, comments or wrong.
local text = [[
# customer, product, count, price
ann, tea, 2, 3.5
bob,coffee,1,8

ann , cups, 6, 2.25
eve, tea, x, 3.5
bob, tea, 10, 3.5
]]

local totals, bad = {}, 0
for row in text:gmatch("[^\n]*") do
  local line = row:match("^%s*(.-)%s*$")
  if line ~= "" and line:sub(1, 1) ~= "#" then
    local parts = {}
    for part in (line .. ","):gmatch("([^,]*),") do parts[#parts + 1] = part:match("^%s*(.-)%s*$") end
    local count, price = tonumber(parts[3]), tonumber(parts[4])
    if count and price then
      totals[parts[1]] = (totals[parts[1]] or 0) + count * price
    else
      bad = bad + 1
    end
  end
end

local names = {}
for name in pairs(totals) do names[#names + 1] = name end
table.sort(names, function(a, b) return totals[a] > totals[b] end)
local sum = 0
for _, name in ipairs(names) do
  print(name, totals[name])
  sum = sum + totals[name]
end
print("total", sum, "wrong lines", bad)
