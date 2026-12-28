"""abi.py SEED DIR [COUNT]: writes DIR/abi.c, a library of random C functions, and DIR/abi.lua, which calls them through the FFI.
The functions check what they get, and the program what comes back: numbers, structs, variable arguments and callbacks."""
import random, sys
seed, out, count = int(sys.argv[1]), sys.argv[2], int(sys.argv[3]) if len(sys.argv) > 3 else 150
R = random.Random(seed)
INTS = {"signed char": 8, "unsigned char": 8, "short": 16, "unsigned short": 16, "int": 32, "unsigned int": 32, "long long": 64, "unsigned long long": 64}
def value(t):
    if t == "float": return R.randint(-4000, 4000) / 8
    if t == "double": return R.randint(-10**9, 10**9) / 16
    if t == "bool": return R.random() < .5
    n = INTS[t]
    return R.getrandbits(n) if t[0] == "u" else R.getrandbits(n) - (1 << n - 1)
def scalar(): return R.choice(list(INTS) + ["float", "double"] * 3 + ["bool"])
structs = []
def struct():
    """Its name; `structs` has the fields: name, type or struct, and length of an array or 0."""
    kind, fields = R.random(), []
    if kind < .45:
        t = R.choice(["float", "double"])
        fields = [("f%d" % i, t, R.choice([0, 0, 0, 2])) for i in range(R.randint(1, 4))]
    else: fields = [("f%d" % i, scalar(), R.choice([0, 0, 0, 0, 1, 3])) for i in range(R.choice([1, 1, 2, 2, 2, 3, 4, 7]))]
    if structs and R.random() < .25: fields.insert(R.randint(0, len(fields)), ("g", R.randrange(len(structs)), 0))
    structs.append(fields)
    return len(structs) - 1
for _ in range(30): struct()
def tname(t): return "S%d" % t if isinstance(t, int) else t
def make(t): return value(t) if not isinstance(t, int) else [[make(u) for _ in range(n)] if n else make(u) for _, u, n in structs[t]]
def cnum(t, v):
    if t == "bool": return str(int(v))
    if t in INTS: return "(%s)%dULL" % (t, v & (1 << 64) - 1)
    return "%r%s" % (v, "f" if t == "float" else "")
def lnum(t, v):
    if t == "bool": return str(v).lower()
    if t in ("long long", "unsigned long long"): return "ffi.cast('%s', 0x%xULL)" % (t, v & (1 << 64) - 1)
    return repr(v)
def leaves(t, v, at):
    if not isinstance(t, int): yield t, v, at; return
    for (name, u, n), x in zip(structs[t], v):
        for i in range(n or 1): yield from leaves(u, x[i] if n else x, at + "." + name + ("[%d]" % i if n else ""))
def lit(t, v): # a table for `ffi.new`
    if not isinstance(t, int): return lnum(t, v)
    return "{" + ", ".join("{" + ", ".join(lit(u, y) for y in x) + "}" if n else lit(u, x) for (_, u, n), x in zip(structs[t], v)) + "}"
def larg(t, v): return "ffi.new('S%d', %s)" % (t, lit(t, v)) if isinstance(t, int) else lnum(t, v)
decl, c, lua = [], [], []
for i, fields in enumerate(structs):
    decl.append("typedef struct { %s } S%d;" % (" ".join("%s %s%s;" % (tname(t), n, "[%d]" % k if k else "") for n, t, k in fields), i))
def kind(): return R.randrange(len(structs)) if R.random() < .35 else scalar()
def check_lua(i, t, v, at): return ["same(%s, %s, %d)" % (a, lnum(u, x), i) for u, x, a in leaves(t, v, at)]
for i in range(count):
    how = R.random()
    back = kind() if R.random() < .8 else "double"
    r = make(back)
    result = lambda: ["%s r;" % tname(back)] + ["%s = %s;" % (a, cnum(u, x)) for u, x, a in leaves(back, r, "r")] + ["return r;"]
    if how < .65:
        args = [kind() for _ in range(R.choice([0, 1, 2, 3, 4, 6, 9, 12, 18]))]
        vs = [make(t) for t in args]
        d = "%s f%d(%s)" % (tname(back), i, ", ".join("%s a%d" % (tname(t), k) for k, t in enumerate(args)) or "void")
        c.append("EXPORT %s { %s %s }" % (d, " ".join("if (!(%s == %s)) bad = %d;" % (a, cnum(u, x), i * 100 + k + 1) for k, (t, v) in enumerate(zip(args, vs)) for u, x, a in leaves(t, v, "a%d" % k)), " ".join(result())))
        decl.append(d + ";")
        lua.append("do local r = L.f%d(%s) fine(%d) %s end" % (i, ", ".join(larg(t, v) for t, v in zip(args, vs)), i, " ".join(check_lua(i, back, r, "r"))))
    elif how < .8:
        fixed = [R.choice(["int", "double", "long long"]) for _ in range(R.randint(1, 3))]
        rest = [R.choice(["int", "double", "long long", "unsigned int"]) for _ in range(R.randint(0, 14))]
        vs, ws = [make(t) for t in fixed], [make(t) for t in rest]
        d = "%s f%d(%s, ...)" % (tname(back), i, ", ".join("%s a%d" % (t, k) for k, t in enumerate(fixed)))
        c.append("EXPORT %s { va_list l; va_start(l, a%d); %s %s va_end(l); %s }" % (d, len(fixed) - 1,
            " ".join("if (!(a%d == %s)) bad = %d;" % (k, cnum(t, v), i * 100 + k + 1) for k, (t, v) in enumerate(zip(fixed, vs))),
            " ".join("if (!(va_arg(l, %s) == %s)) bad = %d;" % (t, cnum(t, v), i * 100 + k + 50) for k, (t, v) in enumerate(zip(rest, ws))), " ".join(result())))
        decl.append(d + ";")
        lua.append("do local r = L.f%d(%s) fine(%d) %s end" % (i, ", ".join([lnum(t, v) for t, v in zip(fixed, vs)] + [lnum(t, v) if t == "double" else "ffi.new('%s', %s)" % (t, lnum(t, v)) for t, v in zip(rest, ws)]), i, " ".join(check_lua(i, back, r, "r"))))
    else:
        back = scalar(); r = make(back)
        args = [scalar() for _ in range(R.choice([0, 1, 3, 7, 10, 14, 20]))]
        vs = [make(t) for t in args]
        d = "void f%d(%s (*g)(%s))" % (i, back, ", ".join(args) or "void")
        c.append("EXPORT %s { if (!(g(%s) == %s)) bad = %d; }" % (d, ", ".join(cnum(t, v) for t, v in zip(args, vs)), cnum(back, r), i * 100 + 99))
        decl.append(d + ";")
        names = ["a%d" % k for k in range(len(args))]
        lua.append("do local g = ffi.cast('%s (*)(%s)', function(%s) %s return %s end) L.f%d(g) g:free() fine(%d) end" % (back, ", ".join(args) or "void", ", ".join(names),
            " ".join("same(%s, %s, %d)" % (n, lnum(t, v), i * 100 + k) for k, (n, t, v) in enumerate(zip(names, args, vs))), lnum(back, r), i, i))
with open(out + "/abi.c", "w", newline="\n") as f:
    f.write('#include <stdarg.h>\n#include <stdbool.h>\n#ifdef _WIN32\n#define EXPORT __declspec(dllexport)\n#else\n#define EXPORT\n#endif\nEXPORT int bad;\n')
    f.write("\n".join(decl[:len(structs)]) + "\n" + "\n".join(c) + "\nEXPORT int take_bad(void) { int b = bad; bad = 0; return b; }\n")
with open(out + "/abi.lua", "w", newline="\n") as f:
    f.write("-- from tests/abi.py %d\nlocal ffi = require 'ffi'\nffi.cdef [[\n%s\nint take_bad(void);\n]]\nlocal L, wrong = ffi.load(arg[1]), 0\n" % (seed, "\n".join(decl)))
    f.write("local function fine(i) local b = L.take_bad() if b ~= 0 then wrong = wrong + 1 print('C got something else in f' .. i, b) end end\n")
    f.write("local function same(a, b, i) if a ~= b then wrong = wrong + 1 print('Lua got something else', i, a, b) end end\n")
    f.write("for round = 1, 3 do\n" + "\n".join(";(function() %s end)()" % x for x in lua) + "\nend\nif wrong > 0 then os.exit(1) end print('C calls are right')\n")
