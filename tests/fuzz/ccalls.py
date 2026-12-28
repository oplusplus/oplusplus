#!/usr/bin/env python3
# Loops that call C functions while many values are in use: what is in registers is saved once and only taken back when something reads it.
import random, sys
R = random.Random(int(sys.argv[1]))
I = ["i", "a", "b", "c", "n"]
F = ["x", "y", "z", "u", "v", "w", "p", "q"]
out = ["local sin, cos, exp, fmod, floor, sub, byte = math.sin, math.cos, math.exp, math.fmod, math.floor, string.sub, string.byte",
       "local text = ('the quick brown fox'):rep(9)", "local names = { 'ab', 'b', 'abc', 'zz', 'a' }"]
ints, floats = [], []
def num():
    return R.choice(["0.5", "0.25", "1.5", "-0.75", "2.5", "3.0"])
def f(d=0):
    k = R.randrange(9)
    if k < 4 or d > 2: return R.choice(floats)
    if k < 5: return num()
    if k < 6: return "%s * 0.125" % R.choice(ints)
    return "(%s %s %s)" % (f(d + 1), R.choice(["+", "-", "*"]), f(d + 1))
def ci(): return "(%s + %d) %% %d" % (R.choice(ints), R.randrange(9), R.choice([3, 7, 16, 50]))
def call():
    # Arguments stay small, so that nothing becomes infinite or too long.
    k = R.randrange(8)
    if k < 5: return "%s(%s %% 3)" % (R.choice(["sin", "cos", "exp"]), f())
    if k < 6: return "fmod(%s, 7.5)" % f()
    if k < 7: return "sin(%s %% 5) * cos(%s %% 5)" % (f(), f())
    return "#sub(text, %s + 1, %s + 9) * 0.5" % (ci(), ci())
def stat(ind, d):
    k = R.randrange(13)
    if k < 6: return ["%s%s = %s" % (ind, R.choice(floats), call())]
    if k < 7: return ["%s%s = (%s) %% 9" % (ind, R.choice(floats), f())]
    if k < 8: return ["%s%s = %s" % (ind, R.choice([v for v in ints if v not in "in"] or ["c"]), ci())]
    if k < 9: return ["%st[%s + 1] = %s" % (ind, ci(), R.choice(floats + ints))]
    if k < 10: return ["%slocal o = { %s, k = %s } if o.k > 1.5 then s = s + o[1] end" % (ind, R.choice(floats), R.choice(floats))]
    if k < 11: return ["%sif names[%s %% 5 + 1] < 'b' then m = m .. '' .. sub(text, %s + 1, %s + 3) m = sub(m, 1, 20) end" % (ind, R.choice(ints), ci(), ci())]
    if d > 1: return ["%ss = s + %s" % (ind, R.choice(floats))]
    r = ["%sif %s %s %s then" % (ind, R.choice(floats), R.choice(["<", ">"]), num())]
    for _ in range(R.randrange(1, 4)): r += stat(ind + "  ", d + 1)
    if R.random() < .4:
        r.append(ind + "else")
        for _ in range(R.randrange(1, 3)): r += stat(ind + "  ", d + 1)
    return r + [ind + "end"]
for k in range(R.randrange(2, 4)):
    ints = ["i", "n"] + R.sample(["a", "b", "c"], R.randrange(1, 4)); floats = F[:R.randrange(2, 9)]
    mine = [v for v in ints if v not in "in"]
    out.append("local function f%d(n, t)\n  local s, m = 0.0, 'm'" % k)
    out.append("  local %s = %s" % (", ".join(mine), ", ".join(str(R.randrange(1, 9)) for _ in mine)))
    out.append("  local %s = %s" % (", ".join(floats), ", ".join(num() for _ in floats)))
    out.append("  for i = 1, n do")
    for _ in range(R.randrange(3, 14)): out += stat("    ", 0)
    out.append("    s = (s + %s) %% 1000" % " + ".join(floats))
    out.append("  end\n  return s, m, %s, %s\nend" % (", ".join(mine), ", ".join(floats)))
out.append("local function show(...) local r = {} for i = 1, select('#', ...) do local v = select(i, ...) r[i] = type(v) == 'number' and ('%.12g'):format(v) or tostring(v) end print(table.concat(r, ' ')) end")
for k in range(9):
    if "local function f%d(" % k in "\n".join(out):
        out.append("do local t = {} for j = 1, 60 do t[j] = j * 0.5 end show(f%d(%d, t)) show(f%d(%d, t)) show(unpack and unpack(t, 1, 50) or table.unpack(t, 1, 50)) end" % (k, R.choice([150, 400, 900]), k, R.choice([7, 300])))
print("\n".join(out))
