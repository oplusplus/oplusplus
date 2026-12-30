-- Vectors: numbers, equality, keys, messages, and all of it often enough to be compiled.
local v = vector.create
local function err(f, ...) local ok, e = pcall(f, ...) print((string.gsub(tostring(e), "^[^ ]*:%d+: ", ""))) end
print(v(1, 2, 3), v(1, 2), v(0.1, 1e10, -0), v(1/0, 0/0, 1e39), type(v(1, 2, 3)), typeof(v(1, 2, 3)))
print(v(1, 2, 3).x, v(1, 2, 3).Y, v(1, 2, 3)["z"], v(0.1, 0, 0).x, vector.zero, vector.one)
local a, b = v(1, -2, 3.5), v(4, 0.5, -6)
print(a + b, a - b, a * b, a / b, a // b, -a, a * 2, 2 * a, a / 2, 2 / a, a // 2, 2 // a, a * "3")
print(vector.dot(a, b), vector.cross(a, b), vector.magnitude(a), vector.normalize(a), vector.angle(a, b), vector.angle(a, b, v(0, 0, 1)), vector.angle(a, b, nil))
print(vector.floor(a), vector.ceil(b), vector.abs(a), vector.sign(b), vector.sign(vector.zero), vector.clamp(a, v(0, 0, 0), v(1, 1, 1)))
print(vector.max(a, b), vector.min(a, b), vector.max(a, b, v(9, 9, 9)), vector.min(a), vector.lerp(a, b, 0.25), vector.lerp(a, b, 1))
print(a == v(1, -2, 3.5), a ~= b, rawequal(a, v(1, -2, 3.5)), v(0, 0, 0) == v(-0, 0, 0), a == 1, a == nil)
local nan = v(0/0, 0, 0) print(nan == nan, nan ~= nan, rawequal(nan, nan))
err(function() return a + 1 end) err(function() return a % b end) err(function() return a ^ 2 end) err(function() return a < b end) err(function() return #a end)
err(function() return a .. "x" end) err(function() return a.w end) err(function() return a[1] end) err(function() a.x = 1 end) err(function() return a() end) err(function() return a:foo() end)
err(vector.create) err(vector.create, 1) err(vector.create, 1, 2, nil) err(vector.dot, a) err(vector.dot, a, 1) err(vector.lerp, a, b) err(vector.clamp, a, v(1, 1, 1), v(1, 0, 1)) err(vector.max)
err(function() local t = {} t[nan] = 1 end) err(function() rawset({}, nan, 1) end) print(({})[nan], rawget({}, nan))
err(function() getmetatable(a).x = 1 end) err(setmetatable, a, {})
local t = { [a] = "a", [v(1, 2, 3)] = "b" }
print(t[v(1, -2, 3.5)], t[v(1, 2, 3)], t[v(1, 2, 4)], rawget(t, v(1, 2, 3)), next({ [a] = 1 }))
t[v(1, 2, 3)] = nil t[a] = "c" print(t[v(1, 2, 3)], next(t))
print(table.find({ b, a }, v(1, -2, 3.5)), `{a} {b}`, string.format("%*", a), table.concat({ tostring(a) }))
local buf = buffer.create(24)
buffer.writevectorf32x3(buf, 4, a) buffer.writevectorf32x2(buf, 16, b)
print(buffer.readvectorf32x3(buf, 4), buffer.readvectorf32x2(buf, 4), buffer.readvectorf32x2(buf, 16), buffer.readf32(buf, 12))
err(buffer.readvectorf32x3, buf, 13) err(buffer.readvectorf32x2, buf, -1) err(buffer.writevectorf32x2, buf, 0, 1)
local function step(p, d, k) return p + d * k, vector.dot(p, d) end
local function run(n)
    local p, s, d = vector.zero, 0, v(0.5, -0.25, 1)
    for i = 1, n do
        local e
        p, e = step(p, d, 0.125)
        s += e + p.x * p.y - p.z / 2
        if p == v(1, -0.5, 2) then s += 1000 end
        if p.x > 8 then p = -p // 1 end
    end
    return p, s
end
print(run(10)) print(run(3000))
local seen, n = {}, 0
for i = 1, 6000 do
    local k = v(i % 50, i % 7, 0)
    if seen[k] then seen[k] += 1 else seen[k] = 1 n += 1 end
end
local sum = 0 for k, c in seen do sum += k.x * c + k.y assert(seen[k] == c) end print(n, sum)
local weak = setmetatable({}, { __mode = "kv" }) weak[1] = v(7, 7, 7) weak[v(5, 5, 5)] = true
collectgarbage() print(weak[1], weak[v(5, 5, 5)])
local lots = {} for i = 1, 20000 do lots[i % 100 + 1] = v(i, i, i) * 0.5 end print(lots[1], lots[100])
local proxy = setmetatable({}, { __index = function(_, k) return k * 2 end, __newindex = function(_, k, x) print(k, x) end }) print(proxy[a]) proxy[v(-0, 1, 0)] = b
