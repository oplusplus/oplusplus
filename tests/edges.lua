-- Edges of loops that have code of their own: rounding, C data that has to be made, memory that grows meanwhile, errors, deep calls, coroutines.
local N = 300
local function show(...) print(...) end

-- Rounding, roots and the larger of two, with values that change their sign and some that are no whole numbers.
local up, down, root, most, least = 0, 0, 0, -1e300, 1e300
for i = 1, N do
  local x = (i - 150.5) / 4
  up = up + math.ceil(x); down = down + math.floor(x); root = root + math.sqrt(i)
  most = math.max(most, x * (300 - i)); least = math.min(least, x * i)
end
show(up, down, string.format("%.9f %.6f %.6f", root, most, least))
local a, b, c = 0, 0, 0
for i = 1, N do a = math.max(a, i % 7); b = math.min(b, -(i % 5)); c = c + math.abs(i - 150) end
show(a, b, c)
-- What does not fit into an integer when it is rounded.
for _, big in ipairs { 2^31, 2^52 + 0.5, 2^53, -2^53 } do
  local s
  for i = 1, N do s = math.ceil(big + (i > 290 and i or 0)) end
  show(string.format("%.0f", s))
end
local t = {}
for i = 1, N do t[i] = 1 / math.ceil(i / N - 1) < 0 end
show(#t)

-- Lists, tables and strings that grow while the loop runs, so that its memory does, too.
for round = 1, 3 do
  local l, sum = {}, 0
  for i = 1, 40000 do l[i] = i * round; sum = sum + l[math.ceil(i / 2)] end
  show(#l, sum)
end
local parts, keys = {}, {}
for i = 1, 20000 do parts[#parts + 1] = "part " .. i; keys["k" .. i % 5000] = i end
local n = 0
for _, v in pairs(keys) do n = n + v end
show(#table.concat(parts), n)

-- Errors in the middle of such a loop, and what the variables have then.
local at, got = 0, {}
for i = 1, N do
  local ok, err = pcall(function(x) for j = 1, 50 do at = j; if j == 40 and x > 250 then local _ = x.y.z end end return x end, i)
  got[#got + 1] = ok and "y" or (tostring(err):match("attempt.*") and "n" or "?")
end
show(at, (table.concat(got):gsub("y+", "Y")))
local list = {}
for i = 1, N do list[i] = i end
list[200] = "x"
show(pcall(function() local s = 0 for i = 1, N do s = s + #list[i] end end) == false, pcall(function() local s = 0 for i = 1, N do s = s + (list[i] .. "") end return s end) == false)

-- Calls that go too deep from inside a loop.
local depth
local function down_there(k) depth = k; return 1 + down_there(k + 1) end
for i = 1, 5 do local ok, err = pcall(down_there, 1); show(ok, tostring(err):match("stack overflow"), depth > 1000) end
local function sum_to(k) if k == 0 then return 0 end return k + sum_to(k - 1) end
local all = 0
for i = 1, N do all = all + sum_to(i % 60) end
show(all)

-- Loops in coroutines that stop halfway, and one that reads what another one writes.
local shared, log = 0, 0
local function worker(step) return coroutine.wrap(function() for i = 1, 1e9 do shared = shared + step; if i % 3 == 0 then coroutine.yield(i) end end end) end
local ws = { worker(1), worker(2), worker(5) }
for i = 1, N do for k = 1, 3 do log = log + ws[k]() * k end end
show(shared, log)

-- C data that is kept, so that the loop has to make it.
if jit and pcall(require, "ffi") then
  local ffi = require "ffi"
  local kept, one = {}, ffi.cast("int64_t", 1)
  for i = 1, N do kept[i] = one * i * 0x100000001; one = one + (i % 2) end
  local x = ffi.cast("uint64_t", 0)
  for i = 1, N do x = x + ffi.cast("uint64_t", kept[i]) * 3 end
  show(tostring(x), tostring(kept[7]), tostring(kept[N]))
  local buf = ffi.new("int32_t[?]", N)
  local p = {}
  for i = 0, N - 1 do p[i] = buf + i; p[i][0] = i * 2.75 end
  local s = 0
  for i = 0, N - 1 do s = s + p[i][0] + (p[i] - buf) end
  show(s)
  local small = 0
  for i = 1, N do small = small + tonumber(ffi.cast("int8_t", i)) + tonumber(ffi.cast("uint16_t", i * 1000)) end
  show(small)
end
