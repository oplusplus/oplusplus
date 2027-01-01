# Prints a random program for O++, or with `plain` the same one in Lua 5.5, line by line: python3 opp.py NUMBER [plain].
# It has `??`, `?.`, short functions, `+=` and the like, `continue` and default values.
import random, sys
r = random.Random(int(sys.argv[1])); which = len(sys.argv) > 2
NAMES = ['a', 'b', 'c', 't', 'u']
out = []
def line(pair, d): out.append('  ' * d + pair[which])
def both(s): return (s, s)
# Each gives the same expression twice.
def expr(d):
    k = r.randrange(13) if d > 0 else r.randrange(3)
    if k == 0: return both(r.choice(NAMES))
    if k == 1: return both(r.choice(['nil', 'false', 'true', '0', '1', '2.5', '"s"', 'i', 'n']))
    if k == 2: return both(r.choice(['t.x', 't.y', 't[i % 3 + 1]', 'G.x', 'u and u.x']))
    a, b = expr(d - 1), expr(d - 1)
    if k <= 4: return (f'({a[0]} ?? {b[0]})', f'(function(v) if v ~= nil then return v end return {b[1]} end)({a[1]})')
    if k == 5: f, g = r.choice('xyz'), r.choice('xyz'); return (f'u?.{f}?.{g}', f'get(get(u, "{f}"), "{g}")')
    if k == 6: return (f't.f?.({a[0]})', f'(function(f) if f ~= nil then return (f({a[1]})) end end)(t.f)')
    if k == 7: return (f'(x -> {a[0]})({b[0]})', f'(function(x) return {a[1]} end)({b[1]})')
    if k == 8: return (f'(|x, ...| -> log(x ?? ...))({a[0]}, {b[0]})', f'(function(x, ...) return log((function(v, ...) if v ~= nil then return v end return (...) end)(x, ...)) end)({a[1]}, {b[1]})')
    if k == 9: return (f'log({a[0]})', f'log({a[1]})')
    if k == 10: o = r.choice(['and', 'or', '==', '~=']); return (f'({a[0]} {o} {b[0]})', f'({a[1]} {o} {b[1]})')
    if k == 11: o = r.choice(['+', '*', '-', '..']); return (f'(num({a[0]}) {o} num({b[0]}))', f'(num({a[1]}) {o} num({b[1]}))')
    return (f'h({a[0]})', f'h({a[1]})')
def loops(d, depth):
    k = r.randrange(4); n = r.randint(2, 6); w = f'w{len(out)}'
    c = expr(1); early = r.random() < 0.7; late = r.random() < 0.3
    go = lambda d: line((f'if {c[0]} then continue end', f'if {c[1]} then goto next{w} end'), d)
    # A label at the end of a block may be jumped to past its variables, but not before the condition of `repeat`.
    if k == 0: line(both(f'for {w} = 1, {n} do'), d)
    elif k == 1: line(both(f'for _, {w} in ipairs({{ 3, 1, 2 }}) do'), d)
    elif k == 2: line(both(f'local {w} = 0 while {w} < {n} do'), d)
    else: line((f'local {w} = 0 repeat', f'local {w} = 0 repeat do'), d)
    if k >= 2: line((f'{w} += 1', f'{w} = {w} + 1'), d + 1)
    if early: go(d + 1)
    close = r.random() < 0.3
    if close: line(both(f'local z{w} <close> = closing({w})'), d + 1)
    for _ in range(r.randint(1, 3)): stat(d + 1, depth - 1)
    if late: go(d + 1)
    if r.random() < 0.4: line(both(f'fs[#fs + 1] = function() return {w} end'), d + 1)
    label = ' ' if not (early or late) else f' ::next{w}:: '
    if k == 3: line((f'until {w} >= {n}', f'{label}end until {w} >= {n}'), d)
    else: line(('end', f'{label}end'), d)
def stat(d, depth):
    k = r.randrange(10)
    if depth > 0 and k < 3: return loops(d, depth)
    e = expr(2); op = r.choice(['+', '-', '*', '/', '//', '%', '^', '..'])
    v = lambda e: (f'num({e[0]}, 1)', f'num({e[1]}, 1)')
    if k == 3:
        c = expr(1); line((f'if {c[0]} then', f'if {c[1]} then'), d); stat(d + 1, 0); line(both('end'), d); return
    if k == 4: f = r.choice('xyz'); return line((f'u?.{f} = {e[0]}', f'if u ~= nil then u.{f} = {e[1]} end'), d)
    if k == 5: s = v(e); return line((f'n {op}= {s[0]} n = small(n)', f'n = n {op} ({s[1]}) n = small(n)'), d)
    if k == 6: s = v(e); f = r.choice(['N.x', 'N[p]', 'N[log(p)]', 'N[i % 3 + 1]']); o, i = f[0], f[1:]; i = '"x"' if i == '.x' else i[1:-1]; return line((f'{f} {op}= {s[0]} p = p % 3 + 1', f'do local o, j = N, {i} o[j] = o[j] {op} ({s[1]}) end p = p % 3 + 1'), d)
    if k == 7: s = v(e); return line((f'N[p] {op}= (function() p = p % 3 + 1 if p == 2 then N = fresh() end return {s[0]} end)()', f'do local o, j = N, p o[j] = o[j] {op} ((function() p = p % 3 + 1 if p == 2 then N = fresh() end return {s[1]} end)()) end'), d)
    if k == 8: return line((f'local {r.choice("abc")} = {e[0]}',) * 2 if e[0] == e[1] else (f'a = {e[0]}', f'a = {e[1]}'), d)
    return line((f'log({e[0]})', f'log({e[1]})'), d)
out.append('''local trace, count, fs = 0, 0, {}
local function log(v) count = count + 1 local s = type(v) == "number" and string.format("%.6g", v) or type(v) == "string" and v or type(v) trace = (trace * 31 + #s + s:byte(1) * count) % 1000003 return v end
local function num(v, least) if type(v) ~= "number" or v ~= v or v > 1000 or v < (least or -1000) then return 1 end return v end
local function small(v) v = tonumber(v) if v == nil or v ~= v or v > 1e6 or v < -1e6 then return 1 end return v end
-- Errors name variables that only one of the two has.
local function result(ok, v) return ok and v or ok end
local function get(o, k) if o == nil then return nil end return o[k] end
local function closing(w) return setmetatable({}, { __close = function() log(w) end }) end
local function fresh() return setmetatable({ x = 1 }, { __index = function(_, k) log(k) return 2 end, __newindex = function(o, k, v) log(k) rawset(o, k, small(v)) end }) end
G = { x = 3 }''')
for j in range(2):
    # A default value doesn't see the parameters after it, which Lua would.
    NAMES.remove('c'); d1 = expr(2); NAMES.append('c'); d2 = expr(2); dots = r.random() < 0.5; tail = ', ...' if dots else ''
    out.append((f'local function f{j}(i, t, u, h, a, b = {d1[0]}, c = {d2[0]}{tail})', f'local function f{j}(i, t, u, h, a, b, c{tail}) ')[which])
    if which: out[-1] += f'if b == nil then b = {d1[1]} end if c == nil then c = {d2[1]} end'
    out.append('  local n, p, N = 1, 1, fresh()')
    for _ in range(r.randint(2, 5)): stat(1, 2)
    if dots: out.append("  log(select('#', ...))")
    out.append('  log(a) log(b) log(c) log(n) log(p) return n, N[p]\nend')
out.append(f'''for i = 1, {r.choice([30, 300])} do
  local t = {{ i, i % 2 == 0 and "k" or nil, x = i % 4, f = i % 3 ~= 0 and log or nil }} t.y = i % 5 == 0 and t or nil
  local u = i % 4 ~= 0 and {{ x = t, y = i % 3 == 0 and {{ z = i }} or nil }} or nil
  local function h(v) return v ~= nil and v ~= false end
  log(result(pcall(f0, i, t, u, h, i % 3 == 0 and i or nil, i % 7 == 0 and false or nil)))
  log(result(pcall(f1, i, t, u, h, i, i % 2 == 0 and i or nil, i % 5 == 0 and "c" or nil, i, nil)))
  for j = 1, #fs do log(fs[j]()) end fs = {{}}
  if i % 10 == 0 then print(i, trace, count) end
end
print((pcall(f0, 1, {{}}, nil, function() end, 1)))''')
print('\n'.join(out))
