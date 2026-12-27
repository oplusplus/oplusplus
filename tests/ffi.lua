-- LuaJIT's ffi: the expected output, tests/ffi.txt, is LuaJIT's own.
local ffi = require "ffi"
local bit = require "bit"
local C = ffi.C
io.stdout:setvbuf("no")
local function p(...) -- without addresses
  local t = { ... }
  for i = 1, select("#", ...) do t[i] = tostring(t[i]):gsub(": 0x%x+$", ": ADDR"):gsub("(%a+) %d+([>'])", "%1 N%2"):gsub("^%S+: undefined", "undefined") end
  print(table.concat(t, " "))
end
local function e(f, ...)
  local r = { pcall(f, ...) }
  if r[1] then p("no error", unpack(r, 2)) else p((tostring(r[2]):gsub("^[^ ]-:%d+: ", ""):gsub("(argument #%d+) to '[^']*'", "%1"))) end
end

print "-- 64-bit numbers"
p(1LL, -1LL, 1ULL, -1ULL, 0x7fffffffffffffffLL, 0xffffffffffffffffULL, 0b101LL, 1i, -2.5i, 0x10i)
p(5LL / 2, -5LL / 2, 5LL % -3, -5LL % 3, 5ULL / 2, -5LL / 2ULL, 7LL / 0, 7LL % 0, -0x7fffffffffffffffLL - 1)
p((-0x7fffffffffffffffLL - 1) / -1, (-0x7fffffffffffffffLL - 1) % -1, 2LL ^ 62, 2LL ^ 64, 2LL ^ -1, 1LL ^ -5, (-1LL) ^ -3, 0LL ^ -1)
p(1LL + 1.9, 1.9 + 1LL, 1LL + -1.9, 3LL - 5ULL, 3 * 4LL, -(5LL), -5ULL)
p(1LL < 2, 2 < 1LL, 1LL <= 1, -1LL < 1ULL, -1LL < 1, 1LL > 0.5, 1LL == 1, 1LL == 1.5, 1 == 1LL, 1LL ~= 2LL, 1LL == 1ULL)
p(1LL == "1", 1LL == nil, 1LL == {}, 1LL == true, nil == 0LL)
p(tonumber(5LL), tonumber(2ULL ^ 63), tonumber(-1ULL), tonumber("12LL"), tonumber(12.5i), type(tonumber(5LL)))
p(string.format("%d %x %i %u %s %5d|", 5LL, 255ULL, -3LL, 7ULL, 9LL, 3LL), string.format("%x", -1LL), string.format("%d", 0x7fffffffffffffffLL))
do local x = 0LL for i = 1, 200 do x = x + i * i end p(x) end
do local x = 1ULL for i = 1, 200 do x = x * 6364136223846793005ULL + 1ULL end p(x) end
do local x, n = 10LL, 0 while x > 0 do x = x - 1 n = n + 1 end p(n) end
do local n = 0 for i = 1, 200 do if i == 100LL then n = n + 1 end if 7LL == 7 then n = n + 1 end end p(n) end
e(function() return 1LL + "x" end) e(function() return 1LL + {} end) e(function() return 1LL < "2" end) e(function() return #1LL end)
e(function() return 1LL .. "" end) e(function() return (1LL)() end) e(function() return (1LL).x end) e(function() local x = 1LL x.y = 1 end)
for _, s in ipairs { "1LLx", "1.5LL", "1e3LL", "08LL", "0xLL", "1UL", "1LLL", "1ii", "12ull", "0XFFuLl", "1.5e2i", "18446744073709551616ULL" } do
  local f, m = loadstring("return " .. s, "=s") p(s, f and f() or m)
end

print "-- bit"
p(bit.band(0xffffffffffLL, 0xf0f0f0f0f0ULL), bit.bor(1LL, 2), bit.bxor(-1LL, 1), bit.bnot(0LL), bit.bswap(0x0102030405060708LL), bit.tobit(0xffffffffffLL))
p(bit.lshift(1LL, 40), bit.rshift(-1LL, 60), bit.arshift(-16LL, 2), bit.rol(1ULL, 63), bit.ror(1ULL, 1), bit.lshift(1, 33LL), bit.lshift(1LL, 64), bit.band(1, 3LL), bit.band(-1, 0xffffffffffffffffULL))
p(bit.tohex(255LL), bit.tohex(-1LL, 4), bit.tohex(0xabcLL, -8), bit.tohex(1, 4LL), bit.tohex(-1LL, 20))

print "-- types"
for _, s in ipairs { "int", "unsigned", "long", "long long", "unsigned long long int", "short int", "signed char", "char", "unsigned char", "_Bool", "bool", "float", "double", "long double",
  "int8_t", "uint8_t", "int16_t", "uint16_t", "int32_t", "uint32_t", "int64_t", "uint64_t", "size_t", "intptr_t", "uintptr_t", "ptrdiff_t", "wchar_t", "void *", "const char *", "char *const", "volatile int *",
  "int[10]", "int[3][4]", "int *[5]", "int (*)[5]", "int (*)(void)", "int (*(*)(int))(char)", "double _Complex", "complex", "complex float", "int (&)[3]", "int &", "const int", "const int[4]", "int[?]",
  "struct { int a; char b; }", "union { int a; char b[7]; }", "struct { char a; double b; }", "struct { char a; short b; char c; }", "enum { XA, XB }", "int __attribute__((aligned(16)))", "int __attribute__((vector_size(16)))",
  "float __attribute__((vector_size(32)))", "struct { char a; int b; } __attribute__((packed))", "int __attribute__((mode(DI)))", "struct { int a:3; int b:5; unsigned c:20; int d:10; }", "struct { long long a:40; char b; }",
  "char[sizeof(int) * 2 + 1]", "char[(3 > 2) ? 5 : 6]", "char[~0 & 7]", "char[1 << 4 | 1]", "char['a']", "char[__alignof__(double)]", "char[10 % 4 - 1]", "char[!0]", "int unsigned", "__int64", "__int16", "va_list" } do
  local ok, t = pcall(ffi.typeof, s)
  if ok then p(s, "->", (tostring(t):gsub("(%a+) %d+", "%1 N")), s == "int[?]" and "" or ffi.sizeof(t) or "nil", ffi.alignof(t)) else p(s, "->", (t:gsub("^[^ ]-:%d+: ", ""))) end
end
p(ffi.typeof("int") == ffi.typeof("int"), ffi.typeof("int") == ffi.typeof("long"), ffi.istype("int", 1), ffi.istype("int64_t", 1LL), ffi.istype("uint64_t", 1LL), ffi.istype("long", 1LL))
p(ffi.sizeof("int[?]", 5), ffi.sizeof(ffi.typeof("double[?]"), 3), ffi.sizeof("void"), ffi.sizeof("int[]"))
for _, s in ipairs { "", "foo", "int int", "int x", "int[", "int[-1]", "int (", "struct", "struct nope", "int * *x y", "unsigned float", "int[2](void)", "1", "int[1/0]", "static int", "int [x]", "int[0x7fffffff]", "\"", "int\n[", "void[2]", "int $" } do e(ffi.typeof, s) end
e(ffi.typeof) e(ffi.typeof, 1) e(ffi.typeof, {}) e(ffi.typeof, "$ *", 1) e(ffi.typeof, "$ *") e(ffi.typeof, "int", 1)

print "-- cdef"
ffi.cdef [[
typedef struct point { int x, y; } point;
typedef struct { point a; point b[2]; double w; } box;
struct node { struct node *next; int v; };
typedef union { int i; float f; uint8_t b[4]; } mix;
typedef struct { int tag; union { int i; double d; }; struct { short lo, hi; }; } anon;
typedef struct { unsigned a:1; int b:3; unsigned :4; unsigned c:8; bool d:1; } bits;
typedef struct { int n; double v[?]; } vls;
enum color { RED, GREEN = 5, BLUE, NEG = -2 };
typedef enum { ONE = 1, TWO } num_t;
struct k { static const int ANSWER = 42; enum { IN = 7 }; int x; };
static const int MAGIC = 0x1234;
#pragma pack(push, 1)
typedef struct { char a; int b; } tight;
#pragma pack(pop)
typedef struct { char a; int b; } loose; /* comment */ // another
int abs(int); double pow(double x, double y); int toupper(int c);
size_t strlen(const char *s); char *strcpy(char *to, const char *from); int strcmp(const char *, const char *);
int snprintf(char *buf, size_t n, const char *fmt, ...);
void qsort(void *base, size_t n, size_t size, int (*cmp)(const void *, const void *));
char *getenv(const char *); long strtol(const char *, char **, int); unsigned long long strtoull(const char *, char **, int);
int my_puts(const char *) __asm__("puts"); float sqrtf(float); double ldexp(double, int); int atoi(const char *);
typedef struct { int quot, rem; } div_t; div_t div(int, int);
typedef struct { long quot, rem; } ldiv_t; ldiv_t ldiv(long, long);
void *memchr(const void *, int, size_t); int missing_function(int);
double cabs(double _Complex); double _Complex conj(double _Complex);
extern char **environ; void *malloc(size_t); void free(void *); int close(int fd);
]]
p(ffi.sizeof("box"), ffi.sizeof("mix"), ffi.sizeof("anon"), ffi.sizeof("bits"), ffi.sizeof("tight"), ffi.sizeof("loose"), ffi.sizeof("struct node"), ffi.sizeof("vls", 3), ffi.sizeof("div_t"))
p(ffi.offsetof("box", "w"), ffi.offsetof("anon", "hi"), ffi.offsetof("bits", "c"), ffi.offsetof("bits", "b"), ffi.offsetof("box", "no"), ffi.offsetof("vls", "v"))
p(ffi.typeof("point"), ffi.typeof("struct node *"), ffi.typeof("enum color"), ffi.typeof("struct k").ANSWER, ffi.typeof("struct k").IN, C.MAGIC, C.RED, C.BLUE, C.NEG, C.TWO)
for _, s in ipairs { "int", "int x", "typedef struct { int a; int a; } dup;", "struct point { int z; };", "enum { RED };", "foo bar;", "int f(;", "struct { int x[2] };", "typedef int[5] a;", "int x:3;", "struct s1 { void v; };",
  "struct s2 { struct s2 x; };", "int a\nint b;", "#define X 1", "struct { int a:33; };", "struct { double a:3; };", "extern int 5;", "typedef int t1; typedef long t1; int zz(t1);" } do e(ffi.cdef, s) end
e(ffi.cdef) e(ffi.cdef, 5) ffi.cdef("typedef struct { $ a[$]; } par;", ffi.typeof "short", 6) p(ffi.sizeof "par")

print "-- values"
local pt = ffi.new("point", 1, 2) p(pt.x, pt.y, pt) pt.x = 7.9 p(pt.x) pt.y = -7.9 p(pt.y) pt.x = 5LL p(pt.x)
local P = ffi.typeof "point" p(P(3).x, P(3).y, P { 4, 5 }.y, P { x = 9 }.x, P { y = 9 }.x, P(pt).x, P().x, ffi.new(P, { [0] = 1, 2 }).y)
local b = ffi.new("box", { { 1, 2 }, { { 3, 4 }, { 5, 6 } }, 2.5 }) p(b.a.x, b.b[0].y, b.b[1].x, b.w) b.a = { 8, 9 } p(b.a.y) b.b[1] = b.a p(b.b[1].x) b.a = pt p(b.a.x)
local m = ffi.new("mix") m.f = 1 p(m.i, m.b[3], m.b[2]) p(ffi.new("mix", 5).i, ffi.new("mix", { f = 1 }).i)
local an = ffi.new("anon", { tag = 1, d = 2.5, lo = 3, hi = 4 }) p(an.tag, an.d, an.lo, an.hi) p(ffi.new("anon", 1, 2, 3, 4).hi)
local bs = ffi.new("bits", 1, -2, 200, true) p(bs.a, bs.b, bs.c, bs.d) bs.a = 2 bs.b = 3 bs.c = 511 bs.d = false p(bs.a, bs.b, bs.c, bs.d)
local a = ffi.new("int[4]") p(a[0], a[3]) a[1] = 5 p(a[1], a + 1 == ffi.cast("int *", a) + 1, (a + 1)[0]) p(ffi.new("int[4]", 7)[3], ffi.new("int[4]", 1, 2)[2], ffi.new("int[4]", { 1, 2 })[1], ffi.new("int[4]", { 3 })[3])
local a2 = ffi.new("int[2][3]", { { 1, 2, 3 }, { 4, 5, 6 } }) p(a2[1][2], a2[0], ffi.sizeof(a2[0])) a2[0] = { 9 } p(a2[0][0], a2[0][1])
local v = ffi.new("double[?]", 3, { 1, 2 }) p(v[0], v[1], ffi.sizeof(v)) p(ffi.new("int[?]", 3, 5)[2], ffi.new("int[?]", 3, 5, 6)[1])
local s = ffi.new("char[?]", 6, "hello") p(ffi.string(s), ffi.string(s, 2), s[0], ffi.sizeof(s)) p(ffi.string(ffi.new("char[3]", "abcdef"), 3), #ffi.string("a\0b"), #ffi.string("a\0b", 3))
local vl = ffi.new("vls", 3, 1, { 2, 3 }) p(vl.n, vl.v[0], vl.v[1], vl.v[2], ffi.sizeof(vl))
p(ffi.new("int"), ffi.new("int", 5), ffi.new("float", 0.1), tonumber(ffi.new("float", 0.1)), ffi.new("int64_t", 5), ffi.new("bool", true), ffi.new("bool", 3) == ffi.new("bool", 1), ffi.new("uint8_t", 300), ffi.new("int8_t", 200) == -56, tonumber(ffi.new("uint8_t", -1)))
local i = ffi.new("int[1]", 5) p(ffi.new("int", 5) + 1, i[0] + 1, tonumber(ffi.new("int", 5)))
p(ffi.new("double _Complex", 1, 2), ffi.new("complex", 3), ffi.new("complex", 1, -2).im, ffi.new("complex", { 4, 5 }).re, ffi.new("complex float", 1.5, 0/0), 1i, tonumber(ffi.new("complex", 3, 4)), ffi.new("complex", 1, 2)[1])
p(ffi.new("enum color"), ffi.new("enum color", "BLUE"), ffi.new("enum color", 5) == "GREEN", ffi.new("enum color", "NEG"), tonumber(ffi.new("num_t", "TWO")), ffi.new("num_t", 1) == C.ONE)
local ve = ffi.new("float __attribute__((vector_size(16)))", 1, 2, 3, 4) p(ve[2], ffi.sizeof(ve)) p(ffi.new("int __attribute__((vector_size(16)))", 7)[3])
e(ffi.new, "point", 1, 2, 3) e(ffi.new, "point", "x") e(ffi.new, "point", { 1, "x" }) e(ffi.new, "int[2]", 1, 2, 3) e(ffi.new, "int[2]", { 1, 2, 3 }) e(ffi.new, "int", "5") e(ffi.new, "int", {}) e(ffi.new, "int", nil) e(ffi.new, "int", 1, 2)
e(ffi.new, "void") e(ffi.new, "int[?]") e(ffi.new, "int[?]", -1) e(ffi.new, "struct undef") e(ffi.new, "int(int)") e(ffi.new, "enum color", "PINK") e(ffi.new, "char *", "x") e(ffi.new, "int *", 5) e(ffi.new, "int[3]", "abc") e(ffi.new, "bool", "x") e(ffi.new)
e(function() return pt.z end) e(function() pt.z = 1 end) e(function() return pt[0] end) e(function() pt.x = "a" end) e(function() pt.x = {} end) e(function() a.x = 1 end) e(function() return a.x end) e(function() a[1] = nil end) e(function() return a["1"] end) e(function() return pt[{}] end)
local cs = ffi.new("const int[2]", 1, 2) e(function() cs[0] = 1 end) p(cs[1]) e(function() return pt() end) e(function() return pt + 1 end) e(function() return pt < pt end) p(pt == pt, pt == P(pt), pt ~= nil, pt == 1)

print "-- pointers"
local ip = ffi.cast("int *", a) p(ip[1], ip == a, ip + 1 > ip, (ip + 3) - ip, ip - 1 < ip, ip == nil, ffi.cast("int *", 0) == nil, ffi.new("int *") == nil, nil == ffi.cast("void *", 0), ip ~= nil)
p(ffi.cast("void *", 0), ffi.cast("int *", 0x1234) == ffi.cast("char *", 0x1234), ffi.cast("intptr_t", ffi.cast("int *", 0x1234)), ffi.cast("uint32_t", -1), ffi.cast("int", 3.9), ffi.cast("uint8_t", 0x1ff), ffi.cast("int8_t", 0xff), ffi.cast("double", 5LL), ffi.cast("int", ffi.cast("int *", 16)))
p(tostring(ffi.cast("void *", 0xdeadbeef)), tostring(ffi.cast("int *", 0x7fffffffffff)), tostring(ffi.cast("void *", 1)), ffi.cast("char *", a), ffi.typeof(ffi.cast("const char *", "x")))
local pp = ffi.cast("point *", b.b) p(pp.x, pp[1].x, pp[0].y) pp.x = 77 p(b.b[0].x) p((pp + 1).y, ffi.sizeof(pp), ffi.sizeof(pp[0]), ffi.istype("point", pp), ffi.istype("point", pp[0]), ffi.istype("point *", pp), ffi.istype("struct point", pt))
local n2 = ffi.new("struct node", { nil, 2 }) local n1 = ffi.new("struct node", { n2, 1 }) p(n1.next.v, n1.next.next == nil, n1.next == n2)
e(function() return ip + ip end) e(function() return ip * 2 end) e(function() return ip - ffi.cast("char *", 0) end) e(function() return ip < ffi.cast("char *", 0) end) e(function() return ffi.cast("void *", 8) + 1 end) e(function() return ffi.cast("void *", 8)[0] end)
e(function() local x = ffi.new("int *[1]") x[0] = ffi.new("char[2]") end) e(function() local x = ffi.new("int *[1]") x[0] = ffi.new("const int[2]") end) e(ffi.cast, "point", 1) e(ffi.cast, "int *", {}) e(ffi.cast, "int") e(ffi.cast, "int", "x5")
local r = ffi.new("int[3]", 1, 2, 3) local rf = ffi.cast("int (&)[3]", r) p(rf[2], ffi.sizeof(rf)) for k = 0, 2 do rf[k] = k * 10 end p(r[2])
p(ffi.new("int[4]", { 1, 2, 3, 4 })[1LL], ffi.new("int[4]", { 1, 2, 3, 4 })[ffi.new("uint8_t", 3)], ffi.new("int[4]", { 1, 2, 3, 4 })[1.9])

print "-- functions"
p(C.abs(-3), C.pow(2, 10), C.strlen("four"), C.sqrtf(2), C.ldexp(1, 4), C.atoi("42x"), C.toupper(97), C.toupper(("b"):byte()))
local buf = ffi.new("char[64]") p(C.snprintf(buf, 64, "%d %s %.2f %c %lld", ffi.new("int", 5), "str", 1.5, ffi.new("int", 65), 123456789012LL), ffi.string(buf))
C.snprintf(buf, 64, "%g %g %g %g %g %g %g %g %g %g", 1, 2, 3, 4, 5, 6, 7, 8, 9, 10) p(ffi.string(buf)) C.snprintf(buf, 64, "%s", ffi.new("char[4]", "abc")) p(ffi.string(buf)) p(ffi.string(C.strcpy(buf, "copied")), ffi.string(buf))
local d = C.div(17, 5) p(d.quot, d.rem) local ld = C.ldiv(-17, 5) p(ld.quot, ld.rem) p(C.strtol("0x1f", nil, 16), C.strtoull("18446744073709551615", nil, 10)) local en = ffi.new("char *[1]") p(C.strtol("12ab", en, 10), ffi.string(en[0]))
p(C.getenv("NO_SUCH_VARIABLE_HERE") == nil, C.memchr("hello", 108, 5) ~= nil, C.cabs(ffi.new("complex", 3, 4)), C.conj(ffi.new("complex", 3, 4)), C.environ ~= nil, C.abs, ffi.typeof(C.abs))
e(function() return C.missing_function(1) end) e(function() return C.not_declared end) e(function() C.abs = 1 end) e(function() return C.abs() end) e(function() return C.abs(1, 2) end) e(function() return C.abs("1") end) e(function() return C.strlen(5) end) e(function() return C.strcpy("a", "b") end) e(function() return C[1] end) e(function() C.MAGIC = 2 end) e(function() return C.abs(nil) end)
ffi.errno(0) p(C.close(-1), ffi.errno() ~= 0, ffi.errno(5) ~= 0, ffi.errno()) do local s = 0 for k = 1, 300 do s = s + C.abs(-k) end p(s) end
do local f = C.pow local s = 0 for k = 1, 300 do s = s + f(k, 2) end p(s) end
local fp = ffi.cast("int (*)(int)", C.abs) p(fp(-9), fp, fp == C.abs) e(function() return ffi.cast("int (*)(int)", 0) == nil end)

print "-- callbacks"
local arr = ffi.new("int[8]", { 5, 3, 8, 1, 9, 2, 7, 4 }) local calls = 0
local cmp = ffi.cast("int (*)(const void *, const void *)", function(x, y) calls = calls + 1 return ffi.cast("const int *", x)[0] - ffi.cast("const int *", y)[0] end)
C.qsort(arr, 8, 4, cmp) local t = {} for k = 0, 7 do t[#t + 1] = arr[k] end p(table.concat(t, ","), calls > 0) cmp:set(function(x, y) return ffi.cast("const int *", y)[0] - ffi.cast("const int *", x)[0] end) C.qsort(arr, 8, 4, cmp) p(arr[0], arr[7]) cmp:free()
e(function() cmp:free() end) C.qsort(arr, 8, 4, function(x, y) return ffi.cast("const int *", x)[0] - ffi.cast("const int *", y)[0] end) p(arr[0])
local cb = ffi.cast("double (*)(double, int, float, const char *, bool, int64_t)", function(...) p(select("#", ...), (select(4, ...)) ~= nil, ffi.string((select(4, ...))), (select(5, ...)), (select(6, ...))) return (...) * 2 end) p(cb(1.5, 2, 3.5, "text", true, 5))
local ten = ffi.cast("int (*)(int,int,int,int,int,int,int,int,int,int)", function(...) local s = 0 for k = 1, 10 do s = s * 2 + select(k, ...) end return s end) p(ten(1, 2, 3, 4, 5, 6, 7, 8, 9, 10))
e(function() return ffi.cast("int (*)(int)", 5):free() end) e(function() return ffi.cast("int (*)(point)", function() end) end)

print "-- metatypes"
local V V = ffi.metatype("struct { double x, y; }", { __add = function(a, b) return V(a.x + b.x, a.y + b.y) end, __mul = function(a, b) if type(a) == "number" then a, b = b, a end return V(a.x * b, a.y * b) end, __eq = function(a, b) return type(b) == "cdata" and a.x == b.x and a.y == b.y end, __unm = function(a) return V(-a.x, -a.y) end,
  __len = function() return 2 end, __call = function(s, n) return s.x + n end, __tostring = function(s) return "(" .. s.x .. "," .. s.y .. ")" end, __concat = function(a, b) return tostring(a) .. tostring(b) end, __lt = function(a, b) return a.x < b.x end, __le = function(a, b) return a.x <= b.x end,
  __index = { len = function(s) return math.sqrt(s.x ^ 2 + s.y ^ 2) end, name = "vec" }, __ipairs = function(s) return ipairs { s.x, s.y } end, __pairs = function(s) return pairs { q = s.x } end })
local u, w = V(3, 4), V(1, 2) p(u + w, u * 2, 2 * u, u == V(3, 4), u ~= w, -u, #u, u(10), u, u .. w, u .. "s", u < w, u <= w, u > w, u:len(), u.name, V) e(function() return u.nope end) e(function() u.nope = 1 end) e(function() return u / 2 end)
for k, x in ipairs(u) do p(k, x) end for k, x in pairs(u) do p(k, x) end p(ffi.cast(ffi.typeof("$ *", V), u):len(), ffi.cast(ffi.typeof("$ *", V), u) + w) do local s = V() for k = 1, 200 do s = s + V(k, 1) end p(s) end
local N N = ffi.metatype("struct node", { __index = function(s, k) return k .. "?" end, __newindex = function(s, k, x) p("set", k, x) end, __new = function(ct, v) return ffi.new(ct, nil, v * 2) end, __gc = function(s) p("gc", s.v) end })
local n = N(21) p(n.v, n.what) n.other = 5 n = nil collectgarbage() collectgarbage() e(ffi.metatype, "struct node", {}) e(ffi.metatype, "int", {}) e(ffi.metatype, "point", 1)

print "-- memory"
local g = ffi.gc(ffi.new("int[1]", 42), function(x) p("freed", x[0]) end) g = nil collectgarbage() collectgarbage() local h = ffi.gc(C.malloc(16), C.free) p(h ~= nil) h = nil collectgarbage() local k = ffi.gc(ffi.new("int[1]"), function() p "never" end) ffi.gc(k, nil) k = nil collectgarbage()
local to = ffi.new("char[8]") ffi.copy(to, "abcdefg") p(ffi.string(to)) ffi.copy(to, "xy", 2) p(ffi.string(to)) ffi.fill(to, 3, 65) p(ffi.string(to)) ffi.fill(to, 8) p(to[0], #ffi.string(to)) ffi.copy(to, ffi.new("char[3]", "hi"), 3) p(ffi.string(to))
e(ffi.copy, 1, "x") e(ffi.copy, to) e(ffi.copy, to, to) e(ffi.fill, to) e(ffi.gc, 1, print) e(ffi.gc, ffi.new "int", print) e(ffi.string, 5) e(ffi.string) e(ffi.sizeof, "nope") e(ffi.alignof) e(ffi.offsetof, "point") e(ffi.istype, "int") e(ffi.load, "no_such_library_x") e(ffi.string, ffi.new("int[2]"))
p(ffi.os, ffi.arch, ffi.abi "64bit", ffi.abi "le", ffi.abi "be", ffi.abi "win", ffi.abi "32bit", ffi.abi "nope") local names = {} for name in pairs(ffi) do names[#names + 1] = name end table.sort(names) p(unpack(names))
p(type(ffi.C), type(ffi.typeof "int"), getmetatable(1LL), getmetatable(ffi.typeof "int"), type(ffi.new "int"), io.type(1LL)) e(setmetatable, 1LL, {}) local lm = ffi.load("m") p(lm.pow(3, 2)) p(select("#", pcall(next, {}, 1LL)))
local keys = {} keys[1LL] = 1 p(keys[1LL], keys[1]) e(function() ipairs(1LL) end) p(rawequal(1LL, 1LL), 1LL and true)

do -- 64-bit integers in the `bit` library
local b, f = require "bit", require "ffi" local U, I = 0x9123456789abcdefULL, -5LL
local function p(...) local t = {} for i = 1, select("#", ...) do local v = select(i, ...) t[i] = tostring(v) .. "/" .. type(v) end print(table.concat(t, " ")) end
p(b.band(U, 2^33 + 5), b.bor(I, 2^33), b.bxor(I, -1), b.bxor(1LL, 2^32), b.bxor(1LL, -2^31 - 1), b.bxor(1LL, 1.5), b.bxor(1LL, 2.5))
p(b.bxor(I, U), b.bxor(U, I, 7), b.bxor(1, 2, I), b.bxor(1, I, U), b.band(-1, 5LL), b.bor(3000000000, 0LL), b.bnot(U), b.bswap(U), b.bswap(I), b.tobit(U), b.tobit(I))
p(b.lshift(1, 33LL), b.lshift(1LL, 33), b.lshift(1LL, 65), b.lshift(1LL, 33ULL), b.rshift(I, 1), b.arshift(I, 1), b.arshift(U, 4), b.rol(U, 0), b.ror(U, 64), b.rol(U, 12), b.ror(I, 3.0), b.lshift(1LL, -1))
p(pcall(b.bxor, f.cast("int32_t", 3), 1LL)) p(b.bxor(f.new("int32_t", 3), 1), b.bxor(f.new("uint8_t", 200), 1LL), b.bxor(f.new("double", 3.7), 1))
end
do -- numbers of every C type made from each other in loops
local f, b = require "ffi", require "bit" local T = {} for _, n in ipairs{"int8_t","uint8_t","int16_t","uint16_t","int32_t","uint32_t","int64_t","uint64_t"} do T[#T+1] = f.typeof(n) end
local keep
for i, a in ipairs(T) do for j, c in ipairs(T) do local s, l = 0ULL, nil
  for _, v in ipairs{-1, 200, 2^31 - 1, -2^31, 70000, 3.7, -3.7} do for k = 1, 150 do local x = c(a(v)) l = x s = s * 3 + b.bxor(x, 5LL) + b.bxor(1LL, a(k)) keep = k % 50 == 0 and x or keep end end
  io.write(tostring(s), " ", tostring(f.typeof(l)), " ", tostring(tonumber(keep)), " ", tostring(tonumber(l)), "\n") end end
local s = ("abcdefghij"):rep(20) local n = 0 for i = 1.0, 150 do local x, y, z = s:byte(i, i + 2) n = n * 3 % 65536 + x + y * 2 + z end print(n)
end
do -- a loop first run with a table, then with C data in its place
  local ffi = require "ffi" local I = ffi.typeof "int64_t" local K = {} for i = 1, 16 do K[i] = I(i) end
  local function go(k) local a, b = 1LL, 2LL for j = 1, 16 do a, b = b + k[j], a + bit.rol(b, 7) end return a end
  local s = 0LL for i = 1, 200 do s = s + go(K) end
  K = ffi.new("int64_t[17]", K) for i = 0, 15 do K[i + 1] = i + 1 end for i = 1, 3000 do s = s + go(K) end print(s)
end
do -- more values than registers
  local v, s = {}, {} for i = 1, 60 do v[#v + 1] = "a" .. i end
  local n, a, b = table.concat(v, ","), {}, {} for i = 1, 60 do a[i] = i .. "LL" b[i] = ("a%d = a%d + bit.ror(a%d, %d)"):format(i, i, i % 60 + 1, i) end
  local f = assert(loadstring("local bit = bit local function g(" .. n .. ") for i = 1, 200 do " .. table.concat(b, " ") .. " end return a1 + a30 + a60 end return g(" .. table.concat(a, ",") .. ")"))
  local x = f() for i = 1, 20 do assert(f() == x) end print(x)
end
do -- a metatype's `__index` function with number keys, and C booleans that loops read
  local ffi = require "ffi"
  local Set = ffi.metatype("struct { int upper; bool v[?]; }", { __index = function(s, i)
    if type(i) ~= "number" then return "no " .. i end
    if i > s.upper then return nil end
    return s.v[i] end })
  local sets = { Set(41), Set(41), Set(8) }
  for k, s in ipairs(sets) do s.upper = k < 3 and 40 or 7 for i = 0, s.upper do s.v[i] = i % (k + 2) == 0 end end
  local function has(s, i) if s[i] then return 1 elseif s[i] == false then return 2 end return 3 end
  local out = {}
  for round = 1, 6 do
    local s, n, m, p = sets[(round - 1) % 3 + 1], 0, 0, 0
    for i = 0, 99 do n = n * 5 % 100003 + has(s, i % 50) end
    for i = 1, 100 do local x = s[i % 45] if x then m = m + i elseif x == false then m = m - 1 end end
    for i = 1.0, 100 do local x = s[i % 45] if not x then m = m + 1 end end
    -- The first round reads false, or true.
    for i = 1, 100 do if s.v[(i + round) % 7] then p = p + 3 else p = p + 1 end end
    out[#out + 1] = ("%d %d %d %s"):format(n, m, p, s.name)
  end
  print(table.concat(out, ", "))
  -- A pointer's number is an element.
  local P = ffi.typeof("$ *", Set) local p, t = ffi.cast(P, sets[1]), 0
  for i = 1, 100 do t = t + p[0].upper + (p[0][3] and 1 or 0) end print(t, p[0][99], p[0].other)
end
do -- 64-bit integers stored into smaller whole numbers of C data
  local ok, ffi = pcall(require, "ffi")
  if ok then
    local bit = require "bit"
    local kinds = { "int8_t", "uint8_t", "int16_t", "uint16_t", "int32_t", "uint32_t", "int64_t", "uint64_t", "double", "float", "bool", "char" }
    local values = { 0LL, 1LL, -1LL, 0x7fLL, 0x80LL, 0x1FFLL, 0x12345678LL, 0x123456789abcdefLL, -0x123456789abcLL, 0xffffffffffffffffULL, 0x8000000000000000ULL }
    for _, k in ipairs(kinds) do
      local a, s = ffi.new(k .. "[16]"), ffi.new("struct { " .. k .. " x; int y; }")
      local out = {}
      for i = 1, 200 do
        local v = values[i % #values + 1] + i % 3
        local ok1 = pcall(function() a[i % 16] = v; s.x = v end)
        out[#out + 1] = ok1 and tostring(a[i % 16]) .. tostring(s.x) or "no"
      end
      for i = 0, 3000 do a[i % 16] = bit.bxor(i, 5) + 0LL; s.y = i + 0x100000000LL end
      local t = {} for i = 0, 15 do t[#t + 1] = tostring(a[i]) end
      print(k, #table.concat(out), table.concat(out, ",", 1, 30), table.concat(t, ","), s.y)
    end
    local w = ffi.new("uint32_t[64]")
    local r = 0
    for n = 1, 300 do
      for i = 16, 63 do w[i] = w[i - 16] + w[i - 7] + bit.rshift(w[i - 2], 3) + n + 0LL end
      r = (r + w[63]) % 1000003
    end
    print(r)
  end
end
do -- a string where a pointer is wanted: by calling the type, ffi.new and ffi.cast; ffi.string of numbers with a length
  local ffi = require "ffi"
  local cc, ci = ffi.typeof("const char*"), ffi.typeof("const int*")
  local cu, cv = ffi.typeof("const uint8_t*"), ffi.typeof("const void*")
  local keep = {}
  for i = 1, 300 do
    local s = "abcd" .. i % 100 .. "xyz"
    local p, q, r = cc(s), ffi.new("const char*", s), cu(s)
    assert(ffi.string(p) == s and ffi.string(q) == s and ffi.string(p, 3) == "abc" and r[0] == 97 and p[1] == 98)
    assert(ffi.cast(ci, s)[0] == 0x64636261 and ffi.cast("int*", s)[0] == 0x64636261 and ffi.cast(ci, p)[0] == 0x64636261)
    assert(ffi.cast("char*", s)[3] == 100 and ffi.string(ffi.cast(cv, s), 4) == "abcd")
    local n = ffi.new("int[1]", 0x34333231 + i % 2)
    keep[i % 7 + 1] = ffi.string(n, 4)
    assert(ffi.string(ffi.cast(ci, n), 4) == keep[i % 7 + 1])
  end
  print(table.concat(keep, " "))
  print(tostring(cc("x")):match("^cdata<const char %*>") ~= nil)
  for _, t in ipairs { "int*", "const int*", "char*", "uint8_t*" } do print(t, (pcall(ffi.new, t, "abc"))) end
  print(pcall(ffi.string, ffi.new("int[2]", 7, 0)) == false)
end

-- A sum with an array is a pointer to its elements, in loops too.
do
  local bytes, ints, pairs_ = ffi.new("uint8_t[64]"), ffi.new("int32_t[?]", 64), ffi.new("struct { int a, b; }[8]")
  for i = 0, 63 do bytes[i], ints[i] = i, -i end
  for i = 0, 7 do pairs_[i].a = i * 10 end
  local t = 0
  for i = 1, 3000 do
    local p, q, s = bytes + i % 60, ints + i % 60, pairs_ + i % 8
    t = t + p[0] + p[3] + q[1] + s.a + tonumber(ffi.cast("intptr_t", q - ints))
  end
  print(t, ffi.typeof(bytes + 1), ffi.typeof(ints + 2), ffi.sizeof(bytes + 1), ffi.string(bytes + 65 - 1, 0), (bytes + 5 - 2)[0])
  print(pcall(function() return bytes * 2 end))
end

-- A struct's `static const` names, read through the struct, a pointer and an array element, in loops too.
do
  ffi.cdef "struct consts { static const int A = 3; static const int B = -4; int x; };"
  local s = ffi.new("struct consts", 5)
  local p, a = ffi.cast("struct consts *", s), ffi.new("struct consts[2]", { { 1 }, { 2 } })
  local null = ffi.cast("struct consts *", 0)
  local t = 0
  for i = 1, 3000 do t = t + s.A * 100 + p.B + a[i % 2].A + null.B + s.x + p[0].x end
  print(t, s.A, p.B, a[1].B, null.A, pcall(function() s.A = 1 end))
end

-- Pointers compared with each other and with nil, and copies, in loops too.
do
  local buf, other = ffi.new("uint8_t[?]", 4096), ffi.new("char[?]", 64)
  local p, null = ffi.cast("uint8_t *", buf), ffi.cast("uint8_t *", 0)
  ffi.copy(other, "0123456789")
  local n, names = 0, { "abcdefgh", "ijklmnop" }
  for i = 1, 3000 do
    local q = p + i % 3
    if q == nil then n = n + 1 end
    if null == nil then n = n + 2 end
    if q ~= p then n = n + 4 end
    if q == buf then n = n + 8 end
    if nil ~= null then n = n + 16 end
    ffi.copy(buf + (i % 100) * 20, "abcdefgh", i % 9)
    ffi.copy(p + (i % 100) * 20 + 8, other, i % 7)
    ffi.copy(q + 2000, names[i % 2 + 1], 8)
  end
  print(n, ffi.string(buf, 60), ffi.string(buf + 1980, 30))
  for i = 1, 100 do ffi.copy(buf, "xy", i < 90 and 2 or 3) end
  print(ffi.string(buf))
end

-- `void *` as any pointer, and arrays of a fixed length, in loops too.
do
  local raw = ffi.new("unsigned char[64]", 7)
  local vp = ffi.cast("void *", raw)
  local P = ffi.typeof("struct { unsigned char *a; const int *b; void *c; int n; }")
  local b = P(vp, ffi.cast("void *", raw), ffi.cast("void *", raw), 3)
  local t = 0
  for i = 1, 3000 do
    b.a = vp; b.b = vp
    local q = P(vp, nil, nil, i)
    local x, y, z = ffi.new("int32_t[1]", i * 1.5), ffi.new("double[3]", i + 0.25), ffi.new("uint8_t[2]", 300 + i)
    local w = ffi.new("int16_t[4]")
    t = t + b.a[1] + q.a[2] + q.n + x[0] + y[0] + y[2] + z[0] + z[1] + w[3] + ffi.sizeof(x) + ffi.sizeof(y)
  end
  print(t, b.n, b.a == raw, b.b[0])
  print(pcall(function() b.a = ffi.cast("const void *", raw) end))
  print(pcall(function() b.a = ffi.cast("int *", raw) end))
end

-- A struct with `__gc`: it runs, with fields set from the constructor, however the struct is made.
do
  local n, sum = 0, 0
  local G = ffi.metatype("struct { int x; void *p; }", { __gc = function(s) n, sum = n + 1, sum + s.x end })
  local vp = ffi.cast("void *", 0)
  for i = 1, 3000 do local a, b = G(i, vp), ffi.new(G, 2 * i) end
  collectgarbage() collectgarbage()
  print(n, sum)
end

-- An element that is a struct takes another of the same type, byte for byte, in a loop too. Anything else goes by the rules.
do
  local P = ffi.typeof("struct { int a; double b; char s[6]; }")
  local other = ffi.typeof("struct { int a; double b; char s[7]; }")
  local arr, more, one = ffi.new(ffi.typeof("$[4]", P)), ffi.new(ffi.typeof("$[2]", P)), ffi.new(ffi.typeof("$[1]", P))
  local function show(x) return ("%d %g %s"):format(x.a, x.b, ffi.string(x.s)) end
  local sum = 0
  for i = 1, 500 do
    arr[i % 4] = P(i, i / 2, "ab")
    arr[(i + 1) % 4] = arr[i % 4]
    more[i % 2] = arr[(i + 1) % 4]
    one[0] = more[i % 2]
    arr[2] = arr[2]
    local q = arr[3] arr[3] = q
    sum = sum + one[0].a + arr[2].a + arr[3].b
  end
  print(sum, show(arr[0]), show(arr[3]), show(one[0]))
  local ptr = ffi.cast(ffi.typeof("$ *", P), arr)
  print(pcall(function() arr[0] = other(1) end) == false, pcall(function() arr[0] = ptr end) == false, show(arr[0]))
  local rows = ffi.new("int[2][3]", { { 1, 2, 3 }, { 4, 5, 6 } })
  print(pcall(function() rows[0] = rows[1] end), rows[0][0], rows[0][2])
  local const = ffi.new("const struct { int x; }[2]")
  print(pcall(function() const[0] = const[1] end) == false)
end

do -- the distance between pointers and their order, in the interpreter and in loops
  ffi.cdef [[ typedef struct { char c[12]; } Twelve; ]]
  local a, d, t = ffi.new("uint8_t[100]"), ffi.new("int[100]"), ffi.new("Twelve[100]")
  local function all(p, q, n, c)
    local r = {}
    for i = 1, n do
      local x, y = p + i % 9, q + i % 5
      r[1], r[2] = (r[1] or 0) + (x - y), (r[2] or 0) + (y - x) * i % 7
      if x < y then r[3] = (r[3] or 0) + 1 end
      if x <= y then r[4] = (r[4] or 0) + 1 end
      if x > y then r[5] = (r[5] or 0) + 1 end
      if x >= y then r[6] = (r[6] or 0) + 1 end
      if i % 3 + x == c + (i % 9 + i % 3) then r[7] = (r[7] or 0) + 1 end
    end
    print(n, r[1], r[2], r[3], r[4], r[5], r[6], r[7])
  end
  for _, n in ipairs { 3, 500 } do
    all(a, a, n, a) all(a + 0, a, n, a) all(ffi.cast("const uint8_t *", a), a + 1, n, a) all(d, d + 2, n, d) all(t, t + 3, n, t)
    all(ffi.cast("int64_t *", d), ffi.cast("const int64_t *", d) + 1, n, ffi.cast("int64_t *", d))
    all(ffi.cast("int8_t *", a), ffi.cast("int8_t *", a) + 1, n, ffi.cast("int8_t *", a))
  end
  -- Until the end, with 64-bit steps too.
  local function walk(p, e, by) local s, n = 0, 0 while p < e do s = s + p[0] n = n + 1 p = p + by end return s, n, e - p end
  for i = 0, 99 do a[i] = i * 7 % 50 end
  for i = 1, 60 do
    local s, n, l = walk(a + 0, a + 100, 1) local s2, n2, l2 = walk(a + 0, a + 100, 3LL) local s3, n3, l3 = walk(a + 0, a + 100, 2ULL)
    if i % 30 == 0 then print(s, n, l, s2, n2, l2, s3, n3, l3) end
  end
  -- Addresses with the highest bit, and unsigned numbers, have no sign.
  local function count(x, y, n) local k = 0 for i = 1, n do if x < y then k = k + 1 end if y <= x then k = k + 100 end end return k end
  local low, high = ffi.cast("char *", 16), ffi.cast("char *", -16)
  for _, n in ipairs { 2, 200 } do print(count(low, high, n), count(high, low, n), count(1ULL, -1LL + 0ULL, n), count(-1LL + 0ULL, 1, n), count(5ULL, 5ULL, n)) end
  -- Without an order or a distance.
  local function try(f, x, y) for _ = 1, 100 do local ok, e = pcall(f, x, y) if ok then return "ok" end last = e end return (last:gsub("^.-:%d+: ", "")) end
  local less, minus, plus = function(x, y) return x < y end, function(x, y) return x - y end, function(x, y) return x + y end
  print(try(less, a + 0, d + 0)) print(try(minus, a + 0, d + 0)) print(try(less, a + 0, nil)) print(try(minus, a + 0, nil)) print(try(plus, a + 0, a + 0))
  print(try(minus, 1, a + 0)) print(try(less, a + 0, 1)) print(try(minus, ffi.cast("void *", a), ffi.cast("void *", a))) print(try(less, ffi.cast("void *", a), ffi.cast("void *", d)))
  -- A pointer to a struct with operators of its own keeps the ones that pointers have.
  local M = ffi.metatype("struct { int x; }", { __sub = function() return "own -" end, __lt = function() return "own <" end, __add = function() return "own +" end })
  local m = ffi.new(ffi.typeof("$[4]", M))
  for i = 1, 100 do local r = (m + 3) - (m + 1) local l = m + 1 < m + 2 if i % 50 == 0 then print(r, l, m[0] - m[1], m[0] + 1, (m + 1) - 1 == m + 0) end end
end

-- C data that a loop has not made when it is left goes on as its number or address.
do
  local a = ffi.new("int[?]", 64) for i = 0, 63 do a[i] = i * 7 % 13 end
  local n, keep = 0, {}
  for i = 1, 300 do
    local q, e = a + i % 5, a + 40
    while q < e do if q[0] > 6 then n = n + q[0] q = q + 1 else q = q + 3 end end
    n = n + (e - q)
    local z = a + i % 4 keep[1], keep[2] = z, z
    if i % 3 == 0 then n = n + (rawequal(keep[1], keep[2]) and 3 or 1000000) end
    local w = 5LL + i if i % 2 == 0 then w = w * 2 end keep[3] = w
  end
  print(n, tostring(keep[3]), keep[1] == a + 0, keep[1] - a)
end

-- In functions without a loop, with fields and elements of several types, too.
do
  local S = ffi.metatype("struct { int8_t a; uint32_t b; float c; double d; int64_t w; struct { int x, y; } in_; const char *text; bool yes; }", { __index = { sum = function(s, k) return s.a + s.b * k end } })
  local E = ffi.typeof "struct { double x; int32_t n; uint16_t h; uint8_t b; uint8_t rest[4]; }"
  local s, e, bytes = S(), ffi.new(ffi.typeof("$[4]", E)), ffi.new("uint8_t[16]")
  local n = 0
  local function get(x, k) return x[k] end
  local function set(x, k, v) x[k] = v end
  local function move(i, k) e[i] = e[k] end
  local function ups(i) s.a = i s.b = i / 2 s.c = i / 4 s.d = -i s.w = i s.in_.x = i * 2 s.text = "text" n = n + s.a + s.b + s.c + s.d + s.in_.x + s:sum(2) + s.text[1] end
  local function walk(p, k) if k == 0 then return p end return walk(p + 1, k - 1) end
  local function go(i, k)
    if i > k then return end
    ups(i) set(bytes, i % 16, i) set(bytes, (i % 16) + 0.0, i / 2) set(s, "d", i) set(s, "b", i)
    e[i % 4].x = i e[i % 4].n = -i e[i % 4].h = i * 1000 e[i % 4].rest[3] = i move((i + 1) % 4, i % 4)
    n = n + get(bytes, i % 16) + get(s, "d") + get(s, "b") + walk(bytes, i % 9)[0] + tonumber(get(s, "w") + 1)
    return go(i + 1, k)
  end
  go(1, 300)
  print(n, s.a, s.b, s.c, s.d, s.w, walk(bytes, 7) - bytes, s.yes)
  for i = 0, 3 do print(e[i].x, e[i].n, e[i].h, e[i].b, e[i].rest[3]) end
  -- The same code with something else.
  print(get({ 5 }, 1), pcall(get, s, "none"), get("x", "len") == string.len, (pcall(set, s, "b", "no")), (pcall(set, s, "in_", 5)))
  set(s, "yes", true) set(s, "w", -2LL) set(s, "a", 300) set(bytes, 3LL, 9) print(s.yes, s.w, s.a, bytes[3], get(bytes, 3ULL))
  -- Nil finds nothing, but `__index` sees it.
  local none, some = { [s] = 1, 2 }, setmetatable({}, { __index = function(_, k) return k == nil and "nil" end })
  local function look(i) if i > 100 then return end local a, b, c = get(none, nil), get(none, s), get(some, nil) if i == 100 then print(a, b, c) end return look(i + 1) end look(1)
end
-- Numbers of C data.
for _, x in ipairs { ffi.new("int8_t", -5), ffi.cast("uint8_t", 250), ffi.cast("uint32_t", -1), ffi.new("bool", true), -3LL, 5ULL, -1ULL, 2LL ^ 53 + 1, -(2LL ^ 60), ffi.new("float", 1.5), ffi.new("int[1]"), -0LL } do
  local v = tonumber(x) print(v, v and 1 / v)
end
