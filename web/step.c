/* What compiled functions call for whole instructions of Lua, at the state's own addresses, with the layouts of lua/jit.blood ("Where things
   are"). Each gives 0 if the interpreter has to do it: then nothing has changed. */
typedef struct { uint64_t b; uint32_t t, _; } Val;
typedef struct { uint32_t func, base, pc, cl, kb, nvar; int32_t want; uint32_t cdst, saved, nret; uint8_t kind, cont, flags, ext; } Fr;
typedef struct { uint32_t *up; uint64_t n, cap; uint32_t proto; uint8_t mark, live, traced, pasted; } Clo;
typedef struct { Val v; uint32_t idx, thr; uint8_t mark, live, fixed; } Up;
typedef struct { uint32_t code, ncode, k, nk, entry, heat, misses; uint8_t params, stack, flags; } Hot;
_Static_assert(sizeof(Val) == 16 && sizeof(Fr) == 44 && sizeof(Up) == 32 && sizeof(Hot) == 32, "as in lua/vm.blood");
enum { NIL, FALSE, TRUE, INT, FLT, STR, TAB, FN, NAT, UDATA_TAG };
#define AT(type, off) (*(type *)(vm + (off)))
#define PTR(type, off) ((type *)(uintptr_t)AT(uint64_t, off))
#define STACK PTR(Val, 64)
#define FRAMES PTR(Fr, 88)
#define NFRAMES AT(uint64_t, 96)
#define OPEN PTR(uint32_t, 112)
#define NOPEN AT(uint64_t, 120)
#define TOP AT(uint64_t, 160)
#define HOT PTR(Hot, 264)
#define NCLOS_FREE AT(uint64_t, 536)
#define FRESH AT(uint64_t, 480)
#define FULL (FRESH > AT(uint64_t, 488))
#define IX AT(uint32_t, 496)
#define BLACK AT(uint8_t, 500)
#define BORN AT(uint8_t, 501)
#define PHASE AT(uint8_t, 502)
#define NONE UINT32_MAX
#define FLOATS 0xfff8800000000000u
#define INT_AT ((((uint64_t)0xfff3 << 47) | (uint64_t)1 << 63) + ((uint64_t)1 << 46))
#define STEP(name) static uint32_t name(uint8_t *vm, uint32_t x, uint32_t y, uint32_t z)
#define V(x) ((Val *)(uintptr_t)(x))

static uint64_t slots(const Table *t) { return t->bits & 2 ? t->len * 2 - t->bits / 8 : t->len; }
static Val elem(const Table *t, uint64_t i) {
  if (!(t->bits & 2)) return ((Val *)t->arr)[i];
  uint64_t v = ((uint64_t *)t->arr)[i];
  if (v < FLOATS) return (Val){ v, FLT, 0 };
  int32_t k = (int32_t)((int64_t)v >> 47);
  if (k == -1) return (Val){ 0, (uint32_t)~v, 0 };
  return (Val){ k == INT - 16 ? v - INT_AT : v & 0x7fffffffffffu, (uint32_t)(k + 16), 0 };
}
static void put_elem(Table *t, uint64_t i, Val v) {
  if (!(t->bits & 2)) { Val *to = (Val *)t->arr + i; to->b = v.b; to->t = v.t; return; }
  ((uint64_t *)t->arr)[i] = v.t == FLT ? v.b : v.t <= TRUE ? ~(uint64_t)v.t : v.t == INT ? v.b + INT_AT : (v.b & 0x7fffffffffffu) + (((uint64_t)v.t - 16) << 47);
}
/* A whole number that is too large for a packed list changes all lists. */
static int wide(const Table *t, const Val *v) { return v->t == INT && t->bits & 2 && v->b + ((uint64_t)1 << 46) >= (uint64_t)1 << 47; }
static Node *look(const Table *t, uint32_t tag, uint64_t b) {
  if (!t->nnodes) return NULL;
  for (Node *n = t->nodes + ((b * 0x9E3779B97F4A7C15u >> 32) & (t->nnodes - 1));; n = t->nodes + n->next) {
    if (n->kb == b && n->kt == tag) return n;
    if (n->next == NONE) return NULL;
  }
}
/* A key that is a float but whole is that whole number. */
static Val key(const Val *v) {
  double d;
  if (v->t != FLT) return *v;
  memcpy(&d, &v->b, 8);
  return d > -0x1p53 && d < 0x1p53 && d == (double)(int64_t)d ? (Val){ (uint64_t)(int64_t)d, INT, 0 } : *v;
}
/* `x` = what table `y` has for the key at `z`, or the tables that its `__index` leads to. */
STEP(step_get) {
  Table *t = (Table *)(uintptr_t)y, *tabs = PTR(Table, 336);
  Val k = key(V(z)), *to = V(x);
  if (k.t != INT && k.t != STR && k.t != TAB && k.t != FN) return 0;
  for (int i = 0; i < 20; i++) {
    if (k.t == INT && k.b - 1 < slots(t)) {
      Val v = elem(t, k.b - 1);
      if (v.t) { to->b = v.b; to->t = v.t; return 1; }
    } else {
      Node *n = look(t, k.t, k.b);
      if (n && n->vt) { to->b = n->vb; to->t = n->vt; return 1; }
    }
    Node *h = !t->meta || tabs[t->meta].absent & 1 ? NULL : look(tabs + t->meta, STR, IX);
    if (!h || !h->vt) { to->b = 0; to->t = NIL; return 1; }
    if (h->vt != TAB) return 0;
    t = tabs + h->vb;
  }
  return 0;
}
/* A method of a string. */
STEP(step_method) {
  uint32_t m = AT(uint32_t, 580 + 4 * STR);
  if (V(y)->t != STR || !m) return 0;
  Node *h = look(PTR(Table, 336) + m, STR, IX);
  return h && h->vt == TAB ? step_get(vm, x, (uint32_t)(uintptr_t)(PTR(Table, 336) + h->vb), z) : 0;
}
/* Table `x` gets the value at `z` for the key at `y`. */
STEP(step_set) {
  Table *t = (Table *)(uintptr_t)x;
  Val k = key(V(y)), v = *V(z);
  if (t->mark == BLACK || t->bits & 4 || wide(t, &v)) return 0;
  if (k.t == INT) {
    uint64_t i = k.b - 1, n = slots(t);
    if (i < n) {
      if (t->meta && !elem(t, i).t) return 0;
      if (v.t) { put_elem(t, i, v); if (i + 1 > t->n) t->n = (uint32_t)i + 1; return 1; }
      if (i + 1 == t->n) { if (i && !elem(t, i - 1).t) return 0; t->n = (uint32_t)i; }
      put_elem(t, i, v);
      return 1;
    }
    if (i == n && v.t && !t->meta && !t->nnodes) {
      if (t->bits & 2) {
        if (!(t->bits & 8)) { if (t->len == t->cap) return 0; t->len++; ((uint64_t *)t->arr)[i + 1] = ~(uint64_t)0; }
        t->bits ^= 8;
      } else { if (t->len == t->cap) return 0; t->len++; }
      put_elem(t, i, v);
      t->n = (uint32_t)i + 1;
      return 1;
    }
    if (i == n) return 0;
  } else if (k.t != STR && k.t != TAB && k.t != FN) return 0;
  Node *n = look(t, k.t, k.b);
  if (n && n->vt) { n->vb = v.b; n->vt = (uint8_t)v.t; return 1; }
  if (t->meta) return 0;
  if (!v.t) return 1;
  uint64_t c[6] = { 0, (uint64_t)((intptr_t)&AT(uint64_t, 336) - (intptr_t)c), (uint64_t)(t - PTR(Table, 336)), k.b, v.b, k.t | v.t << 8 };
  loop_key(c);
  return c[0] == 1;
}
/* `x` = a new table of kind `y` (see `kind_of`) with room for `z` list elements. */
STEP(step_table) {
  if (y > 4 || z > 16 || FULL) return 0;
  uint64_t *free = &AT(uint64_t, 360 + y * 24);
  if (!free[1]) return 0;
  uint32_t id = ((uint32_t *)(uintptr_t)free[0])[free[1] - 1];
  Table *t = PTR(Table, 336) + id;
  if (t->cap < (t->bits & 2 ? (z + 1) / 2 : z)) return 0;
  free[1]--;
  FRESH += 72 + t->cap * 16 + t->nnodes * 24;
  t->live = 1; t->mark = BORN;
  V(x)->b = id; V(x)->t = TAB;
  return 1;
}
/* The `y` values after the new table at `x`, or all up to the top if that is 0, become its elements after `z`. */
STEP(step_list) {
  Val *v = V(x) + 1;
  Table *t = PTR(Table, 336) + V(x)->b;
  uint64_t n = y ? y : TOP - (uint64_t)(v - STACK), end = z + n;
  if (n > 1u << 20 || t->mark == BLACK || slots(t) != z || t->n != z || t->nnodes || t->cap < (t->bits & 2 ? (end + 1) / 2 : end)) return 0;
  for (uint64_t i = 0; i < n; i++) if (!v[i].t || wide(t, v + i)) return 0;
  for (uint64_t i = 0; i < n; i++) put_elem(t, z + i, v[i]);
  if (t->bits & 2) {
    t->len = (end + 1) / 2;
    if (end & 1) { ((uint64_t *)t->arr)[end] = ~(uint64_t)0; t->bits |= 8; } else t->bits &= ~8;
  } else t->len = end;
  t->n = (uint32_t)end;
  return 1;
}
STEP(step_len) {
  Val *v = V(y);
  uint64_t n;
  if (v->t == STR) n = PTR(Ent, 5888)[v->b].len;
  else {
    if (v->t != TAB) return 0;
    Table *t = PTR(Table, 336) + v->b;
    n = t->n;
    if (t->meta || (n && !elem(t, n - 1).t)) return 0;
  }
  V(x)->b = n; V(x)->t = INT;
  return 1;
}
/* The next round of a loop over `next` or `ipairs`, whose state begins at `x`, with `y` variables. */
STEP(step_next) {
  Val *a = V(x), v;
  if (a->t != NAT || a[1].t != TAB) return 0;
  Table *t = PTR(Table, 336) + a[1].b;
  uint64_t n = slots(t), i;
  if (a->b == 136) {
    if (a[3].t != INT || (i = a[3].b) >= n || !(v = elem(t, i)).t) return 0;
    a[3].b = i + 1;
  } else if (a->b == 8) {
    if (!a[3].t) i = 0;
    else if (a[3].t == INT && a[3].b - 1 < n) i = a[3].b;
    else { Node *k = look(t, a[3].t, a[3].b); if (!k) return 0; i = n + (uint64_t)(k - t->nodes) + 1; }
    for (;; i++) {
      if (i < n) { if ((v = elem(t, i)).t) { a[3].b = i + 1; a[3].t = INT; break; } continue; }
      if (i - n >= t->nnodes) { a[3].b = 0; a[3].t = NIL; return 1; }
      Node *k = t->nodes + (i - n);
      if (k->vt) { v.b = k->vb; v.t = k->vt; a[3].b = k->kb; a[3].t = k->kt; break; }
    }
  } else return 0;
  a[4].b = v.b; a[4].t = v.t;
  for (i = 5; i < y + 3; i++) { a[i].b = 0; a[i].t = NIL; }
  return 1;
}
/* Closes the variables from slot `from` on, none of which may be one to be closed with a call. */
static int shut(uint8_t *vm, uint32_t from) {
  Up *ups = PTR(Up, 312);
  if (AT(uint64_t, 144) || (PHASE == 1 && NOPEN && ups[OPEN[NOPEN - 1]].idx >= from)) return 0;
  for (; NOPEN && ups[OPEN[NOPEN - 1]].idx >= from; NOPEN--) { Up *u = ups + OPEN[NOPEN - 1]; u->v = STACK[u->idx]; u->thr = NONE; }
  return 1;
}
STEP(step_close) { (void)y; (void)z; if (!shut(vm, (uint32_t)(V(x) - STACK))) return 0; FRAMES[NFRAMES - 1].flags &= (uint8_t)~8; return 1; }
/* `...` in `y` registers from `x` on, or all and the top behind them for -1. */
STEP(step_dots) {
  Val *to = V(x);
  Fr *fr = FRAMES + NFRAMES - 1;
  Val *from = STACK + fr->base - fr->nvar;
  uint32_t n = y == NONE ? fr->nvar : y;
  (void)z;
  if ((uint64_t)(to - STACK) + n > AT(uint64_t, 16)) return 0;
  for (uint32_t i = 0; i < n; i++) if (i < fr->nvar) to[i] = from[i]; else { to[i].b = 0; to[i].t = NIL; }
  if (y == NONE) TOP = (uint64_t)(to - STACK) + n;
  return 1;
}
/* The start of a function with `...`: its registers move above the arguments. Gives its code, which goes on at `x`. */
STEP(step_dots_first) {
  Fr *fr = FRAMES + NFRAMES - 1;
  Hot *h = HOT + PTR(Clo, 288)[fr->cl].proto;
  uint32_t np = h->params, n = fr->nvar, extra = n > np ? n - np : 0, nb = extra ? fr->base + n : fr->base;
  Val *s = STACK;
  (void)y; (void)z;
  if (h->flags & 2 || nb > AT(uint64_t, 16)) return 0;
  if (extra) for (uint32_t i = 0; i < np; i++) { s[nb + i] = s[fr->base + i]; s[fr->base + i].b = 0; s[fr->base + i].t = NIL; }
  s[nb + np].b = 0; s[nb + np].t = NIL;
  fr->base = nb; fr->nvar = extra; fr->pc = x;
  return h->entry;
}
#define CALL_AT (&AT(uint64_t, 688 + 115 * 8))
#define STRS (&AT(Strs, 5888))
/* The `y` values from `x` on as one string, in `x`. */
STEP(step_join) {
  Val *v = V(x);
  uint64_t *c = CALL_AT;
  (void)z;
  if (y > 5 || PHASE == 2) return 0;
  /* As in the older versions: larger whole numbers are for the interpreter, which knows how they are written. */
  c[2] = y | 8;
  for (uint32_t i = 0; i < y; i++) { if (v[i].t == INT) c[2] |= 16u << i; else if (v[i].t != STR) return 0; c[3 + i] = v[i].b; }
  c[1] = (uint64_t)((intptr_t)STRS - (intptr_t)c);
  loop_join(c);
  if (!c[0]) return 0;
  v->b = c[0]; v->t = STR;
  return 1;
}
static double number_of(const Val *v) { double d; if (v->t == INT) return (double)(int64_t)v->b; memcpy(&d, &v->b, 8); return d; }
static uint32_t give(Val *to, uint32_t t, uint64_t b) { to->b = b; to->t = t; return 1; }
static uint32_t give_f(Val *to, double d) { uint64_t b; memcpy(&b, &d, 8); return give(to, FLT, b); }
#define NUMBERS (a->t - INT <= 1 && b->t - INT <= 1)
#define INTS (a->t == INT && b->t == INT)
#define STEP2(name) static uint32_t name(uint8_t *vm, uint32_t x, uint32_t y, uint32_t z) { Val *a = V(y), *b = V(z), *to = V(x); (void)vm;
/* The same for Luau's vectors, see `vec_do`. `Vm.web_code` puts the number of their metatable where processors have `VM_FROM_AT`. */
static uint32_t vec_step(uint8_t *vm, uint32_t op, const Val *a, uint32_t n, Val *to) {
  uint64_t args[6], r[2];
  if (n > 3) return 0;
  for (uint32_t i = 0; i < n; i++) { args[i * 2] = a[i].b; args[i * 2 + 1] = a[i].t; }
  return vec_do(vm, op, n, AT(uint32_t, 688 + 113 * 8), args, r) ? give(to, (uint32_t)r[1], r[0]) : 0;
}
static uint32_t vec_two(uint8_t *vm, uint32_t op, const Val *a, const Val *b, Val *to) { Val v[2] = { *a, *b }; return vec_step(vm, 16 + op, v, 2, to); }
STEP2(step_vadd) return NUMBERS ? INTS ? 0 : give_f(to, number_of(a) + number_of(b)) : vec_two(vm, 0, a, b, to); }
STEP2(step_vsub) return NUMBERS ? INTS ? 0 : give_f(to, number_of(a) - number_of(b)) : vec_two(vm, 1, a, b, to); }
STEP2(step_vmul) return NUMBERS ? INTS ? 0 : give_f(to, number_of(a) * number_of(b)) : vec_two(vm, 2, a, b, to); }
STEP2(step_vdiv) return NUMBERS ? give_f(to, number_of(a) / number_of(b)) : vec_two(vm, 5, a, b, to); }
/* `x` = field `z` of the vector or table `y`. */
STEP(step_part) {
  Val *a = V(y), *k = V(z);
  if (a->t == TAB) return step_get(vm, x, (uint32_t)(uintptr_t)(PTR(Table, 336) + a->b), z);
  if (a->t != UDATA_TAG || k->t != STR || k->b - 1 > 255) return 0;
  const uint8_t *u = PTR(uint8_t, 5840) + a->b * 64;
  uint32_t c = (uint32_t)(k->b - 1) | 32;
  if (*(const uint32_t *)u != 0x7EC || c < 'x' || c > 'z') return 0;
  float f;
  memcpy(&f, u + 8 + (c - 'x') * 4, 4);
  return give_f(V(x), f);
}
/* What gives a minus zero in the older versions is left to the interpreter, and so is a zero as divisor. */
STEP2(step_mod)
  if (INTS) {
    int64_t p = (int64_t)a->b, q = (int64_t)b->b;
    if (q <= 0) return 0;
    if (!((uint64_t)(p | q) >> 32)) return give(to, INT, (uint32_t)p % (uint32_t)q);
    p %= q;
    return give(to, INT, (uint64_t)(p < 0 ? p + q : p));
  }
  return NUMBERS ? give_f(to, opp_math(12, number_of(a), number_of(b))) : 0;
}
STEP2(step_mod_old) if (INTS || !NUMBERS) return step_mod(vm, x, y, z); double p = number_of(a), q = number_of(b); return give_f(to, p - __builtin_floor(p / q) * q); }
STEP2(step_idiv)
  if (a->t == UDATA_TAG || b->t == UDATA_TAG) return vec_two(vm, 6, a, b, to);
  if (!INTS || (int64_t)b->b <= 0) return 0;
  int64_t p = (int64_t)a->b, q = (int64_t)b->b;
  return give(to, INT, (uint64_t)(p / q - (p % q < 0)));
}
STEP2(step_pow) return NUMBERS ? give_f(to, number_of(b) == 2 ? number_of(a) * number_of(a) : opp_math(10, number_of(a), number_of(b))) : 0; }
/* As `Vm.pow_k`. */
STEP2(step_pow_k) double n = NUMBERS ? number_of(a) : 0; return NUMBERS ? give_f(to, number_of(b) == 0.5 ? __builtin_sqrt(n) : n * n * n) : 0; }
STEP2(step_and) return INTS ? give(to, INT, a->b & b->b) : 0; }
STEP2(step_or) return INTS ? give(to, INT, a->b | b->b) : 0; }
STEP2(step_xor) return INTS ? give(to, INT, a->b ^ b->b) : 0; }
STEP2(step_shl) return INTS && b->b < 64 ? give(to, INT, a->b << b->b) : 0; }
STEP2(step_shr) return INTS && b->b < 64 ? give(to, INT, a->b >> b->b) : 0; }
STEP2(step_not) (void)b; return a->t == INT ? give(to, INT, ~a->b) : 0; }
STEP2(step_minus) if (a->t == UDATA_TAG) return vec_step(vm, 28, a, 1, to); return a->t == FLT ? give(to, FLT, a->b ^ (uint64_t)1 << 63) : a->t == INT && a->b ? give(to, INT, 0 - a->b) : 0; }
/* Comparisons give 1 for false and 2 for true. `z` = 1 for <=. */
STEP(step_less) {
  Val *a = V(x), *b = V(y);
  if (a->t == STR && b->t == STR) {
    Ent *p = PTR(Ent, 5888) + a->b, *q = PTR(Ent, 5888) + b->b;
    uint64_t n = p->len < q->len ? p->len : q->len;
    int r = n ? memcmp(PTR(uint8_t, 5912) + p->off, PTR(uint8_t, 5912) + q->off, n) : 0;
    if (!r) r = p->len < q->len ? -1 : p->len > q->len;
    return 1 + (z ? r <= 0 : r < 0);
  }
  if (!NUMBERS) return 0;
  for (int i = 0; i < 2; i++) { Val *v = i ? b : a; if (v->t == INT && v->b + ((uint64_t)1 << 53) > (uint64_t)1 << 54) return 0; }
  return 1 + (z ? number_of(a) <= number_of(b) : number_of(a) < number_of(b));
}
STEP(step_same) {
  Val *a = V(x), *b = V(y);
  if (a->t == UDATA_TAG && b->t == UDATA_TAG) { Val v[2] = { *a, *b }, r; return vec_step(vm, 32, v, 2, &r) ? 1 + (uint32_t)r.b : 0; }
  if (a->t == UDATA_TAG || b->t == UDATA_TAG) return 0;
  /* Luau asks `__eq` about a table and itself, too. */
  if (z && a->t == TAB && a->t == b->t && PTR(Table, 336)[a->b].meta) return 0;
  if (NUMBERS && !INTS) return step_less(vm, x, y, 1) == 0 ? 0 : 1 + (number_of(a) == number_of(b));
  if (a->t != b->t) return 1;
  if (a->t <= TRUE || a->b == b->b) return 2;
  if (a->t == TAB && (PTR(Table, 336)[a->b].meta || PTR(Table, 336)[b->b].meta)) return 0;
  return 1;
}
/* `v` cut to 32 bits, as `Vm.need_bits`; 0 if it is no whole number. */
static int bits_of(const Val *v, uint32_t *to) {
  if (v->t == INT) { *to = (uint32_t)v->b; return 1; }
  if (v->t != INT + 1) return 0;
  double d = number_of(v);
  if (!(d > -0x1p53 && d < 0x1p53) || d != (double)(int64_t)d) return 0;
  *to = (uint32_t)(int64_t)d;
  return 1;
}
/* Function `op` of Luau's `bit32`: as `Vm.l_bit`. */
static uint32_t luau_bit(Val *f, uint32_t op, uint32_t n) {
  const Val *a = f + 1;
  uint32_t x, v = 0;
  if (!bits_of(a, &x)) return 0;
  if (op == 1 || op == 3 || op == 4 || op == 5) {
    for (uint32_t i = 1; i < n; i++) { if (!bits_of(a + i, &v)) return 0; x = op == 3 ? x | v : op == 5 ? x ^ v : x & v; }
    if (op == 4) { f->b = 0; f->t = x ? TRUE : FALSE; return 1; }
    return give(f, INT, x);
  }
  if (op == 2) return give(f, INT, ~x);
  if (op == 6) return give(f, INT, __builtin_bswap32(x));
  if (op == 7) return give(f, INT, x ? (uint32_t)__builtin_clz(x) : 32);
  if (op == 8) return give(f, INT, x ? (uint32_t)__builtin_ctz(x) : 32);
  const Val *k = a + (op == 12 ? 2 : 1);
  if (n < (op == 12 ? 3 : 2) || k->t != INT || (op == 12 && !bits_of(a + 1, &v))) return 0;
  int64_t c = (int64_t)k->b;
  if (c < 0 || c > 31) return 0;
  switch (op) {
  case 0: return give(f, INT, (uint32_t)((int32_t)x >> c));
  case 11: return give(f, INT, x << c);
  case 14: return give(f, INT, x >> c);
  case 10: return give(f, INT, (uint32_t)(x << c | x >> (-c & 31)));
  case 13: return give(f, INT, (uint32_t)(x >> c | x << (-c & 31)));
  }
  int64_t w = 1;
  if (n > (op == 12 ? 3 : 2)) { if (k[1].t != INT) return 0; w = (int64_t)k[1].b; }
  if (w < 1 || w > 32 || c + w > 32) return 0;
  uint32_t mask = (uint32_t)(((uint64_t)1 << w) - 1);
  return give(f, INT, op == 12 ? (x & ~(mask << c)) | (v & mask) << c : x >> c & mask);
}
/* The same for numbers in a `buffer`: as `Vm.l_buffer`. */
static uint32_t luau_buffer(uint8_t *vm, Val *f, uint32_t op, uint32_t n, uint32_t want) {
  static const uint8_t kinds[26] = { [6] = 7, 8, 2, 4, 0, [12] = 3, 5, 1, [17] = 7, 8, 2, 4, 0, [23] = 3, 5, 1 }, sizes[9] = { 1, 1, 2, 2, 4, 4, 0, 4, 8 };
  if (f[1].t != UDATA_TAG) return 0;
  uint8_t *u = PTR(uint8_t, 5840) + f[1].b * 64;
  if (*(uint32_t *)u != 0xB) return 0;
  uint64_t len = *(uint64_t *)(u + 16);
  if (op == 4) return want == 1 ? give(f, INT, len) : 0;
  if (op < 6 || op == 11 || op == 15 || op == 16 || op == 22 || n < 2 || f[2].t != INT) return 0;
  uint32_t kind = kinds[op];
  uint64_t at = f[2].b;
  if (at > len || len - at < sizes[kind]) return 0;
  uint8_t *p = (uint8_t *)(uintptr_t)*(uint64_t *)(u + 8) + at;
  if (op < 15) {
    if (want != 1) return 0;
    switch (kind) {
    case 0: return give(f, INT, (uint64_t)(int64_t)*(int8_t *)p);
    case 1: return give(f, INT, *p);
    case 2: { int16_t v; memcpy(&v, p, 2); return give(f, INT, (uint64_t)(int64_t)v); }
    case 3: { uint16_t v; memcpy(&v, p, 2); return give(f, INT, v); }
    case 4: { int32_t v; memcpy(&v, p, 4); return give(f, INT, (uint64_t)(int64_t)v); }
    case 5: { uint32_t v; memcpy(&v, p, 4); return give(f, INT, v); }
    case 7: { float v; memcpy(&v, p, 4); return give_f(f, v); }
    default: { double v; memcpy(&v, p, 8); return give_f(f, v); }
    }
  }
  if (n < 3 || want > 1) return 0;
  if (kind >= 7) {
    if (f[3].t - INT > 1) return 0;
    double d = number_of(f + 3);
    if (kind == 7) { float v = (float)d; memcpy(p, &v, 4); } else memcpy(p, &d, 8);
  } else {
    uint32_t v;
    if (!bits_of(f + 3, &v)) return 0;
    memcpy(p, &v, sizes[kind]);
  }
  if (want) give(f, NIL, 0);
  return 1;
}
/* Some of Luau's own functions, by the numbers from `N_LUAU` = 240 on. */
static uint32_t luau_native(uint8_t *vm, Val *f, uint32_t id, uint32_t n, uint32_t want) {
  if (id >= 338) return id < 352 && want == 1 ? vec_step(vm, id - 338, f + 1, n, f) : 0;
  if (id >= 312) return id < 338 ? luau_buffer(vm, f, id - 312, n, want) : 0;
  if (want != 1) return 0;
  if (id >= 297) return luau_bit(f, id - 297, n);
  const Val *a = f + 1;
  if (id == 244) return a->t < 12 && a->t != UDATA_TAG ? give(f, STR, AT(uint64_t, 688 + (135 + a->t) * 8)) : 0;
  if (a->t - INT > 1) return 0;
  double d = number_of(a);
  switch (id - 261) {
  case 0: {
    if (n < 3 || a[1].t - INT > 1 || a[2].t - INT > 1) return 0;
    double low = number_of(a + 1), high = number_of(a + 2);
    if (!(low <= high)) return 0;
    *f = d < low ? a[1] : *a;
    if (number_of(f) > high) *f = a[2];
    return 1;
  }
  case 16: {
    if (a->t == INT) return give(f, INT, a->b);
    double low = __builtin_trunc(d), rest = d - low;
    low += rest >= 0.5 ? 1 : rest <= -0.5 ? -1 : 0;
    return low && low > -0x1p52 && low < 0x1p52 ? give(f, INT, (uint64_t)(int64_t)low) : 0;
  }
  case 17: return give(f, INT, d > 0 ? 1 : d < 0 ? (uint64_t)-1 : 0);
  }
  return 0;
}
/* The built-in function at `x` with `y` arguments, for `z` results: the plain cases of those that programs call most. */
STEP(step_native) {
  Val *f = V(x), *a = f + 1, *b = f + 2;
  if (f->t != NAT || !y || z > 4) return 0;
  uint32_t id = (uint32_t)f->b;
  if (id == 43) {
    if (y != 2 || z || a->t != TAB) return 0;
    Val k;
    Table *t = PTR(Table, 336) + a->b;
    if (!step_len(vm, (uint32_t)(uintptr_t)&k, (uint32_t)(uintptr_t)a, 0)) return 0;
    k.b++;
    return step_set(vm, (uint32_t)(uintptr_t)t, (uint32_t)(uintptr_t)&k, (uint32_t)(uintptr_t)b);
  }
  if (id == 9 || id == 5) {
    if (a->t != TAB || z < 1 || (id == 9 && PTR(Table, 336)[a->b].meta)) return 0;
    Val t = *a;
    give(f, NAT, id == 9 ? 8 : 136);
    if (z > 1) f[1] = t;
    if (z > 2) give(f + 2, id == 9 ? NIL : INT, 0);
    if (z > 3) give(f + 3, NIL, 0);
    return 1;
  }
  if (id == 18) {
    if (y != 2 || z > 1 || a->t != TAB || b->t != TAB) return 0;
    Table *t = PTR(Table, 336) + a->b;
    if (t->meta || t->mark == BLACK || t->bits & 4 || !(PTR(Table, 336)[b->b].absent & 4)) return 0;
    t->meta = (uint32_t)b->b;
    if (z) *f = *a;
    return 1;
  }
  if (id >= 240) return luau_native(vm, f, id, y, z);
  if (z != 1) return 0;
  switch (id) {
  case 21: return a->t < 12 && a->t != UDATA_TAG ? give(f, STR, AT(uint64_t, 688 + (135 + a->t) * 8)) : 0;
  case 15: return y == 2 && a->t == TAB && !PTR(Table, 336)[a->b].meta ? step_get(vm, x, (uint32_t)(uintptr_t)(PTR(Table, 336) + a->b), (uint32_t)(uintptr_t)b) : 0;
  case 46: {
    Val k, v;
    if (y != 1 || a->t != TAB || !step_len(vm, (uint32_t)(uintptr_t)&k, (uint32_t)(uintptr_t)a, 0) || !k.b) return 0;
    Table *t = PTR(Table, 336) + a->b;
    if (k.b > slots(t)) return 0;
    v = elem(t, k.b - 1);
    Val nil = { 0, NIL, 0 };
    if (!step_set(vm, (uint32_t)(uintptr_t)t, (uint32_t)(uintptr_t)&k, (uint32_t)(uintptr_t)&nil)) return 0;
    *f = v;
    return 1;
  }
  case 24: case 31: case 36: {
    if (a->t != STR) return 0;
    Ent *e = PTR(Ent, 5888) + a->b;
    int64_t len = e->len, i = 1, j = len;
    if (id == 31) return give(f, INT, (uint64_t)len);
    if (y > 1) { if (b->t != INT) return 0; i = (int64_t)b->b; }
    const uint8_t *d = PTR(uint8_t, 5912) + e->off;
    if (id == 24) return y < 3 && i >= 1 && i <= len ? give(f, INT, d[i - 1]) : 0;
    if (y > 2) { if (b[1].t != INT) return 0; j = (int64_t)b[1].b; }
    if (y > 3 || y < 2 || PHASE == 2 || i < -len || j < -len) return 0;
    if (i < 0) i += len + 1; else if (!i) i = 1;
    if (j < 0) j += len + 1; else if (j > len) j = len;
    uint64_t r = text_id(STRS, d + (i > j ? 0 : i - 1), i > j ? 0 : (uint64_t)(j - i + 1));
    return r ? give(f, STR, r) : 0;
  }
  case 25: return y == 1 && a->t == INT && a->b < 256 ? give(f, STR, a->b + 1) : 0;
  case 20:
    /* `VM_BASEMETA`: a type's metatable. Bit 128 says that it has no `__tostring`. */
    if (a->t == STR) return PTR(Table, 336)[AT(uint32_t, 580 + STR * 4)].absent & 128 ? give(f, STR, a->b) : 0;
    if (a->t != INT || AT(uint32_t, 580 + INT * 4)) return 0;
    { Val v = *a; if (!step_join(vm, (uint32_t)(uintptr_t)&v, 1, 0)) return 0; *f = v; return 1; }
  }
  if (a->t - INT > 1) return 0;
  double d = number_of(a);
  switch (id) {
  case 49: return a->t == INT ? give(f, INT, (int64_t)a->b < 0 ? 0 - a->b : a->b) : give(f, FLT, a->b << 1 >> 1);
  case 50: case 51:
    if (a->t == INT) return give(f, INT, a->b);
    d = id == 50 ? __builtin_ceil(d) : __builtin_floor(d);
    return d > -9007199254740992.0 && d < 9007199254740992.0 ? give(f, INT, (uint64_t)(int64_t)d) : 0;
  case 52: case 53: {
    Val m = *a;
    for (uint32_t i = 2; i <= y; i++) {
      Val *w = f + i;
      if (w->t - INT > 1) return 0;
      if (m.t == INT && w->t == INT) { if (id == 52 ? (int64_t)w->b > (int64_t)m.b : (int64_t)w->b < (int64_t)m.b) m = *w; continue; }
      double p = number_of(&m), q = number_of(w);
      if (w->t != m.t && (p > 0x1p53 || p < -0x1p53 || q > 0x1p53 || q < -0x1p53)) return 0;
      /* As `Vm.in_place`: which one it is of two that are equal, or with a nan, depends on the version. */
      if (AT(uint64_t, 688 + 112 * 8) ? !(id == 52 ? q < p : p < q) : id == 52 ? p < q : q < p) m = *w;
    }
    *f = m;
    return 1;
  }
  case 58: return give_f(f, __builtin_sqrt(d));
  case 59: case 60: case 61: case 62: case 63: return give_f(f, opp_math(id - 59, d, 0));
  case 57: return give_f(f, opp_math(6, d, 0));
  }
  return 0;
}
/* The Lua function with code at `v`, if it has room. */
static Hot *callee(uint8_t *vm, const Val *v) {
  if (v->t != FN) return NULL;
  uint32_t p = PTR(Clo, 288)[v->b].proto;
  return p >> 31 ? NULL : HOT + p;
}
/* Calls what is at `x` with all values up to the top, for `y` results; `z` is where the caller goes on. Gives the function's code. */
STEP(step_call) {
  Val *f = V(x);
  uint32_t at = (uint32_t)(f - STACK), n = (uint32_t)(TOP - at - 1);
  Hot *h = callee(vm, f);
  if (!h || !h->entry || n > 250 || at + 1 + n > AT(uint64_t, 16) || NFRAMES >= AT(uint64_t, 24)) return 0;
  for (uint32_t i = n; i < h->params; i++) { f[1 + i].b = 0; f[1 + i].t = NIL; }
  Fr *fr = FRAMES + NFRAMES++;
  fr[-1].pc = z;
  *fr = (Fr){ at, at + 1, h->code, (uint32_t)f->b, h->k, n, (int32_t)y, 0, 0, 0, 0, 0, 0, 0 };
  return h->entry;
}
/* Returns the `y` values from `x` on, or all up to the top for -1, to a call in Lua code. Gives the code there, or 1. */
STEP(step_return) {
  Val *v = V(x), *s = STACK;
  Fr *fr = FRAMES + NFRAMES - 1;
  if (fr->cont || (z && !shut(vm, fr->base))) return 0;
  uint32_t n = y == NONE ? (uint32_t)(TOP - (uint64_t)(v - s)) : y;
  Val *to = s + fr->func;
  for (uint32_t i = 0; i < n; i++) to[i] = v[i];
  if (fr->want < 0) TOP = fr->func + n;
  else for (uint32_t i = n; i < (uint32_t)fr->want; i++) { to[i].b = 0; to[i].t = NIL; }
  NFRAMES--;
  uint32_t at = PTR(uint32_t, 504)[fr[-1].pc];
  return at ? at : 1;
}
/* The same instead of the running function, with `y` arguments, or -1 for all up to the top. `z`: its variables are closed. 1 if it has no code. */
STEP(step_tail) {
  Val *f = V(x), *s = STACK;
  Fr *fr = FRAMES + NFRAMES - 1;
  uint32_t n = y == NONE ? (uint32_t)(TOP - (uint64_t)(f - s) - 1) : y;
  if (f->t == NAT && !fr->cont && !z && f->b != 5 && f->b != 9 && step_native(vm, x, n, 1)) return step_return(vm, x, 1, 0);
  Hot *h = callee(vm, f);
  if (!h || n > 250 || fr->func + 1 + n > AT(uint64_t, 16)) return 0;
  if (z && !shut(vm, fr->base)) return 0;
  Val *to = s + fr->func;
  for (uint32_t i = 0; i <= n; i++) to[i] = f[i];
  for (uint32_t i = n; i < h->params; i++) { to[1 + i].b = 0; to[1 + i].t = NIL; }
  fr->base = fr->func + 1; fr->pc = h->code; fr->cl = (uint32_t)to->b; fr->kb = h->k; fr->nvar = n; fr->flags = 1; fr->ext = 0;
  if (!fr->cont) fr->cdst = 0;
  return h->entry ? h->entry : 1;
}
/* Where the numbers of the upvalues of the next new closure go, `x` of them. */
STEP(step_closure) {
  (void)y; (void)z;
  if (PHASE == 2 || FULL || !NCLOS_FREE) return 0;
  Clo *c = PTR(Clo, 288) + PTR(uint32_t, 528)[NCLOS_FREE - 1];
  return c->cap < x ? 0 : (uint32_t)(uintptr_t)c->up;
}
/* 1 more than the open upvalue for stack slot `x`. */
STEP(step_capture) {
  (void)y; (void)z;
  Up *ups = PTR(Up, 312);
  uint32_t *open = OPEN;
  uint64_t i = NOPEN;
  for (; i; i--) {
    uint32_t at = ups[open[i - 1]].idx;
    if (at == x) return open[i - 1] + 1;
    if (at < x) break;
  }
  if (NOPEN == AT(uint64_t, 128) || !AT(uint64_t, 560)) return 0;
  uint32_t u = PTR(uint32_t, 552)[--AT(uint64_t, 560)];
  ups[u] = (Up){ { 0, NIL, 0 }, x, AT(uint32_t, 576), BORN, 1, 0 };
  FRESH += 40;
  memmove(open + i + 1, open + i, (size_t)(NOPEN++ - i) * 4);
  open[i] = u;
  return u + 1;
}
/* `x` = that closure, with `y` upvalues, of function `z`. */
STEP(step_made) {
  uint32_t id = PTR(uint32_t, 528)[--NCLOS_FREE];
  Clo *c = PTR(Clo, 288) + id;
  c->n = y; c->proto = z; c->mark = 0; c->live = 1; c->traced = 0; c->pasted = 0;
  FRESH += 64;
  V(x)->b = id; V(x)->t = FN;
  return 1;
}
typedef uint32_t Whole(uint8_t *, uint32_t, uint32_t, uint32_t);
/* For numbers from 100 on one of these, else what loops call. */
uint64_t opp_w_at(uint32_t which) {
  static Whole *const all[] = { step_get, step_set, step_table, step_list, step_len, step_next, step_method, step_tail, step_return, step_call, step_closure, step_capture, step_made,
    step_native, step_join, step_dots, step_dots_first, step_close, step_less, step_same, step_mod, step_idiv, step_pow, step_and, step_or, step_xor, step_shl, step_shr, step_not, step_minus, step_mod_old, step_pow_k, step_vadd, step_vsub, step_vmul, step_vdiv, step_part };
  return which < 100 ? opp_b_at(which) : (uint64_t)(uintptr_t)all[which - 100];
}
