# A random program with functions that call each other at a depth where the stack has to grow, and that set the last
# elements of lists to nil and clear and fill fields, some with a metatable.
import random, sys
r = random.Random(int(sys.argv[1]))
def c(*a): return r.choice(a)
n = r.randint(2, 4)
fields = ['a', 'b', 'next', 'size', '__index']
def stmt(k):
    # The length of a list with holes may be one of several: only `p.m` has some, and nothing asks for its length.
    l, i, f = c('p.l', 'p.l', 'q'), c('d % 9 + 1', 'd % 3 + 1', '1', 'x % 4 + 1'), c(*fields[:4 if r.random() < .95 else 5])
    return c('%s[#%s + 1] = d' % (l, l), '%s[#%s + 1] = x + 0.5' % (l, l), 'x = mix(x, %s[#%s]) %s[#%s] = nil' % (l, l, l, l),
        'p.m[%s] = nil' % i, 'p.m[%s] = %s' % (i, c('d', 'q', 'x', 'nil')), 'x = mix(x, p.m[%s])' % i, 'if #%s > 0 then %s[#%s] = %s end' % (l, l, l, c('d', 'q', 'nil')),
        'local o = p.o p.o = o.%s and o or p o.%s = nil' % (f, f), 'q.%s = %s' % (f, c('d', 'nil', 'p', 'x')), 'x = mix(x, p.o.%s) p.o.%s = %s' % (f, f, c('nil', 'd', 'q')),
        'x = mix(x, q.%s)' % f, 'x = mix(x, border(%s))' % l, 'if d == 1000 then error "no" end', 'if x == -%d then print "no" end' % k,
        'x = mix(x, p:f%d(d - %d, x, q))' % (r.randrange(n), r.randint(1, 3)), 'p:f%d(d - 1, x, q)' % r.randrange(n),
        'local a, b = pcall(p.f%d, p, d - 2, x, q) x = mix(x, b)' % r.randrange(n), 'x = mix(x, (select("#", va(d, unpack(p.few)))))')
print('local unpack = unpack or table.unpack')
print('local function mix(h, v) if type(v) == "number" then return (h * 31 + v * 2) % 1000003 elseif v == nil then return (h * 7 + 1) % 1000003 end return (h * 5 + 3) % 1000003 end')
print('local function border(t) local n = #t return (n == 0 or t[n] ~= nil) and t[n + 1] == nil and 1 or 2 end')
print('local function va(d, ...) if d > 0 and d % 7 == 0 then return va(d - 1, d, ...) end return ... end')
print('local P, left = { few = { 1, 2, 3 } }, 0')
for k in range(n):
    # As many calls as there may be: `left` ends them all.
    body = '\n  '.join(stmt(k) for _ in range(r.randint(2, 7)))
    locs = '\n  '.join('local z%d = d + %d' % (j, j) for j in range(c(0, 0, 3, 12)))
    print('function P:f%d(d, x, q)\n  left = left - 1 if d <= 0 or left < 0 then return x end\n  local p = self\n  %s\n  %s\n  return %s\nend' % (k, locs, body,
        c('x', 'mix(x, d)', 'p:f%d(d - 1, x, q)' % r.randrange(n), 'mix(x, p:f%d(d - 1, x, q))' % r.randrange(n))))
print('local function new() local p = { l = {}, m = { 1, 2, 3 }, o = { size = 1 } }%s return p end' % c('', '', ' p.o = setmetatable(p.o, { __index = { a = 5 } })', ' setmetatable(p.o, { __newindex = function(t, k, v) rawset(t, k, v and 7) end })'))
print('for k, f in pairs(P) do P[k] = f end local make = new new = function() local p = make() for k, f in pairs(P) do p[k] = f end return p end')
run = 'for i = 1, %d do left = %d local q = { i } h = mix(h, p:f%d(%s, i, q)) %s end' % (r.randint(100, 400), r.choice([60, 200, 900]), r.randrange(n), c('i % 40', '12', '70', 'i % 150'), c('', 'if i % 50 == 0 then p = new() end', 'if i % 90 == 0 then collectgarbage() end'))
print('local function go(h) local p = new() %s for k = 1, 9 do h = mix(h, p.m[k]) h = mix(h, p.l[k]) end return h end' % run)
print('print(go(1))')
print(c('print(coroutine.wrap(go)(2))', 'for i = 1, 5 do print(coroutine.wrap(go)(i)) end', 'print(go(3), go(4))'))
