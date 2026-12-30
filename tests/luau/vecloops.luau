-- Vectors in code that gets compiled: loops that leave them out, ways out of these, and functions that no loop takes in.
local v = vector.create
-- Rounded to 32 bits after each step.
do
	local p, q, s = v(0, 0, 0), v(1, 1, 1), 0
	for i = 1, 300 do
		p = p + v(0.1, 0.2, 0.3) * 0.1
		q = q / v(1.1, 0.9, 1.01) - v(0.001, 0, 0.1) // 1
		s += vector.dot(p, v(0.7, 0.1, 0.3)) + vector.magnitude(q)
	end
	print(p, q, s)
	local n = 0
	for i = 1, 300 do p = p - v(0.1, 0.2, 0.3) * 0.1 end
	for i = 1, 300 do n += vector.magnitude(p + v(0.1, 0.7, i)) end
	print(p, n)
end
-- Through a way out and back, with parts that all differ.
do
	local p, l = v(1, 2, 3), {}
	for i = 1, 400 do
		p = v(p.y, p.z, p.x + 1)
		if i % 7 == 0 then p = p * 0.5 end
		if i % 50 == 0 then l[#l + 1] = p end
	end
	print(p, unpack(l))
end
-- Zeros of either sign, and what is not a number.
local function sides(f, a, b)
	local r
	for i = 1, 100 do r = f(a, b) end
	return tostring(r) .. " " .. 1 / r.x .. " " .. 1 / r.y
end
local a, b, nan = v(0, -0, 1), v(-0, 0, 2), 0 / 0
print(sides(vector.max, a, b), sides(vector.max, b, a), sides(vector.min, a, b), sides(vector.min, b, a))
print(sides(vector.sign, a), sides(vector.abs, b), sides(vector.floor, b), sides(vector.ceil, v(-0.5, 0.5, 0)))
print((string.gsub(sides(vector.max, v(nan, 1, 1), a), "-nan", "nan")), (string.gsub(sides(vector.min, a, v(nan, 1, 1)), "-nan", "nan")))
-- Functions: each calls itself, so that it is not part of a loop.
local ops = {
	function(a, b) return a + b end, function(a, b) return a - b end, function(a, b) return a * b end, function(a, b) return a / b end,
	function(a, b) return a // b end, function(a, b) return a * 0.1 end, function(a, b) return 0.1 / b end, function(a, b) return -a end,
	function(a, b) return a == b end, function(a, b) return a.x + b.Y * b.z end,
	function(a, b) return vector.dot(a, b) end, function(a, b) return vector.cross(a, b) end, function(a, b) return vector.max(a, b) end, function(a, b) return vector.min(a, b) end,
	function(a, b) return vector.lerp(a, b, 0.3) end, function(a) return vector.normalize(a) end, function(a, b) return vector.clamp(a, b, b + b) end,
	function(a, b) return v(a.x, b.y) end, function(a, b) return vector.magnitude(a) end, function(a) return vector.floor(a) end,
	function(a) return vector.ceil(a) end, function(a) return vector.sign(a) end, function(a) return vector.abs(a) end,
}
for n, f in ops do
	local function g(n, a, b) if n == 0 then return f(a, b) end local r = f(a, b) return g(n - 1, a, b) or r end
	for i = 1, 30 do g(5, v(1.5, -2.25, 3), v(0.1, 0.7, 11)) end
	print(n, g(3, v(1.5, -2.25, 3), v(0.1, 0.7, 11)), g(3, v(-0, 0, 1), v(0, 0, 1)))
end
-- The same code for vectors, numbers and tables.
local mt = {} mt.__add = function(a, b) return "sum" end mt.__mul = mt.__add mt.__unm = function() return "minus" end mt.__div = mt.__add
local t = setmetatable({ x = 5 }, mt)
local function all(a, b) return a + b, a * b, a / b, -a, a.x end
for i = 1, 200 do all(v(i, 1, 1), v(1, 1, 1)) end
print(all(v(1, 2, 3), v(3, 2, 1)))
print(all(t, 1))
print((string.gsub(select(2, pcall(all, 1, 2)), "^.-:%d+: ", "")))
print((string.gsub(select(2, pcall(all, v(1, 1, 1), 2)), "^.-:%d+: ", "")))
-- Raw bytes that are vectors only on the way.
do
	local from, to = buffer.create(120), buffer.create(120)
	for i = 0, 29 do buffer.writeu32(from, i * 4, bit32.bor(0x7f800001, i * 0x4000000)) end
	for r = 1, 20 do for i = 0, 9 do buffer.writevectorf32x3(to, i * 12, buffer.readvectorf32x3(from, i * 12)) end end
	print(buffer.tostring(from) == buffer.tostring(to))
	local p = v(0, 0, 0)
	for r = 1, 200 do
		buffer.writevectorf32x3(to, r % 9 * 12, p)
		p = buffer.readvectorf32x3(to, (r * 5) % 9 * 12 + 4 * (r % 2)) * 0.0 + v(r, 0.1, r / 3) + buffer.readvectorf32x2(to, r % 9 * 12) * 0.001
		p = vector.min(p, v(1e6, 1e6, 1e6))
		if p.x ~= p.x then p = v(0, 0, 0) for i = 0, 29 do buffer.writef32(to, i * 4, i) end end
	end
	print(p, buffer.readvectorf32x3(to, 24))
end
