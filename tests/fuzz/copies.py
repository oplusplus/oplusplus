"""A random program with many copies of functions that share variables: python3 copies.py SEED"""
import random, sys
R = random.Random(int(sys.argv[1]))
pick, chance = R.choice, lambda p: R.random() < p
out = []
p = out.append
VARS = ['a', 'b', 'c']
FUNCS = ['f1', 'f2', 'f3']
def expr(names, fns, d=0):
    c = [lambda: str(R.randint(-9, 9)), lambda: pick(names), lambda: pick(names), lambda: 't[%s %% 4 + 1]' % pick(names)]
    if d < 2: c += [lambda: '(%s %s %s)' % (expr(names, fns, d + 1), pick('+-*'), expr(names, fns, d + 1))]
    if d < 2 and fns: c += [lambda: '%s(%s)' % (pick(fns), expr(names, fns, d + 1))] * 2
    return pick(c)()
def stmt(names, fns, d=0):
    v = pick(VARS)
    c = [lambda: '%s = (%s) %% 1009' % (v, expr(names, fns)), lambda: '%s = (%s + %s) %% 1009' % (v, v, expr(names, fns)), lambda: 't[%s %% 4 + 1] = (%s) %% 1009' % (pick(names), expr(names, fns)),
        lambda: 'kind = %s' % pick(['x', '"s"', 'nil', 'x % 2 == 0', 'kind']), lambda: 'a, b = b, a', lambda: 'if %s %s %s then %s = %s end' % (pick(names), pick(['<', '==', '>=']), pick(names), v, expr(names, fns) + ' % 1009')]
    if d < 1: c += [lambda: 'for i = 1, %s do %s end' % (pick(['5', 'x % 7', '60']), stmt(names, fns, 1)), lambda: 'local i = x %% 9 while i > 0 do i = i - 1 %s end' % stmt(names, fns, 1)]
    return pick(c)()
nmakes = R.randint(1, 2)
for m in range(nmakes):
    p('local function make%d(a, shared, other)' % m)
    p('  local b, c, kind, t = %s, a %% %d, nil, { a, 2, 3, 4 }' % (pick(['0', '1', 'a * 2']), R.randint(2, 9)))
    names = ['a', 'b', 'c', 'x', 'shared']
    fns = []
    for f in FUNCS[:R.randint(1, 3)]:
        p('  local function %s(x) %s return (%s) %% 1009 end' % (f, ' '.join(stmt(names, fns) for _ in range(R.randint(1, 2))), expr(names, fns)))
        fns.append(f)
    p('  local function pair(x) if other then %s = %s + 1 %s = (%s + other.%s(x %% 50)) %% 1009 end return %s end' % ('a', 'a', 'b', 'b', 'f1', pick(['a', 'b', 'a + b'])))
    p('  return { %s, pair = pair, see = function() return a, b, c, tostring(kind), t[1], t[2] end, set = function(x) a = x end }' % ', '.join('%s = %s' % (f, f) for f in fns))
    p('end')
    out.append('local names%d = { %s }' % (m, ', '.join('"%s"' % f for f in fns)))
n = pick([2, 3, 8, 40, 100])
p('local all = {} for i = 1, %d do all[i] = %s end' % (n, 'make%d(i, i %% 3, all[i - 1])' % 0 if nmakes == 1 or chance(.5) else '(i % 2 == 0 and make0 or make1)(i, i % 3, all[i - 1])'))
p('local sum, first = 0, names0[1]')
def call():
    o = pick(['all[i %% %d + 1]' % n, 'all[(i * 7) %% %d + 1]' % n, 'all[1]'])
    return pick([lambda: 'sum = (sum + %s.f1(i)) %% 100003' % o, lambda: 'sum = (sum + %s.pair(i)) %% 100003' % o, lambda: '%s.set(i %% 90)' % o, lambda: 'local z = %s sum = (sum + z.f1(sum % 50) + z.pair(i)) %% 100003' .replace('%%', '%').replace('%s', o, 1)])()
for r in range(R.randint(1, 3)):
    body = ' '.join('do %s end' % call() for _ in range(R.randint(1, 3)))
    p(pick(['for i = 1, %d do %s end', 'local function run(n) for i = 1, n do %s end end run(%d) run(%d)', 'do local own = 0 local function add(x) own = (own + x) %% 1009 return own end for i = 1, %d do %s sum = sum + add(i) end end'])
        .replace('%%', '%').replace('%d', str(R.choice([80, 300, 900]))).replace('%s', body))
# Functions made for each call, whose variables are still on the stack.
p('local function each(f, n) local s = 0 for i = 1, n do s = (s + f(i)) % 100003 end return s end')
p('for i = 1, %d do local v = i sum = (sum + each(function(x) %s return x + v + i end, %d)) %% 100003 sum = sum + v end' % (R.randint(20, 90), pick(['v = (v + x) % 1009', '', 'if x > 3 then v = v + 1 end', 'sum = sum + 1']), R.choice([3, 10, 60])))
p('print(sum) for i = 1, #all do print(all[i].see()) end')
print('\n'.join(out))
