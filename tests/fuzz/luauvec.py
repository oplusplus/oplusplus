#!/usr/bin/env python3
"""luauvec.py SEED: a random Luau program that calculates with vectors, in loops and functions, and uses them as keys."""
import random, sys
R = random.Random(int(sys.argv[1]))
num = lambda: R.choice(["0", "-0", "1", "2", "0.5", "-3", "0.1", "1e10", "1e-3", "7", "-2.25", "1/0", "i", "(i % 5)", "(s % 7)", "'2'"])
def vec(d):
    k = R.randrange(10 if d else 2)
    if k == 9: return f"buffer.readvectorf32x{R.choice('23')}(u, {place()})"
    if k == 0: return f"vector.create({plain()}, {plain()}, {plain()})"
    if k == 1: return R.choice(["a", "b", "c", "k", "l[i % 5 + 1]"])
    if k == 2: return f"({vec(d - 1)} {R.choice('+-*/')} {vec(d - 1)})"
    if k == 3: return f"({vec(d - 1)} {R.choice(['*', '/', '//'])} {num()})"
    if k == 4: return f"({num()} {R.choice(['*', '/', '//'])} {vec(d - 1)})"
    if k == 5: return f"(-{vec(d - 1)})"
    if k == 6: return f"vector.{R.choice(['floor', 'ceil', 'abs', 'sign', 'normalize'])}({vec(d - 1)})"
    if k == 7: return f"vector.{R.choice(['cross', 'max', 'min'])}({vec(d - 1)}, {vec(d - 1)})"
    return R.choice([f"vector.lerp({vec(d - 1)}, {vec(d - 1)}, {plain()})", f"f{R.randrange(2)}({vec(d - 1)}, {vec(d - 1)})"])
place = lambda: R.choice(['0', '4', '(i % 5) * 12', 'i % 48'])
def plain():
    n = num()
    return "2" if n == "'2'" else n
def scalar(d):
    return R.choice([f"{vec(d)}.{R.choice('xyzXYZ')}", f"vector.dot({vec(d)}, {vec(d)})", f"vector.magnitude({vec(d)})", plain()])
def stat(d):
    k = R.randrange(10)
    if k == 9: return f"buffer.writevectorf32x{R.choice('23')}(u, {place()}, {vec(d)})"
    if k < 3: return f"{R.choice('abc')} = {vec(d)}"
    if k == 3: return f"s = (s + {scalar(d)}) % 1000 if s ~= s then s = 0 end"
    if k == 4: return f"if {vec(1)} {R.choice(['==', '~='])} {vec(1)} then s += 1 else {R.choice('abc')} = {vec(1)} end"
    if k == 5: return f"l[{R.choice(['i % 5 + 1', '2'])}] = {vec(d)}"
    if k == 6: return f"k = vector.create(i % {R.choice([3, 4, 9])}, {R.choice(['0', '-0', 'i % 2'])}, 1) t[k] = (t[k] or 0) + 1"
    if k == 7: return f"o.p = {vec(d)} s += if o.p == a then 1 else 2"
    return f"if {scalar(1)} < {scalar(1)} then {R.choice('abc')} = {vec(1)} end"
print("""local a, b, c, k = vector.create(1, 2, 3), vector.create(0.5, -1, 4), vector.zero, vector.one
local s, t, l, o, i = 0, {}, {}, { p = vector.one }, 1
local u = buffer.create(60)
for j = 1, 5 do l[j] = vector.create(j, -j, 0.5) end""")
for n in range(2):
    body = vec(2).replace("f0(", "vector.max(").replace("f1(", "vector.min(")
    print(f"local function f{n}(a, b) local c, k = b, a return {body} end")
print(f"local function out(...) local r = {{}} for _, v in {{...}} do r[#r + 1] = (string.gsub(tostring(v), '%-nan', 'nan')) end print(table.concat(r, ' | ')) end")
for _ in range(R.randint(2, 4)):
    body = "\n    ".join(stat(R.randint(1, 3)) for _ in range(R.randint(2, 6)))
    if R.random() < 0.5: print(f"for q = 1, {R.choice([3, 80, 400])} do i = q\n    {body}\nend")
    else: print(f"local function g(n) i = n\n    {body}\nend for q = 1, {R.choice([5, 150, 500])} do g(q) end")
    print("out(a, b, c, k, s, o.p, unpack(l))")
print("local n = 0 for x, v in t do n += v * (x.x + 2 * math.abs(x.y)) assert(t[x] == v) end out(n)")
