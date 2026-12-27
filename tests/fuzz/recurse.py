#!/usr/bin/env python3
"""Random functions that call themselves: how they compare, add, return and wait for results, with several closures of each,
numbers that stop being whole, extra arguments, and other calls in between."""
import random, sys

r = random.Random(int(sys.argv[1]))
FUEL = 150  # calls before everything returns; `pcall` and coroutines nest about 200 deep, not quite the same everywhere


def number():
    return r.choice(["0", "1", "2", "3", "-1", "7", "1.5", "0.5", "2.0", "100", "2^53", "1e300"])


def value(names, deep=0):
    k = r.random()
    if k < 0.35 or deep > 2: return r.choice(names)
    if k < 0.5: return number()
    if k < 0.9: return f"({value(names, deep + 1)} {r.choice('+-+-*')} {value(names, deep + 1)})"
    return f"{r.choice(['up', 'n', 'm'])} {r.choice('+-')} {r.randint(1, 3)}"


def test():
    return f"{r.choice('nm')} {r.choice(['==', '<', '<=', '>', '>=', '~='])} {r.choice(['0', '1', '2', '1', '0', '3.5', 'm', 'nil'][:6 + (r.random() < .2)])}"


def step():
    return r.choice(["n - 1", "n - 1", "n - 2", "n - 1.0", "n / 2", "m, n - 1", "m - 1, n - 1", "n - 1, m - 1", "n - 1, m, 5", "", "n - 1, up"])


def call(me):
    k = r.random()
    if k < 0.75: return f"{me}({step()})"
    if k < 0.82: return f"({me}({step()}))"
    if k < 0.88: return f"other({step()})"
    if k < 0.94: return f"select(2, pcall({me}{', ' + step() if (s := step()) else ''}))"
    return f"wrap({me}{', ' + s if (s := step()) else ''})"


def body(me, ind, more):
    out, names = [], ["n", "m"] + ["select('#', ...)"] * (2 if more else 0)
    def put(s, extra=0): out.append("  " * (ind + extra) + s)
    put("fuel = fuel - 1 if fuel < 0 then return 1 end")
    put("n, m = n or 1, m or 2")
    for _ in range(r.randint(1, 3)):
        small = f"{r.choice(['inc', 'pick'])}({r.choice(['n', 'm', 'n, m', 'up', 'n - 1'])})"
        put(f"if {test()} then return {r.choice([value(names), number(), 'up', 'n', 'n + 1', 'n + 1, m', '', call(me), 'm - 1'] + [small] * 3)} end")
    for i in range(r.randint(1, 4)):
        k, v = r.random(), f"v{i}"
        if k < 0.45: put(f"local {v} = {call(me)}"); names.append(f"num({v})")
        elif k < 0.55: put(f"local {v}, w{i} = {call(me)}"); names += [f"num({v})", f"num(w{i})"]
        elif k < 0.65: put(call(me).lstrip("(") if False else f"{me}({step()})")
        elif k < 0.75: put(f"up = up + {r.choice(['1', '0.5', 'n'])}")
        elif k < 0.85: put(f"if {test()} then n = {r.choice(['n + 1', 'm', 'n * 2', 'n + 0.5'])} end")
        else: put(f"local {v} = {value(names)}"); names.append(v)
    a, b = call(me), call(me)
    put(r.choice([f"return num({a}) + num({b})", f"return {a}", f"return ({a})", f"local x = {a} return num(x) + 1", f"local x, y = {a}, {b} return num(x) - num(y)", f"return {me}({step()})"]))
    return out


print("local fuel = 0")
print("local function num(x) if type(x) == 'number' then return x end return 1 end")
# Small enough to be put in the place of their calls, also where one takes over the frame.
print("local function inc(x) return num(x) + 1 end local function pick(x, y) if x == y then return 1 end return x end")
print("local function wrap(f, ...) return coroutine.wrap(function(...) coroutine.yield() return f(...) end)(...) or 3 end")
print("local h = 0")
print("local function show(...) local s = '' for i = 1, select('#', ...) do local v = select(i, ...) s = s .. ' ' .. (type(v) == 'number' and ('%.14g'):format(v) or type(v)) end return (s:gsub('-?nan', 'nan')) end")
count = r.randint(1, 3)
for f in range(count):
    # The function is a local, a global, or an upvalue that changes.
    how = r.choice(["local", "local", "local", "global", "late"])
    more = r.random() < .3
    args = "n, m, ..." if more else "n, m"
    print(f"local function make{f}(up)")
    print("  local other = num")
    if how == "global": print(f"  function G{f}({args})"); me = f"G{f}"
    elif how == "late": print(f"  local f f = function({args})"); me = "f"
    else: print(f"  local function f({args})"); me = "f"
    print("\n".join(body(me, 2, more)))
    print("  end")
    print(f"  return {me}, function(g) other = g end")
    print("end")
for f in range(count):
    g = r.randrange(count)
    print(f"do local a, seta = make{f}({number()}) local b, setb = make{g}({number()}) seta(b) setb(a)")
    print(f"  for i = 1, {r.choice([30, 120])} do")
    args = [", ".join(number() if r.random() < .3 else str(r.randint(0, 9)) for _ in range(r.randint(1, 3))) for _ in range(3)]
    for k, a in enumerate(args):
        print(f"    fuel = {FUEL} {'if i % 7 == 0 then' if k == 2 else 'do'} local s = show(pcall({r.choice('aab')}, {a})) if i % 29 == 0 then print(i, s) end end")
    if r.random() < .5: print(f"    if i % 10 == 0 then a, seta = make{f}(i) seta(b) end")
    print("  end\nend")
