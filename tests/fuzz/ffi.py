"""A random LuaJIT program that works on C data in loops: python3 ffi.py SEED"""
import random, sys
R = random.Random(int(sys.argv[1]))
pick, chance = R.choice, lambda p: R.random() < p
INTS = ['int8_t', 'uint8_t', 'int16_t', 'uint16_t', 'int32_t', 'uint32_t']
WIDE = ['int64_t', 'uint64_t']
FLOATS = ['float', 'double']
out = []
p = out.append
fields = [(f'f{i}', pick(INTS + WIDE + FLOATS + ['double', 'int32_t'])) for i in range(R.randint(2, 7))]
kinds = [pick(INTS + WIDE + FLOATS) for _ in range(3)]
p('local ffi = require "ffi"')
p('ffi.cdef [[ int abs(int); double fmax(double, double); double sin(double); size_t strlen(const char *); int toupper(int);')
p('  double ldexp(double, int); void *memset(void *, int, size_t); float fabsf(float); long labs(long);')
p('  typedef struct { %s } S; typedef struct { S in; S *to; int n[4]; } T; ]]' % ' '.join(f'{t} {n};' for n, t in fields))
p('local C, S = ffi.C, ffi.typeof "S"')
p('local V V = ffi.metatype("struct { double x; int y; }", { __add = function(a, b) return V(a.x + b.x, a.y + b.y) end,')
p('  __eq = function(a, b) return ffi.istype(V, a) and ffi.istype(V, b) and a.x == b.x end, __lt = function(a, b) return a.y < b.y end,')
p('  __index = { sum = function(s, k) return s.x + s.y * k end } })')
p('local s, t, str = S(), ffi.new("T"), ffi.new("char[16]", "hello") t.to = s')
p('local sa = ffi.new("S[8]")')
p('local B = ffi.metatype("struct { int n; bool f[32]; }", { __index = function(s, i) if i > s.n then return nil end return s.f[i] end })')
p(f'local b = B() b.n = {R.randint(3, 31)} for i = 0, 31 do b.f[i] = i % {R.randint(2, 5)} == 0 end')
for i, k in enumerate(kinds): p(f'local a{i} = ffi.new("{k}[16]") for i = 0, 15 do a{i}[i] = i * {R.randint(1, 7)} end local p{i} = a{i} + 0')
p('ffi.fill(str, 16) ffi.copy(str, "hello")')
p('local n, m, w, u, v = 1, 2.5, 3LL, 4ULL, V(1, 2)')
small = lambda: f'({num()}) % {pick([7, 16, 100, 127])}'
def is_wide(t): return t in WIDE
def index(): return pick(['i % 16', 'n % 16', str(R.randint(0, 15)), '(i * 3) % 16', 'i - i % 8 - i + 8'])
def num(d=0):
    c = [lambda: 'i', lambda: 'n', lambda: 'm', lambda: str(R.randint(-9, 9)), lambda: f't.n[{pick(["i % 4", "1"])}]', lambda: pick(['v.x', 'v.y', 'v:sum(2)'])]
    for n, t in fields:
        if not is_wide(t): c += [lambda n=n: f's.{n}', lambda n=n: f't.to.{n}', lambda n=n: f't["in"].{n}']
    for j, k in enumerate(kinds):
        if not is_wide(k): c += [lambda j=j: f'{pick("ap")}{j}[{index()}]'] * 2
    c += [lambda: f'tonumber({wide(2)}) % 1000', lambda: f'S({", ".join("i" for _ in range(R.randint(1, len(fields))))}).{pick([n for n, t in fields if not is_wide(t)] or ["to"])}' if any(not is_wide(t) for _, t in fields) else 'i']
    if d < 2: c += [lambda: f'({num(d+1)} {pick("+-*")} {num(d+1)}) % 1000'] * 3 + [
        lambda: f'C.abs({num(d+1)} % 1000)', lambda: f'C.fmax({num(d+1)}, {num(d+1)})', lambda: f'C.toupper({num(d+1)} % 128)', lambda: f'C.fabsf({num(d+1)} % 64)',
        lambda: f'C.ldexp({num(d+1)} % 100, {R.randint(-2, 3)})', lambda: 'C.sin(i)', lambda: 'tonumber(C.strlen(str))', lambda: f'tonumber(C.labs({num(d+1)} % 1000))']
    return pick(c)()
def wide(d=0):
    c = [lambda: 'w', lambda: 'u', lambda: f'{R.randint(1, 99)}LL', lambda: f'ffi.new("int64_t", i)', lambda: 'ffi.cast("int64_t", i)']
    for n, t in fields:
        if is_wide(t): c += [lambda n=n: f's.{n}'] * 2
    for j, k in enumerate(kinds):
        if is_wide(k): c += [lambda j=j: f'a{j}[{index()}]'] * 2
    c += [lambda: f'ffi.new("{pick(INTS)}", i)', lambda: f'T{R.randrange(6)}(i * {R.randint(-99999, 99999)})']
    if d < 2: c += [lambda: f'bit.{pick(["bxor", "band", "bor"])}({wide(d+1)}, {pick(["i", "n", "-7", "2^40"])}, {wide(d+1)})', lambda: f'bit.{pick(["rol", "ror", "lshift", "rshift", "arshift"])}(bit.bxor({wide(d+1)}, 1LL), {pick([str(R.randint(0, 70)), "i", "n % 64 - n % 1"])})',
        lambda: f'bit.bswap(bit.bnot(bit.bor({wide(d+1)}, 1LL)))', lambda: f'T{R.randrange(6)}({wide(d+1)}) + 1LL', lambda: f'int64(T{R.randrange(6)}({num(d+1)}))']
    if d < 2: c += [lambda: f'({wide(d+1)} {pick("+-*")} {pick([wide, lambda _: "i"])(d+1)})'] * 4 + [lambda: f'bit.{pick(["band", "bor", "bxor"])}({wide(d+1)}, 255LL)', lambda: f'bit.{pick(["lshift", "rshift", "arshift", "rol"])}({wide(d+1)}, {R.randint(0, 9)})', lambda: f'({wide(d+1)} / {R.randint(1, 9)})']
    return pick(c)()
def cond():
    return pick([lambda: f'{num()} {pick(["<", "<=", ">", "==", "~="])} {num()}', lambda: f'{wide(1)} {pick(["<", "<=", "==", "~="])} {wide(1)}', lambda: f'w {pick(["<", "==", ">"])} {R.randint(0, 99)}',
        lambda: 'v == V(i, 1)', lambda: 'v < V(1, i)', lambda: f'p0 + {R.randint(0, 3)} == a0 + i % 4', lambda: 't.to == nil', lambda: 'ffi.istype("S", s)', lambda: f'b.f[{index()}]', lambda: f'b[{pick(["i % 40", "n % 32", "3", "i % 7"])}]', lambda: f'b[i % {R.randint(2, 40)}] == false'])()
def stmt(d=0):
    f, t = pick(fields)
    j = R.randrange(3)
    c = [lambda: f'n = {small()} n = n - n % 1', lambda: f'm = {num()}', lambda: f'w = {wide()}', lambda: f'u = u + {wide()}', lambda: f'v = v + V({num()}, {small()})', lambda: 'v = V(i, 2)',
        lambda: f'{pick(["s", "t.to", "t["+chr(34)+"in"+chr(34)+"]"])}.{f} = {wide(1) if is_wide(t) else small()}', lambda: f'a{j}[{index()}] = {wide(1) if is_wide(kinds[j]) else small()}',
        lambda: f'p{j}[{index()}] = {small()}', lambda: f't.n[i % 4] = {small()}', lambda: f'local q = p{j} + {pick(["i % 8", "3"])} m = m + (tonumber(q[1]) % 50)',
        lambda: f'local q = S({small()}) q.{f} = {wide(1) if is_wide(t) else small()} m = m + tonumber(q.{f}) % 9' + (' last = q' if chance(.3) else ''), lambda: 'C.memset(str, 65 + i % 9, 7)',
        lambda: 'local q = ffi.cast("uint8_t *", str) n = q[i % 5]', lambda: f'b.f[{index()}] = {pick(["i % 3 == 0", "false", "true", "n > 3"])}', lambda: f'local x = b[i % {R.randint(2, 40)}] m = m + (x and 1 or x == false and 2 or 3)']
    # Whole structs, which are copied byte for byte.
    e = lambda: f'sa[{pick(["i % 8", "(i * 3) % 8", "2"])}]'
    c += [lambda: f'{e()} = {pick([e(), e(), "s", "t[" + chr(34) + "in" + chr(34) + "]", "S(i % 7)"])}', lambda: f'local q = {e()} {e()} = q', lambda: f'{e()}.{f} = {wide(1) if is_wide(t) else small()}',
        lambda: f't["in"] = {e()}', lambda: f'm = m + tonumber({e()}.{f}) % 11']
    cdata = lambda: pick([f'a{j} + i % 4', f'p{j} + {pick(["i % 4", "3"])}'])
    c += [lambda: f'ffi.copy(a{j} + {pick(["i % 8", "0"])}, {cdata()}, {pick(["4", "i % 5", "8"])})', lambda: f'ffi.copy(p{j}, {pick([chr(34)+"abcdefgh"+chr(34), "str"])}, {pick(["4", "i % 5", "6"])})',
        lambda: f'if {cdata()} {pick(["==", "~="])} {pick([cdata(), "nil", f"a{j}", f"p{j}"])} then n = n + 1 end', lambda: f'ffi.copy(str, p{j} + i % 2, i % 8)']
    # Distances and order of pointers, sums with 64-bit numbers and the other way round.
    near = lambda: pick([f'a{j} + i % 4', f'p{j} + {pick(["i % 4", "3", "2LL", "ffi.new(" + chr(34) + "uint64_t" + chr(34) + ", i % 5)"])}', f'{pick(["i % 3", "1"])} + p{j}', f'p{j} - {pick(["i % 2", "1"])}',
        f'ffi.cast("const {kinds[j]} *", p{j}) + {pick(["i % 6", "1"])}'])
    c += [lambda: f'n = n + ({near()} - ({near()}))', lambda: f'if {near()} {pick(["<", "<=", ">", ">="])} {near()} then n = n + 1 end',
        lambda: f'do local q, e = p{j} + i % 3, a{j} + {R.randint(3, 16)} while q < e do m = m + tonumber(q[0]) % 7 q = q + {R.randint(1, 3)} end n = n + (e - q) end']
    # C data that is there on both ways after a condition, goes round, or is kept where the loop's own code does not have it.
    some = lambda: pick([near(), f'sa[{index()} % 8]', wide(1), f'ffi.new("int64_t", {pick(["i", "n"])})', 'v', 't.to', f'sa + i % 7'])
    if d < 2: c += [lambda: f'local z = {some()} if {cond()} then {stmt(d+1)} {pick(["", "n = n + 1", "kept = z"])} else {stmt(d+1)} end {pick(["kept = z", "keep[i % 5 + 1] = z", "kept = z", "m = m + (rawequal(z, kept) and 1 or 0)", ""])}',
        lambda: f'if {cond()} then g = g + {pick(["1", "i % 3"])} {pick(["", "w = w + 1"])} else {pick(["g = " + chr(97) + "1 + 0", "g = g - 1", stmt(d+1)])} end if g - a1 > 12 or g < a1 then g = a1 + 0 end m = m + tonumber(g[0]) % 5',
        lambda: f'local z = keep[{pick(["i % 5 + 1", "2"])}] if z ~= nil and {cond()} then kept = z end n = n + (rawequal(z, kept) and 1 or 2)',
        lambda: f'local z = {some()} keep[1], keep[2] = z, z if {cond()} then n = n + (rawequal(keep[1], keep[2]) and 3 or 0) end',
        lambda: f'local z = way({cond()}, {some()}, {some()}) {pick(["kept = z", "kept = z", "keep[3] = z"])}'] * 2
    # Small functions that see C data of several types.
    c += [lambda: f'm = m + (tonumber(get({pick([f"a{j}", f"p{j}", "t.n"])}, ({index()}) % 4)) or 0) % 7', lambda: f'm = m + (tonumber(get({pick(["s", "t.to", "sa[i % 8]", "last or s"])}, "{f}")) or 0) % 7',
        lambda: f'set({pick([f"a{j}", f"p{j}"])}, {index()}, {small()})', lambda: f'set({pick(["s", "sa[n % 8]"])}, "{f}", {wide(1) if is_wide(t) else small()})',
        lambda: f'local z = add({pick([near(), wide(1), "i"])}, {pick(["i % 3", "2", "1LL"])}) {pick(["kept = z", "keep[2] = z", "m = m + (tonumber(z) or 0) % 5"])}',
        lambda: f'move(sa, {pick(["i % 8", "n % 8"])}, sa, {pick(["i % 3", "2"])})', lambda: f'local z = keys[{pick(["nil", "s", "kept", "i % 3", "i % 2 == 0"])}] m = m + (z or 1)']
    # Strings as C pointers, strings made of memory, and constants of a struct.
    text = lambda: pick(['"abcdef"', '("text " .. i)', 'texts[i % 5 + 1]', '("ab"):rep(i % 9 + 1)', 'texts[2]'])
    c += [lambda: f'local z = {text()} m = m + {pick(["cc(z)[i % 3]", "(cc(z) - 1)[#z]", "uc(z)[1]", "byte1(cc, z)", "byte1(i % 7 == 0 and uc or cc, z)", "ffi.cast(cc, z)[0]"])} % 11',
        lambda: f'local z = {text()} ffi.copy(str, z, {pick(["#z % 8", "2", "math.min(#z + 1, 8)"])}) str[7] = 0',
        lambda: f'texts[i % 5 + 1] = {pick(["ffi.string(str, i % 5) .. " + chr(34) + "xyz" + chr(34), "ffi.string(str + 1, 3)", "back(str, i % 6 + 2)", "back(cc(texts[1]), 3)"])}',
        lambda: f'n = n + {pick(["K.A", "K.B", "K.A * K.f", "const(K)", "const(i % 9 == 0 and other or K)"])}']
    if d < 2: c += [lambda: f'if {cond()} then {stmt(d+1)} else {stmt(d+1)} end'] * 3
    return pick(c)()
p('local int64 = ffi.typeof "int64_t" local T0, T1, T2, T3, T4, T5 = ffi.typeof "int8_t", ffi.typeof "uint8_t", ffi.typeof "int16_t", ffi.typeof "uint16_t", ffi.typeof "int32_t", ffi.typeof "uint32_t"')
p('ffi.cdef [[ struct K { static const int A = 3; static const int B = -2; int f; }; ]] local K, other = ffi.new("struct K", 4), { A = 1, B = 2, f = 3 }')
p('local cc, uc, texts = ffi.typeof "const unsigned char *", ffi.typeof "const char *", { "one", "three", "seven", "eleven", "a longer text than those" }')
p('local function byte1(f, z) return f(z)[0] end local function back(q, k) return ffi.string(q, k) end local function const(q) return q.A + q.B + q.f end')
p('local last, kept local keep, g = {}, a1 + 0')
p('local function get(x, k) return x[k] end local function set(x, k, y) x[k] = y end local function add(x, y) return x + y end local function move(x, i, y, k) x[i] = y[k] end')
p('local keys = { [s] = 5, [true] = 6, [2] = 7 }')
p('local function way(x, y, z) if x then return y end return z end')
p('local function show(...) local r = {...} for i = 1, select("#", ...) do local x = r[i] if tostring(x):find "^cdata<%w+ ?%w*>" and tonumber(x) then x = tonumber(x) end if type(x) == "number" then x = ("%.10g"):format(x) if x:find "nan" then x = "nan" end end io.write(tostring(x), " ") end print() end')
p('local function state() show(n, m, w, u, v.x, v.y, ffi.string(str)) show(unpack(texts))')
p('  show(%s)' % ', '.join(f's.{n}, t["in"].{n}' for n, _ in fields))
p('  if last then show(%s) end' % ', '.join(f'last.{n}' for n, _ in fields))
p('  for i = 0, 3 do local z = keep[i] or kept or 0 show(type(z), type(z) == "cdata" and tostring(ffi.typeof(z)):gsub("struct %d+", "struct"), type(z) == "cdata" and tonumber(z)) end show(tostring(g - a1))')
p('  for i = 0, 7 do show(%s) end' % ', '.join(f'sa[i].{n}' for n, _ in fields))
p('  for i = 0, 15 do show(a0[i], a1[i], a2[i], t.n[i % 4], b.f[i], b[i + 8]) end end')
for _ in range(3):
    body = ' '.join(stmt() for _ in range(R.randint(1, 5)))
    # Without a loop only functions are compiled.
    if chance(.4): p(f'local function f(i) {body} end local function go(i, k) if i <= k then f(i) return go(i + 1, k) end end go(1, 60) go(1, {R.randint(100, 400)}) state()')
    elif chance(.5): p(f'local function f(k) for i = 1, k do {body} end end f(60) f({R.randint(100, 400)}) state()')
    else: p(f'for i = 1, {R.randint(150, 500)} do {body} end state()')
print('\n'.join(out))
