#!/usr/bin/env python3
"""Random functions that call themselves as the last thing they do and return nothing, as in a heap, over objects that have the same
fields in different places: set in any order, cleared, set again. Some never end, some fail on the way."""
import random, sys

r = random.Random(int(sys.argv[1]))
FIELDS = ["a", "b", "c", "d", "e", "f", "g", "h", "k"]
MAIN = r.sample(FIELDS, 3)
STOPS = ["error('stop')", "local z = nil + s", "return"]


def field(): return r.choice(MAIN)
def obj(): return r.choice(["t[i]", "t[i + 1]", "t[1]", "t[i % n + 1]", "o", "o"])
def num(): return r.choice(["1", "2", "0.5", "i", "3", "i % 4", "-1"])
def read(): return f"({obj()}.{field()} or {num()})"


def test():
    return r.choice([f"{read()} < {read()}", f"{read()} >= {num()}", "t[i] < t[i % n + 1]", f"i % {r.randint(2, 5)} == 0", f"{obj()}.{field()}", f"not {obj()}.{field()}",
                     "t[i] == o", "less(t[i], o)"])


def act():
    f = field()
    return r.choice([f"{obj()}.{f} = {read()} + {num()}", f"s = (s * 3 + {read()}) % 10007", f"{obj()}.{f} = nil", f"{obj()}.{r.choice(FIELDS)} = {num()}",
                     f"local x = {obj()} s = s + (x.{f} or 1) x.{field()} = s % 9 s = s - (x.{f} or 2)", "t[i], t[i % n + 1] = t[i % n + 1], t[i]", "o = t[i]",
                     f"rawset({obj()}, '{f}', {num()})", f"n0 = n0 + 1 s = s + #t", f"s = (s + other({obj()}, i)) % 10007",
                     f"if {test()} then s = s + 1 else {obj()}.{f} = {num()} end"])


def again(me, more):
    step = r.choice(["i + 1", "i + 1", "i + 1", "i + 2", "i * 2", "i + (s % 2) + 1"])
    return f"{me}(t, {step}, n, {r.choice(['o', 'o', 't[i]'])}{more})"


def function(me, k):
    """In the function's parts between tests, `me` is called only right before the end."""
    more = r.choice(["", "", "", ", 1, 2"])
    out = [f"  if i > n then {r.choice(['return', 'return', 's = s + 1 return', 'if n > 0 then return end'])} end"]
    for _ in range(r.randint(1, 4)): out.append("  " + act())
    if r.random() < .25: out.append(f"  if s % {r.choice([97, 501])} == 0 then {r.choice(STOPS)} end")
    k = r.random()
    if k < .3: out.append("  " + again(me, more))
    elif k < .6: out.append(f"  if {test()} then {act()} {again(me, more)} else {act()} {again(me, more)} end")
    elif k < .8: out.append(f"  if {test()} then {again(me, more)} elseif {test()} then {act()} {again(me, more)} end")
    else: out.append(f"  if {test()} then return end {act()} {again(me, more)}")
    return "\n".join(out)


print("local s, n0 = 0, 0")
print("local M = {} M.__index = M M.%s = %s" % (field(), num().replace("i", "4")))
print("M.__lt = function(x, y) return (x.%s or 0) < (y.%s or 1) end" % (field(), field()))
print("local function less(x, y) return x < y end")
print("local function other(x, i) return (x.%s or 1) + i %% 3 end" % field())
print("local function make(i, order) local o = {} for j = 1, #order do o[order[j]] = (i * j) % 11 end return setmetatable(o, M) end")
print("local orders = { %s }" % ", ".join("{ %s }" % ", ".join(f"'{f}'" for f in r.sample(FIELDS, r.randint(1, 9))) for _ in range(r.randint(1, 5))))
print("local function fresh(n) local t = {} for i = 1, n do t[i] = make(i, orders[i % #orders + 1]) end return t end")
count = r.randint(1, 3)
for k in range(count):
    how = r.choice(["local", "local", "global", "late"])
    head = {"local": f"local function f{k}", "global": f"function G{k}", "late": f"local f{k} f{k} = function"}[how]
    me = f"G{k}" if how == "global" else f"f{k}"
    print(f"{head}(t, i, n, o{r.choice(['', '', ', p, ...'])})\n{function(me, k)}\nend")
    print(f"local run{k} = {me}")
print("local function sum(t) local x = 0 for i = 1, #t do for _, f in ipairs { %s } do x = (x * 7 + (rawget(t[i], f) or 3)) %% 100003 end end return x end" % ", ".join(f"'{f}'" for f in FIELDS))
print(f"for r = 1, {r.choice([40, 120])} do")
for k in range(count):
    size = r.choice(["8 + r % 5", "30", "3", "r % 40 + 1"])
    print(f"  do local t = fresh({size}) local ok = pcall(run{k}, t, 1, #t, t[1]) s = s % 10007 if r % 9 == 0 then print(r, ok, ('%.10g'):format(s), n0, ('%.10g'):format(sum(t))) end end")
print("end")
if r.random() < .3:
    # Without an end: that has to be an error, not a crash.
    print("local function deep(t, i) t.c = i if i % 3 == 0 then t.d = i end deep(t, i + 1) end")
    print("for k = 1, 3 do local t = {} print(pcall(deep, t, 1) == false, t.c > 1000) end")
