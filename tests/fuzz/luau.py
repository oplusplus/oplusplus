# Random programs in Luau: its syntax with types that are read and then ignored, `continue`, `+=`, `if` as a value, `const`, texts with
# values in them, loops without `pairs`, bit32, buffer and the rest of its library, in functions and loops that run often enough to be compiled.
import random, sys
r = random.Random(int(sys.argv[1]))
c = r.choice
TY = ['number', 'any', 'number?', '(number | string)', 'typeof(1)', 'unknown', 'number & any', 'Num', 'Box<number>?', '"a" | "b" | number', '{ number } | number']
tab = ['']
def w(s): print(tab[0] + s)
def ty(p=.4): return ': ' + c(TY) if r.random() < p else ''
def lit():
    return c(['0', '1', '2', '3', '7', '-1', '0.5', '1.25', '1e3', '0x1F', '0b1011', '1_000', '255', '1e10', '2^31', '4294967295', '-7', '0.1', '100', '64'])
def num(d, v):
    if d <= 0 or r.random() < .22: return c(v + v + [lit()])
    x, y = num(d - 1, v), num(d - 1, v)
    return c([
        f'({x} + {y})', f'({x} - {y})', f'({x} * {y})', f'({x} / {y})', f'({x} // {y})', f'({x} % {y})', f'(-{x})', f'cut({x} ^ 2)',
        f'(if {x} < {y} then {num(d-1, v)} else {y})', f'(if {cond(d-1, v)} then {x} elseif {cond(d-1, v)} then {y} else {lit()})',
        f'({x} :: number)', f'({x} :: any)', f'math.floor({x})', f'math.max({x}, {y})', f'math.min({x}, {y}, 3)', f'math.abs({x})', f'math.sign({x})', f'math.round({x})', f'math.clamp({x}, -5, 5)',
        f'math.lerp({x}, {y}, 0.5)', f'math.map({x}, 0, 10, 0, 1)', f'big({x}, {y})', f'bit32.{c(["band", "bor", "bxor"])}(u({x}), u({y}))', f'bit32.{c(["lshift", "rshift", "arshift", "lrotate", "rrotate"])}(u({x}), {r.randint(0, 33)})',
        f'bit32.bnot(u({x}))', f'bit32.extract(u({x}), {r.randint(0, 24)}, {r.randint(1, 8)})', f'bit32.countlz(u({x}))', f'bit32.countrz(u({x}))', f'bit32.byteswap(u({x}))', f'bit32.replace(u({x}), u({y}), {r.randint(0, 15)}, {r.randint(1, 8)})',
        f'#tostring({x})', f'#`{{{x}}}:{{{y}}}`', f'(tonumber(`{{{x}}}`) or 0)', f'string.byte(tostring({x}), 1)', f'select("#", {x}, {y})', f'(({x}) and {y} or {x})', f'add({x}, {y})', f'P.new({x}, {y}):len()', f'at(l, {x})', f'rec({x}).a', f'opt({x})', f'vary({x}, {y})'])
def text(v):
    return c(["`{%s} `" % num(1, v), "`<{a}\\{}>`", "tostring(%s)" % num(1, v), "`{`{b}`}`", 'string.format("%s", %s)' % (c(["%d", "%x", "%08x", "%5.2f", "%g", "%u", "%o", "%s", "%*", "%-6d|", "%+.3e"]), num(1, v)), 'string.format("%%x %%d", bit32.bnot(u(%s)), %s * 1e9)' % (num(1, v), num(1, v))])
def cond(d, v):
    x, y = num(d - 1, v), num(d - 1, v)
    return c([f'{x} < {y}', f'{x} <= {y}', f'{x} > {y}', f'{x} >= {y}', f'{x} == {y}', f'{x} ~= {y}', f'not ({x} < {y})', f'{x} < {y} and {y} < 9', f'{x} > {y} or {x} == 1', f'type({x}) == "number"', f'typeof({x}) == "string"'])
def block(d, v, loop, fn):
    n = r.randint(1, 4)
    v = list(v)
    for _ in range(n): stat(d, v, loop, fn)
def inside(f):
    t = tab[0]; tab[0] += '  '; f(); tab[0] = t
def stat(d, v, loop, fn):
    k = r.random()
    if k < .22:
        x = c(['p', 'q', 'z', 'continue', 'type', 'export', 'const', 'read'][:3 if r.random() < .8 else 8]) + str(r.randint(0, 9))
        word = c(['local', 'local', 'const'])
        w(f'{word} {x}{ty()} = {num(2, v)}')
        if word == 'local': v.append(x)
        else: w(f'a = cut(a + {x})')
    elif k < .5: w(f'{c([x for x in v if x not in ("i", "k", "e", "n")])} {c(["+=", "-=", "*=", "/=", "//=", "%=", "="])} {num(2, v)}')
    elif k < .56: w(f't.n {c(["+=", "-=", "*="])} {num(1, v)}' + c([' t.n = cut(t.n)', ' t["n"] %= 97 t.n = cut(t.n)']))
    elif k < .6: w('s ..= %s if #s > 60 then s = s:sub(-20) end' % text(v))
    elif k < .7 and d > 0:
        w(f'if {cond(2, v)} then'); inside(lambda: block(d - 1, v, loop, fn))
        if r.random() < .3: w(f'elseif {cond(1, v)} then'); inside(lambda: block(d - 1, v, loop, fn))
        if r.random() < .5: w('else'); inside(lambda: block(d - 1, v, loop, fn))
        w('end')
    elif k < .75 and loop: w(f'if {cond(2, v)} then {c(["continue", "continue", "break"])} end')
    elif k < .8 and d > 0:
        w(f'for i{ty(.2)} = {r.randint(-2, 2)}, {r.randint(1, 7)}{c(["", "", ", 2", ", 0.5"])} do'); inside(lambda: block(d - 1, v + ['i'], True, fn)); w('end')
    elif k < .87 and d > 0:
        w(f'for {c(["k, e", "k: number, e: number", "_, e"])} in {c(["l", "l", "ipairs(l)", "pairs(l)", "next, l", "It", "{ 1, 2, %s }" % num(1, v)])} do'); inside(lambda: block(d - 1, v + ['e'], True, fn)); w('end')
    elif k < .91 and d > 0:
        w('do'); inside(lambda: w('local n = 0')); inside(lambda: w(f'while n < {r.randint(1, 5)} do')); inside(lambda: inside(lambda: (w('n += 1'), block(d - 1, v + ['n'], True, fn)))); inside(lambda: w('end')); w('end')
    elif k < .93 and d > 0:
        w('do local n = 0 repeat'); inside(lambda: (w('n += 1'), w(f'local last = n >= {r.randint(1, 4)}'), block(d - 1, v, True, fn))); w('until last end')
    elif k < .96: w(f'if local x = {c(["opt2(%s)" % num(1, v), "l[%s]" % c(["1", "99", "i or 2" if "i" in v else "2"])])} then a = cut(a + x) else b -= 1 end')
    else: w(c([f'a, b = b, {num(1, v)}', f'l[{r.randint(1, 6)}] = cut({num(1, v)})', f'l[2] += 1', f'l[1], l[2] = l[2], l[1]', f'buffer.writef64(B, 8, {num(1, v)}) a += cut(buffer.readf64(B, 8))', f'buffer.writei{c(["8", "16", "32"])}(B, {r.randint(0, 4)}, u({num(1, v)})) b = buffer.read{c(["i8", "u8", "i16", "u16", "i32", "u32"])}(B, {r.randint(0, 4)})',
        f'local f = function<T>(x: T, ...: number): (T, number) return x, select("#", ...) end a = cut(a + select(2, f({num(1, v)}, 1, 2)))', f'local o = table.clone(t) o.n = {num(1, v)} b = cut(o.n - t.n)', f'local ok, e = pcall(function() return {c(["a + nil", "nil .. b", "l.x.y", "a < s", "#a", "a()", "t:nope()", "error({ 1 })", "error(`bad {b}`)", "table.freeze({ 1 })[1]", "(table.freeze({ n = 1 }) :: any)", "buffer.readu8(B, 99)", "string.rep()", "setmetatable(1, {})"])} end) show(ok, e)']))
print('''--!strict
type Num = number
export type Box<T> = { read v: T, [string]: any, f: (T, ...any) -> ()? }
type function Same(t) return t end
local out: { string } = {}
local lines = 0
local function cut(x: number): number if x ~= x or x > 1e9 or x < -1e9 then return 1 end return x end
local function u(x) if x ~= x or x > 1e15 or x < -1e15 then return 5 end return math.floor(x) end
local function big(x, y) return if x > y then x else y end
@native local function add<T>(x: T & number, y: number): number return x + y end
local function opt(x: number?): number return (x or 0) + 1 end
local function opt2(x: number): number? if x > 2 then return x end return nil end
local function at(l: { number }, i: number) return l[math.floor(i) % 8 + 1] or 0 end
local function rec(x) return { a = x, b = { x } } end
local function vary(...: number): number local n = 0 for _, x in { ... } do n += x end return n + select("#", ...) end
local function show(ok, e) lines += 1 if lines < 60 then print(ok, if type(e) == "table" then "table" else e) end end
local P = {} P.__index = P
type P = typeof(setmetatable({} :: { x: number, y: number }, P))
function P.new(x: number, y: number): P return setmetatable({ x = x, y = y }, P) end
function P.len(self: P): number return self.x * self.x + self.y end
P.__add = function(p, q) return P.new(p.x + q.x, p.y) end
local It = setmetatable({}, { __iter = function(self) return function(_, i: number) if i < 3 then return i + 1, i * 2 end return end, self, 0 end })
local B = buffer.create(32)''')
for f in range(3):
    print(f'local function run{f}(a{ty()}, b{ty()}, l: {{ number }}, t: {{ n: number }}, s: string){c(["", ": (number, number, string)", ": ...any"])}')
    tab[0] = '  '
    for _ in range(r.randint(2, 6)): stat(3, ['a', 'b'], False, True)
    w('return cut(a), cut(b), s')
    tab[0] = ''
    print('end')
print('''local function go(f, m, x, y)
  local l, t, s = { 1, 2, 3, 4.5, 5 }, { n = 1 }, ""
  for i = 1, m do
    local ok, a, b2, s2 = pcall(f, x, y, l, t, s)
    if not ok then show(ok, a) x = i continue end
    x, y, s = b2, a, s2
    if i % 40 == 0 then print(i, a, b2, s2, t.n, l[1], #l) end
  end
end''')
for f in range(3): print(f'go(run{f}, 200, {lit()}, {lit()}) go(run{f}, 80, {lit()}, {lit()})')
