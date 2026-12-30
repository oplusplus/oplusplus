"""luaubits.py SEED: random Luau with bit32 and buffer in loops and functions, mostly with fitting arguments, sometimes with others."""
import random, sys
r = random.Random(int(sys.argv[1])); c = r.choice
VARS = ["x", "y", "z", "i", "f", "u"]
ODD = ["-1", "0", "31", "32", "33", "0.5", "-0.7", "2^31", "2^32", "2^32 - 1", "2^53", "-2^31", "1e10", "123456789", "0xdeadbeef", "-3.99", "2^40 + 0.5", "1/3"]
def num(d):
    k = r.random()
    if d <= 0 or k < .3: return c(VARS) if r.random() < .75 else c(ODD)
    if k < .75: return bit(d - 1)
    if k < .85: return "(%s %s %s)" % (num(d - 1), c(["+", "-", "+"]), num(0))
    if k < .9: return "(%s * %s)" % (c(VARS), c(["3", "0.5", "2", "-1"]))
    return read()
def count():
    return c([str(r.randint(0, 31)), str(r.randint(0, 31)), "bit32.band(i, %d)" % c([7, 15, 31]), "i % 32", "i % 9", "bit32.band(%s, 31)" % c(VARS)] + (["i", "-i", "i - 5", "32", "-2", "2.7", "40", "i % 40"] if r.random() < .15 else []))
def field():
    f = r.randint(0, 31); w = r.randint(1, 32 - f)
    k = r.random()
    if k < .4: return "%d, %d" % (f, w)
    if k < .6: return "i %% %d, %d" % (33 - w, w)
    if k < .8: return "%d, i %% %d + 1" % (f, w)
    if k < .9: return "i % 16, i % 15 + 1"
    if k < .97: return str(f)
    return c(["i, 3", "20, i", "-1", "3, 0", "31, 2", "i % 32, i % 32"])
def bit(d):
    f = c(["band", "bor", "bxor", "band", "bor", "bxor", "bnot", "lshift", "rshift", "arshift", "lrotate", "rrotate", "extract", "replace", "countlz", "countrz", "byteswap", "btest"])
    b = "bit32." + f if r.random() < .7 else f
    if f in ("band", "bor", "bxor"): return "%s(%s)" % (b, ", ".join(num(d) for _ in range(r.choice([1, 2, 2, 2, 2, 3, 4]))))
    if f == "btest": return "(if %s(%s, %s) then %s else %s)" % (b, num(d), num(d), num(0), num(0))
    if f in ("bnot", "countlz", "countrz", "byteswap"): return "%s(%s)" % (b, num(d))
    if f == "extract": return "%s(%s, %s)" % (b, num(d), field())
    if f == "replace": return "%s(%s, %s, %s)" % (b, num(d), num(d), field())
    return "%s(%s, %s)" % (b, num(d), count())
SIZE = dict(i8=1, u8=1, i16=2, u16=2, i32=4, u32=4, f32=4, f64=8)
def place(n):
    k = r.random()
    if k < .3: return str(r.randint(0, 64 - n))
    if k < .6: return "i %% %d" % (65 - n)
    if k < .8: return "(i %% %d) * %d" % (64 // n, n)
    if k < .9: return "i %% 8 + %d" % r.randint(0, 57 - n)
    if k < .98: return "bit32.band(%s, %d)" % (c(VARS), 31 if n < 8 else 15)
    return c(["i", "i - 1", "-i", "64 - i", "i * 0.5", "2^32", "64", "f"])
def read():
    k = c(list(SIZE)); return "buffer.read%s(b, %s)" % (k, place(SIZE[k]))
def write():
    k = c(list(SIZE)); return "buffer.write%s(b, %s, %s)" % (k, place(SIZE[k]), num(1))
def stat(d):
    k = r.random()
    if k < .3: return write()
    if k < .7: return "%s = %s" % (c(["x", "y", "z", "f"]), num(2))
    if k < .75: return "u = %s" % bit(1)
    if k < .8: return "x = x + buffer.len(b)"
    if k < .9 and d: return "if %s then %s else %s end" % (c(["bit32.btest(%s, %s)" % (num(0), num(0)), "x > y", "i % 3 == 0"]), stat(d - 1), stat(d - 1))
    if d: return "for i = 1, %d do %s end" % (r.randint(2, 12), stat(d - 1))
    return "x += 1"
names = "band bor bxor bnot lshift rshift arshift lrotate rrotate extract replace countlz countrz byteswap btest".split()
print("local " + ", ".join(names) + " = " + ", ".join("bit32." + n for n in names))
print("local function show(v) return if v ~= v then 'nan' else string.format('%.14g', v) end")
print("local u = 7")
for k in range(4):
    print("local function f%d(b, i, x, y, z, f)" % k)
    for _ in range(r.randint(1, 4)): print("  " + stat(1))
    if k % 2: print("  if x == y then return x, z end")
    print("  return %s, %s" % (c(["x", num(1)]), c(["f", "z", num(1)])))
    print("end")
for k in range(3):
    print("local function g%d(b, n)\n  local x, y, z, f = %d, %s, %s, 0.25\n  for i = %s do" % (k, r.randint(0, 9), c(ODD), c(["1", "0x80000000", "5.5"]), c(["1, n", "0, n", "n, 1, -1", "0, n, 3"])))
    for _ in range(r.randint(1, 5)): print("    " + stat(2))
    if r.random() < .6: print("    x, f = f%d(b, i, x, y, z, f)" % r.randint(0, 3))
    print("    if x ~= x or math.abs(x) > 2^52 then x = i end if y ~= y or math.abs(y) > 2^52 then y = 3 end\n  end\n  return x, y, z, f\nend")
print("""local b = buffer.create(64)
for n = 1, 6 do
  for k, g in {g0, g1, g2} do
    local ok, x, y, z, f = pcall(g, b, n * n * 12)
    if ok then print(n, k, show(x), show(y), show(z), show(f)) else print(n, k, x) end
    local h = 5381 for i = 0, 63 do h = (h * 33 + buffer.readu8(b, i)) % 2^32 end print(h)
    buffer.fill(b, 40, n)
  end
  for i = 1, 60 do for k, g in {f0, f1, f2, f3} do local ok, x, z = pcall(g, b, i, n, 2, 3, 0.5) if i % 20 == 0 then print(k, ok, if ok then show(x) .. show(z) else x) end end end
end""")
