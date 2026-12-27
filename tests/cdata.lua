-- Fields and elements of C data in hot functions, of all types and with all sorts of keys and values. As in LuaJIT.
local ffi = require "ffi"
ffi.cdef[[typedef struct { int8_t a; uint16_t b; int32_t c; double d; float e; bool f; uint8_t s[4]; const int k; int64_t w; } All; ]]
local names = {"a", "b", "c", "d", "e", "f"}
local function get(o, k) return o[k] end
local function set(o, k, v) o[k] = v end
local function geta(o) return o.a, o.b, o.c, o.d, o.e, o.f, o.k, tostring(o.w) end
local function puts(o, x) o.a = x o.b = x o.c = x o.d = x o.e = x o.f = x > 3 end
local function first(o) return o[0], o[1] end
local function put1(o, v) o[1] = v end
local o = ffi.new("All") local r = {}
for i = 1, 400 do
  puts(o, i % 9) local s = table.concat({tostring(get(o, "a")), tostring(o.f), select(3, geta(o)) + 0}, ",")
  local ok, e = pcall(set, o, "k", 3) if i == 1 or i == 400 then print(s, ok, e) print(geta(o)) end
  for _, k in ipairs(names) do pcall(set, o, k, i * 1.5) r[#r + 1] = tostring(get(o, k)) end
  set(o.s, i % 4, i) r[#r + 1] = get(o.s, i % 4)
  local ok, e = pcall(get, o, "zz") if i == 400 then print(ok, (e:gsub("struct %d+", "struct"))) end
  local ok, e = pcall(set, o, "a", "x") if i == 400 then print(ok, (e:gsub("struct %d+", "struct"))) end
  local ok, e = pcall(set, o, "a", nil) if i == 400 then print(ok, (e:gsub("struct %d+", "struct"))) end
end
print(#r, table.concat(r, " ", 2300))
for _, t in ipairs{"int8_t", "uint8_t", "int16_t", "uint16_t", "int32_t", "uint32_t", "float", "double", "int64_t", "uint64_t", "bool"} do
  local a = ffi.new(t .. "[8]") local p = ffi.cast(t .. "*", a) local n = 0 local u = {}
  for i = 1, 200 do local v = t == "bool" and i % 3 == 0 or t ~= "bool" and (i * 77777 - 3000000) or false
    pcall(set, a, i % 8, v) pcall(put1, p, v) u[i % 16 + 1] = tostring(get(p, i % 8)) .. tostring(get(a, 1)) .. tostring(p[2.0]) .. tostring((first(p))) end
  print(t, table.concat(u, " "))
end
-- Types that come and go, and tables where C data was.
for i = 1, 300 do local n = i % 5 + 1 local T = ffi.typeof("struct { char pad[" .. n .. "]; int v; short z; }") local x = T() set(x, "v", i) set(x, "z", -i) assert(get(x, "v") == i and get(x, "z") == -i) if i % 50 == 0 then collectgarbage() end
  local t = {v = i} set(t, "z", 1) assert(get(t, "v") == i) assert(first({[0] = 5, 6}) == 5) end
local a = ffi.new("int32_t[8]", 1, 2, 3, 4, 5, 6, 7, 8) local n = 0 for i = 1, 400 do n = n + get(a, i % 8 / 2) + get(a, (i % 4) * 1.0) set(a, i % 8 * 0.5, i) end print(n, get(a, -0.5), get(a, 7.9))
print(pcall(get, a, "x")) print(pcall(get, a, {})) print(pcall(get, a, nil)) print(pcall(set, a, true, 1))
print(pcall(get, nil, "a")) print(pcall(set, 5, 1, 1)) print("done")
do local a, b = ffi.new("uint8_t[32]"), ffi.new("uint8_t[32]") for i = 0, 31 do b[i] = i end
  for i = 1, 100 do ffi.copy(a, b, i % 32 + 0.0) ffi.fill(a + 3, 2.0, 9) ffi.copy(a + 8, "hello", 3.0) end
  print(ffi.string(a, 12):byte(1, -1)) end
-- Constants of C structs, strings as C pointers, ffi.copy and ffi.string in hot code.
do
  local ffi = require "ffi"
  ffi.cdef[[struct Q { static const int A = 7; static const int B = -3; int f; };]]
  local cc, uc, copy, str = ffi.typeof "const unsigned char *", ffi.typeof "const char *", ffi.copy, ffi.string
  local Q = ffi.new("struct Q", 5)
  local buf = ffi.new("uint8_t[?]", 4000)
  local function first(s) local p = cc(s) - 1 return p[1], p[#s] end
  local function consts(q) return q.A + q.B + q.f end
  local function viaup() return Q.A * 2 + Q.f end
  local function put(s, n) copy(buf + 3, s, n) return str(buf + 3, n) end
  local function put2(p, n) copy(buf + 200, p, n) return str(buf + 200, n) end
  local function cast(s) return ffi.cast("const char *", s)[0] end
  local n, out = 0, {}
  for i = 1, 3000 do
    local s = "text " .. i .. ("x"):rep(i % 40)
    local a, b = first(s) n = n + a + b + consts(Q) + viaup() + cast(s)
    assert(put(s, #s) == s) assert(put2(cc(s), #s) == s) assert(put2(buf, 0) == "") assert(put(s, 2) == "te")
    if i % 500 == 0 then collectgarbage() out[#out + 1] = n end
  end
  print(n, table.concat(out, " "))
  -- Other types and values than before, and errors.
  print(pcall(consts, { A = 1, B = 2, f = 3 }), pcall(consts, setmetatable({ B = 2, f = 3 }, { __index = { A = 9 } })))
  print(pcall(first, 5), (select(2, pcall(put, "abc", 4)):gsub("0x%x+", "")))
  local conv = uc for i = 1, 200 do local function f(t, s) return t(s) end if i == 150 then conv = cc end assert(ffi.istype(i < 150 and "const char *" or cc, f(conv, "abc"))) end
  local function g(t, s) return tonumber(t(s)[0]) end
  for i = 1, 400 do local t = i % 100 < 50 and cc or uc assert(g(t, "\200") == (t == cc and 200 or -56), i) end
  print((pcall(function() return Q.nope end)))
end
