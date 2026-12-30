"""luaumath.py SEED: random Luau with the functions of `math` that only Luau has, loops over tables without `pairs`, and `typeof`."""
import random, sys
r = random.Random(int(sys.argv[1])); c = r.choice
VARS = ["x", "y", "z", "i", "f"]
ODD = ["0", "-0.0", "0.5", "-0.5", "1", "-1", "2.5", "3", "-7.25", "1e300", "-1e300", "1/0", "-1/0", "0/0", "2^52 + 0.5", "2^53", "0.49999999999999994", "\"4\"", "100"]
def num(d):
    k = r.random()
    if d <= 0 or k < .3: return c(VARS) if r.random() < .75 else c(ODD)
    if k < .75: return call(d - 1)
    if k < .9: return "(%s %s %s)" % (num(d - 1), c("+-*/%"), num(0))
    return "(if typeof(%s) == \"%s\" then %s else %s)" % (c(VARS + ["t", "s", "math.pi", "print"]), c(["number", "string", "table", "function"]), num(0), num(0))
def call(d):
    f = c(["clamp", "clamp", "round", "round", "sign", "sign", "lerp", "map", "pow", "pow", "deg", "rad", "log10", "noise", "random", "random", "isnan", "isinf", "isfinite", "assert", "object", "noise"])
    b = "math." + f if r.random() < .7 else f
    if f == "clamp": return "%s(%s, %s)" % (b, num(d), c(["1, 5", "-2.5, 2.5", "0, i", "-i, i", "0.5, 7", "x, y", "3, 3", "-1/0, 0"]))
    if f == "lerp": return "%s(%s, %s, %s)" % (b, num(d), num(0), c(["0.5", "1", "0", "f", "i / 10"]))
    if f == "map": return "%s(%s, 0, 10, %s, %s)" % (b, num(d), num(0), num(0))
    if f == "pow": return "%s(%s, %s)" % (b, num(d), c(["2", "3", "0.5", "-1", "0", "i % 4", "f", "1/3"]))
    if f == "noise": return "%s(%s)" % (b, ", ".join(num(0) for _ in range(r.randint(1, 3))))
    if f == "assert": return "assert(%s, 'none')" % c([num(d), num(d), "if i % 50 == 49 then nil else " + num(0)])
    if f == "object": return "M.get({ v = %s })" % num(d) if r.random() < .3 else "get(setmetatable({ v = %s }, M))" % num(d)
    if f == "random": return "%s(%s)" % (b, c(["", "", "6", "i", "1, 6", "-3, i", "i, i + 9", "x", "1, 2^20", "i - 3"]))
    if f.startswith("is"): return "(if %s(%s) then %s else %s)" % (b, num(d), num(0), num(0))
    return "%s(%s)" % (b, num(d))
def loop(d):
    over = c(["t", "t", "l", "l", "{ i, x, y }", "{ a = i }", "m", "own", "{}", "l"] + (["x"] if r.random() < .1 else []))
    inner = c(["x += tonumber(v) or 1", "z = %s" % num(1), "if v == i then break end x += 1", "if type(k) == 'number' then y = k end", "if %s > 0 then continue end f += 1" % num(0), stat(d - 1)])
    return "for k, v in %s do %s end" % (over, inner)
def stat(d):
    k = r.random()
    if k < .5 or d <= 0: return "%s = %s" % (c(["x", "y", "z", "f"]), num(2))
    if k < .8: return loop(d)
    if k < .88: return c(["if l[1] then l[i % #l + 1] = i end", "t[i % 9] = nil", "if #l < 20 then l[#l + 1] = 1 end", "l = { i, 2 }", "s ..= '1' if #s > 9 then s = '' end"])
    if k < .95: return "if %s < %s then %s else %s end" % (num(0), num(0), stat(d - 1), stat(d - 1))
    return "for j = 1, %d do %s end" % (r.randint(2, 9), stat(d - 1))
names = "clamp round sign lerp map pow deg rad log10 noise random isnan isinf isfinite".split()
print("local " + ", ".join(names) + " = " + ", ".join("math." + n for n in names))
print("local function show(v) return if v ~= v then 'nan' elseif type(v) == 'number' then string.format('%.10g', v) else tostring(v) end")
# One key at most in the hash part: the order there is another one in Luau.
print("local M = {} M.__index = M function M.get(o) return o.v end local function get(o) return o:get() end setmetatable(M, { __index = function(o, k) return 7 end })")
print("local t, l, s = { 1, 2, 3, a = 4 }, { 3, 2, 1 }, '1'")
print("local m = setmetatable({ 4, 5 }, { __index = t })\nlocal own = setmetatable({}, { __iter = function() return next, { 7, 8, z = 1 } end })")
# What gets out of hand starts anew, so that loops go on with numbers of all sizes.
tame = "if x ~= x or math.abs(x) > 1e15 then x = i end if y ~= y or math.abs(y) > 1e15 then y = 0.5 end if z ~= z or math.abs(z) > 1e15 then z = 2 end if f ~= f or math.abs(f) > 1e6 then f = 0.25 end if #l > 20 then l = {} end"
for k in range(3):
    print("local function f%d(i, x, y, z, f)" % k)
    for _ in range(r.randint(1, 3)): print("  " + stat(1))
    print("  return %s, %s\nend" % (num(1), c(["f", "z", num(1)])))
for k in range(3):
    print("local function g%d(n)\n  local x, y, z, f = %d, %s, 1, 0.25\n  for i = %s do" % (k, r.randint(0, 9), c(["1", "2.5", "-3"]), c(["1, n", "0, n, 2", "n, 1, -1"])))
    for _ in range(r.randint(1, 4)): print("    " + stat(2))
    if r.random() < .6: print("    x, f = f%d(i, x, y, z, f)" % r.randint(0, 2))
    print("    x, y, z, f = tonumber(x) or 1, tonumber(y) or 2, tonumber(z) or 3, tonumber(f) or 0.5\n    %s\n  end\n  return x, y, z, f\nend" % tame)
print("""math.randomseed(%d)
for n = 1, 5 do
  for k, g in { g0, g1, g2 } do
    local ok, x, y, z, f = pcall(g, n * n * 14)
    if ok then print(n, k, show(x), show(y), show(z), show(f)) else print(n, k, x) end
  end
  for i = 1, 60 do for k, g in { f0, f1, f2 } do local ok, x, z = pcall(g, i, n, 2.5, 3, 0.5) if i %% 20 == 0 then print(k, ok, show(x), show(z)) end end end
end
print(math.random(1000000))""" % r.randint(0, 99999))
