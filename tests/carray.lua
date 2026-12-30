-- Loops over C arrays that read what the round before wrote or read, with offsets, other names for the same memory and other types.
local ffi = require 'ffi'
-- Both forms of a variable-length constructor use the count, not a fill value.
for _, name in ipairs({'uint8_t', 'int16_t', 'int32_t', 'float', 'double'}) do
  local ct = ffi.typeof(name .. '[?]')
  for n = 1, 40 do
    local a, b = ct(n), ffi.new(ct, n)
    assert(ffi.sizeof(a) == n * ffi.sizeof(name) and ffi.sizeof(b) == ffi.sizeof(a))
    for i = 0, n - 1 do assert(a[i] == 0 and b[i] == 0) a[i] = i + 1 end
    assert(a[n - 1] == n and b[n - 1] == 0)
  end
  assert(ct(3, 7)[2] == 7 and ffi.new(ct, 3, {2, 4, 6})[2] == 6)
  assert(not pcall(ct, -1))
end
assert(not pcall(ffi.typeof('double[?]'), 0x10000000))
local N = 60
local function same(name, f)
  local function fill() local a = ffi.new('double[?]', N + 8) for i = 0, N + 7 do a[i] = (i * 37 % 11) / 4 end return a end
  local a, b = fill(), fill()
  f(a, a, N)
  -- The same without machine code.
  jit.off(f) jit.flush(f)
  f(b, b, N)
  jit.on(f)
  for i = 0, N + 7 do assert(a[i] == b[i], name .. ' ' .. i) end
end
for k = 1, 3 do
  same('sum', function(a, _, n) for i = 1, n do a[i] = a[i - 1] + a[i] * 0.5 + a[i + 1] end end)
  same('behind', function(a, _, n) for i = 2, n do a[i] = a[i - 2] - a[i - 1] end end)
  same('down', function(a, _, n) for i = n, 1, -1 do a[i] = a[i + 1] * 0.5 + a[i - 1] end end)
  same('step', function(a, _, n) for i = 2, n, 2 do a[i] = a[i - 2] + a[i - 1] + a[i + 2] end end)
  same('two names', function(a, b, n) for i = 1, n do a[i] = b[i - 1] + 1 b[i + 1] = a[i] * 0.25 a[i] = b[i + 1] + a[i] end end)
  same('moved', function(a, _, n) local b = ffi.cast('double *', a) + 1 for i = 1, n do a[i] = b[i - 2] + 1 b[i] = a[i] * 0.5 a[i - 1] = b[i] end end)
  same('halves', function(a, _, n) local b = ffi.cast('int32_t *', a) for i = 1, n do a[i] = a[i - 1] + i b[2 * i] = i a[i + 1] = a[i] * 0.5 end end)
  same('between', function(a, _, n) local b = ffi.cast('uint8_t *', a) for i = 1, n do a[i] = i + a[i - 1] b[i * 8 + 3] = 7 a[i + 2] = a[i] + 1 end end)
  same('call', function(a, _, n) for i = 1, n do a[i] = a[i - 1] + 1 ffi.fill(a + i, 8) a[i + 1] = a[i] + 2 end end)
  same('swap', function(a, _, n) local i, j = 1, 2 for _ = 1, n do a[i] = a[j] + 1 a[j] = a[i] * 0.5 i, j = j, i end end)
  same('variable', function(a, _, n) local d = n % 7 + 1 for i = 1, n - 8 do a[i + d] = a[i] + 1 a[i] = a[i + d] - a[i + 1] end end)
end
-- Division can give an integral index as a float. Fractions on either
-- side of zero truncate toward zero, before scaling by the element size.
local data = ffi.new('double[33]')
local mid = ffi.cast('double *', data) + 16
local flags = ffi.new('bool[33]')
for i = 0, 32 do flags[i] = i % 3 == 0 end
for i = 1, 2000 do
  local n = i % 33 - 16
  local x = (n * 4 + (i % 2) * (n < 0 and -3 or 3)) / 4
  mid[x] = i
  assert(data[n + 16] == i)
  assert(mid[x] == i)
  assert(flags[(n + 16) + 0.5] == ((n + 16) % 3 == 0))
end
local w = ffi.new('int64_t[?]', N)
for i = 1, N - 1 do w[i] = w[i - 1] * 3 + i end
local x, y = 0LL, 0
for i = 1, N - 1 do x = x * 3 + i end
assert(w[N - 1] == x)
local s = ffi.new('int8_t[?]', N)
for i = 1, N - 1 do s[i] = s[i - 1] + 100 y = (y + 100 + 128) % 256 - 128 end
assert(s[N - 1] == y)
-- What was written is read back, though only the type's own bits of it.
local c, z = ffi.new('int16_t[4]'), 0
for i = 1, N do z = z + c[2] c[2] = i * 1000 z = z + c[2] c[2] = c[2] + 1 end
local want, last = 0, 0
for i = 1, N do local v = (i * 1000 + 32768) % 65536 - 32768 want = want + last + v last = v + 1 end
assert(z == want)
print 'ok'
