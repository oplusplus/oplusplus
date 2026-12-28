# Random programs in which a call's last argument is another call: of small functions that give one value, none or more, that
# fail, are replaced later, or see other types than before; as arguments of functions, methods and built-in ones, and in returns.
import random, sys
r = random.Random(int(sys.argv[1]))
c = r.choice
names = ['one', 'add', 'mul', 'neg', 'pick', 'none', 'two', 'any', 'dot', 'low', 'deep', 'both', 'len', 'fail']
def num(d):
    if d <= 0 or r.random() < .2: return c(['a', 'b', 'n', '1', '0.5', '-3', 'v.x', 'v.y', 'w.x', 'up'])
    x, y = num(d - 1), num(d - 1)
    return c(['add(%s, %s)' % (x, y), 'mul(%s, %s)' % (x, y), 'neg(%s)' % x, 'pick(%s, %s)' % (x, y), 'max(%s, %s)' % (x, y), 'min(%s, %s)' % (x, y),
        'max(%s, min(%s, %s))' % (x, y, num(d - 1)), 'abs(%s)' % x, 'floor(%s)' % x, 'dot(vec(%s, %s), v)' % (x, y), 'low(vec(%s, %s))' % (x, y),
        '(%s + %s)' % (x, y), '(%s - %s)' % (x, y), 'o:get(%s)' % x, 'o:more(%s, %s)' % (x, y), 'deep(%s)' % x, 'max(1, %s)' % x, 'safe(none(%s))' % x,
        'safe(two(%s))' % x, 'safe(any(%s, %s))' % (x, y), 'sel(2, 0, %s)' % x, 'count(none(%s))' % x, 'count(two(%s))' % x, 'count(1, add(%s, %s))' % (x, y),
        'fail(%s, %s)' % (x, c(['add', 'mul']) + '(%s, 1)' % y), 'at(%s, abs(%s))' % (x, y), 'both(add(%s, %s))' % (x, y), 'swap(%s, two(%s))' % (x, y)])
print('''local max, min, abs, floor, atan = math.max, math.min, math.abs, math.floor, math.atan
local up, trouble = 2, 0
local function cut(x) if x ~= x or x > 1e6 or x < -1e6 then return 1 end return x end
local function vec(x, y) return { x = x, y = y } end
local add, mul = function(a, b) return cut(a + b) end, function(a, b) return cut(a * b) end
local function neg(a) return -a end
local function pick(a, b) if a > b then return a end return b end
local function none(a) if a > 3 then return end return a end
local function two(a) return a, a + 1 end
local function any(a, b) if a > 0 then return a elseif b > 0 then return end return a, b end
local function dot(a, b) return cut(a.x * b.x + a.y * b.y) end
local function low(a) return min(a.x, a.y) end
local function deep(a) return neg(add(a, mul(a, 0.5))) end
local function both(a, b) return add(a, max(up, b or 1)) end
local function safe(a) return a or 7 end
local function sel(n, ...) return (select(n, ...)) end
local function count(...) return select('#', ...) end
local function swap(a, b, d) return cut(b - a + (d or 0)) end
local function at(a, b) return cut(a + atan(b)) end
local function fail(a, b) if b == trouble then error('trouble') end return add(a, b) end
local C = {} C.__index = C
function C:get(d) return cut(self.v + d) end
function C:more(a, b) return self:get(add(a, b)) end
local out = {}
local function show(x) if type(x) == 'number' then return ('%.7g'):format(x + 0.0) end return type(x) == 'string' and (x:find('trouble') and 'trouble' or 'error') or tostring(x) end''')
for k in range(3):
    print('local function run%d(n, a, b, v, w, o)' % k)
    print('  if n == 0 then return %s end' % c(['a', 'b', 'add(a, b)', '0']))
    for _ in range(r.randint(1, 4)):
        t = c(['a', 'b'])
        print('  ' + c(['%s = cut(%s)' % (t, num(3)), 'local q = vec(%s, %s) %s = dot(v, q)' % (num(1), num(2), t), 'if %s > %s then %s = %s end' % (num(1), num(2), t, num(1)),
            'for i = 1, 3 do %s = cut(add(%s, %s)) end' % (t, t, num(1)), 'v.x = cut(%s)' % num(2), 'o.v = %s' % num(1)]))
    print('  ' + c(['return add(%s, run%d(n - 1, a, b, v, w, o))' % (num(1), k), 'return run%d(n - 1, a, b, v, w, o)' % k, 'return cut(run%d(n - 1, a, b, v, w, o) + %s)' % (k, num(2)), 'return pick(a, run%d(n - 1, cut(a), cut(b), w, v, o))' % k]))
    print('end')
print('local function go(f, m, x, y) for i = 1, m do local o = setmetatable({ v = i %% %d }, C) local ok, e = pcall(f, i %% 30, x, y + i %% 3, vec(x, 1.5), vec(2, i %% 5), o) if i %% 37 == 0 or not ok then out[#out + 1] = show(e) if #out > 300 then return end end end end' % r.randint(2, 6))
for k in range(3):
    print('go(run%d, 300, 1, 2) go(run%d, 200, %s, 0.25)' % (k, k, c(['1.5', '-2', '0', '1e5'])))
    print(c(['add = function(a, b) return cut(a - b) end', 'mul = function(a, b) return b, a end', 'mul = function(a) return end', 'trouble = 1', 'up = 0.5', 'C.get = function(s, d) return s.v end', 'neg = abs', 'add = max', 'add = setmetatable({}, { __call = function(_, a, b) return cut(a + b) end })']))
    print('go(run%d, 200, 3, 1) go(run%d, 100, "4", 1) go(run%d, 200, 2.5, 1)' % (k, k, k))
print('print(#out, table.concat(out, " "))')
