/* What compiled functions call for whole instructions of Lua, at the state's own addresses, with the layouts of lua/jit.blood ("Where things
   are"). Each gives 0 if the interpreter has to do it: then nothing has changed. */
typedef struct { uint64_t b; uint32_t t, _; } Val;
typedef struct { uint32_t func, base, pc, cl, kb, nvar; int32_t want; uint32_t cdst, saved, nret; uint8_t kind, cont, flags, ext; } Fr;
typedef struct { uint32_t *up; uint64_t n, cap; uint32_t proto; uint8_t mark, live, traced, pasted; } Clo;
typedef struct { Val v; uint32_t idx, thr; uint8_t mark, live, fixed; } Up;
typedef struct { uint32_t code, ncode, k, nk, entry, heat, misses; uint8_t params, stack, flags; } Hot;
_Static_assert(sizeof(Val) == 16 && sizeof(Fr) == 44 && sizeof(Up) == 32 && sizeof(Hot) == 32, "as in lua/vm.blood");
enum { NIL, FALSE, TRUE, INT, FLT, STR, TAB, FN, NAT };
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
/* `x` = what table `y` has for the key at `z`, or the tables that its `__index` leads to. */
STEP(step_get) {
  Table *t = (Table *)(uintptr_t)y, *tabs = PTR(Table, 336);
  Val k = *V(z), *to = V(x);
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
  Val k = *V(y), v = *V(z);
  if (t->mark == BLACK || wide(t, &v)) return 0;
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
  if (v->t == STR) n = PTR(Ent, 4608)[v->b].len;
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
/* The same instead of the running function, with `y` arguments, or -1 for all up to the top. `z`: its variables are closed. 1 if it has no code. */
STEP(step_tail) {
  Val *f = V(x), *s = STACK;
  Fr *fr = FRAMES + NFRAMES - 1;
  uint32_t n = y == NONE ? (uint32_t)(TOP - (uint64_t)(f - s) - 1) : y;
  Hot *h = callee(vm, f);
  if (!h || n > 250 || fr->func + 1 + n > AT(uint64_t, 16)) return 0;
  if (z) {
    Up *ups = PTR(Up, 312);
    if (PHASE == 1 && NOPEN && ups[OPEN[NOPEN - 1]].idx >= fr->base) return 0;
    for (; NOPEN && ups[OPEN[NOPEN - 1]].idx >= fr->base; NOPEN--) { Up *u = ups + OPEN[NOPEN - 1]; u->v = s[u->idx]; u->thr = NONE; }
  }
  Val *to = s + fr->func;
  for (uint32_t i = 0; i <= n; i++) to[i] = f[i];
  for (uint32_t i = n; i < h->params; i++) { to[1 + i].b = 0; to[1 + i].t = NIL; }
  fr->base = fr->func + 1; fr->pc = h->code; fr->cl = (uint32_t)to->b; fr->kb = h->k; fr->nvar = n; fr->flags = 1; fr->ext = 0;
  if (!fr->cont) fr->cdst = 0;
  return h->entry ? h->entry : 1;
}
/* Returns the `y` values from `x` on, or all up to the top for -1, to a call in Lua code. Gives the code there, or 1. */
STEP(step_return) {
  Val *v = V(x), *s = STACK;
  Fr *fr = FRAMES + NFRAMES - 1;
  (void)z;
  if (fr->cont) return 0;
  uint32_t n = y == NONE ? (uint32_t)(TOP - (uint64_t)(v - s)) : y;
  Val *to = s + fr->func;
  for (uint32_t i = 0; i < n; i++) to[i] = v[i];
  if (fr->want < 0) TOP = fr->func + n;
  else for (uint32_t i = n; i < (uint32_t)fr->want; i++) { to[i].b = 0; to[i].t = NIL; }
  NFRAMES--;
  uint32_t at = PTR(uint32_t, 504)[fr[-1].pc];
  return at ? at : 1;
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
  static Whole *const all[] = { step_get, step_set, step_table, step_list, step_len, step_next, step_method, step_tail, step_return, step_call, step_closure, step_capture, step_made };
  return which < 100 ? opp_b_at(which) : (uint64_t)(uintptr_t)all[which - 100];
}
