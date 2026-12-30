-- Texts as numbers. Beside it is what Luau 0.751 prints for this.
local out, gsub, tostring, select, concat = print, string.gsub, tostring, select, table.concat
local function print(...) local t = { ... } for i = 1, select("#", ...) do t[i] = gsub(gsub(tostring((select(i, ...))), "%-nan", "nan"), "0x%x%x%x%x%x%x%x%x+", "0x") end out(concat(t, "\t")) end
do
for _, s in {"-0", " -0 ", "-0x0", "0", "+0", "-0.0", "-0e5", "- 0", "+5", "-5", "0x10", "-0x10", " 0x10 ", "+0x1", "1_0", "0x_1", "1e5", "1e400", "-1e400", "inf", "nan", "0x", "", " ", "1 2", "0x1p4", "0x1.8", "1.", ".5", ".", "5e", "5e+", "0xffffffffffffffffff", "9007199254740993", "1\0", "٣"} do local n = tonumber(s) print(s, n, n and 1 / n, (pcall(function() return s + 0 end)), pcall(function() return 1 / (s + 0) end)) print(tonumber(s, 10), tonumber(s, 16), tonumber(s, 2)) end

end
