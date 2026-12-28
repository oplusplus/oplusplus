# Doubles are only read as such: LuaJIT takes some other bits, read as a double, for a value that is no number.
# All reads stay inside: 420 bytes are enough for place 48 of the widest type.
# Loops over C arrays with places next to each other, two names for the same memory and different types.
import random, sys
R = random.Random(int(sys.argv[1])); p = print; pick = R.choice
types = ['double', 'double', 'double', 'int64_t', 'int32_t', 'float', 'int16_t', 'uint8_t']
p('local ffi = require "ffi"')
names = []; doubles = []
for i in range(R.randint(1, 3)):
    t = pick(types); names.append(f'a{i}'); doubles += [f'a{i}'] if t == 'double' else []
    p(f'local a{i} = ffi.new("{t}[420]") for i = 0, 419 do a{i}[i] = i * {R.randint(1, 9)} % 13 end')
for i in range(R.randint(0, 2)):
    a = pick(names); names.append(f'p{i}'); t = 'double' if a in doubles else pick(types[3:]); doubles += [f'p{i}'] if a in doubles else []
    p(f'local p{i} = ffi.cast("{t} *", {a}) + {R.randint(0, 3)}')
def index(v): return pick([v, v, f'{v} + 1', f'{v} - 1', f'{v} + 2', f'{v} - 2', f'{v} + d', 'k', 'k + 1', str(R.randint(4, 9))])
def val(d=0):
    c = R.random()
    if c < .6 or d > 2: return f'tonumber({pick(names)}[{index("i")}])'
    if c < .7: return pick(['i', 'x', str(R.randint(1, 5))])
    return f'({val(d + 1)} {pick("+-")} {val(d + 1)})'
def stmt():
    c = R.random()
    if c < .62: return f'{pick(names)}[{index("i")}] = {val()} % 100'
    if c < .8: return f'x = (x + {val()}) % 1000'
    if c < .88: return f'if {val()} > {R.randint(0, 60)} then {pick(names)}[{index("i")}] = i else x = x + 1 end'
    if c < .94: return f'k = {pick(["i", "k % 20 + 5", "i - 1", "12"])}'
    return f'ffi.fill({pick(names)} + i, {R.randint(1, 9)})'
for f in range(R.randint(1, 3)):
    p(f'local function f{f}(d, n) local x, k = 0, 6')
    lo, hi, st = (4, 'n', pick([1, 1, 2])) if R.random() < .7 else ('n', 4, pick([-1, -2]))
    p(f'  for i = {lo}, {hi}, {st} do ' + ' '.join(stmt() for _ in range(R.randint(1, 5))) + ' end return x end')
    p(f'for r = 1, {R.randint(2, 6)} do print(("%.10g"):format(f{f}({R.randint(1, 4)}, {R.randint(12, 36)}))) end')
for a in names:
    if a[0] == 'a': p(f'for i = 0, 130 do local z = tonumber({a}[i]) io.write(z ~= z and "nan" or ("%.10g"):format(z), " ") end print()')
