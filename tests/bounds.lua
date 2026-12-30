-- A short loop's checks cannot leak from one unrolled copy into the next.
local function f(rows, n)
  local s, miss = 0, 0
  for i = 1, n do
    local t = rows[i]
    local a = t[1]
    local b = t[4]
    if b then s = s + b else miss = miss + 1 end
    s = s + a
  end
  return s, miss
end
local long, mixed = {}, {}
for i = 1, 4000 do long[i] = {1.5, 2.5, 3.5, 4.5, 5.5, 6.5} end
for i = 1, 4000 do mixed[i] = i % 97 == 0 and {1.5, 2.5} or {1.5, 2.5, 3.5, 4.5, 5.5, 6.5} end
for _ = 1, 20 do f(long, 4000) end
for _ = 1, 3 do print(f(mixed, 4000)) end
