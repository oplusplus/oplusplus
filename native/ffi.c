/* LuaJIT's ffi: memory, calls of C functions, and Lua functions that C can call. See lua/ffi.blood.
   Part of capi.c, as a callback asks the interpreter in the same way as a C module does; and what comes before the calls also of web/web.c. */
#ifndef OPP_WEB
#include <errno.h>
#endif

/* As in lua/ffi.blood. */
enum { I8 = 1, U8, I16, U16, I32, U32, I64, F32, F64, BOOL };

uint64_t opp_f_new(uint64_t n, uint64_t align) {
  void *p = NULL;
#ifndef _WIN32
  if (align > 16) { if (posix_memalign(&p, align, n ? n : 1)) return 0; memset(p, 0, n); return (uint64_t)(uintptr_t)p; }
#endif
  (void)align;
  p = calloc(1, n ? n : 1);
  return (uint64_t)(uintptr_t)p;
}
#define READ(T) { T x; memcpy(&x, p, sizeof x); return (uint64_t)x; }
uint64_t opp_f_peek(uint64_t at, uint32_t kind) {
  const void *p = (const void *)(uintptr_t)at;
  switch (kind) {
    case I8: READ(int8_t) case U8: READ(uint8_t) case I16: READ(int16_t) case U16: READ(uint16_t)
    case I32: READ(int32_t) case U32: READ(uint32_t)
    case F32: { float x; double d; uint64_t r; memcpy(&x, p, 4); d = x; memcpy(&r, &d, 8); return r; }
    case BOOL: { uint8_t x; memcpy(&x, p, 1); return x != 0; }
    default: READ(uint64_t)
  }
}
void opp_f_poke(uint64_t at, uint32_t kind, uint64_t v) {
  static const uint8_t size[] = { 0, 1, 1, 2, 2, 4, 4, 8, 4, 8, 1 };
  if (kind == F32) { double d; float x; memcpy(&d, &v, 8); x = (float)d; v = 0; memcpy(&v, &x, 4); }
  memcpy((void *)(uintptr_t)at, &v, size[kind]);
}
void opp_f_copy(uint64_t to, uint64_t from, uint64_t n) { if (n) memmove((void *)(uintptr_t)to, (void *)(uintptr_t)from, n); }
void opp_f_fill(uint64_t to, uint64_t n, int32_t c) { if (n) memset((void *)(uintptr_t)to, c, n); }
void opp_f_write(uint64_t to, const uint8_t *s, uint64_t n) { if (n) memcpy((void *)(uintptr_t)to, s, n); }
uint64_t opp_f_strlen(uint64_t at) { return strlen((const char *)(uintptr_t)at); }

uint64_t opp_f_single(uint64_t x) { double d; float f; uint32_t r; memcpy(&d, &x, 8); f = (float)d; memcpy(&r, &f, 4); return r; }
uint64_t opp_f_double(uint64_t x) { double d; float f; memcpy(&f, &x, 4); d = f; memcpy(&x, &d, 8); return x; }

/* What a `string.buffer` has; see lua/buffer.blood. Those that can run out of memory give 0 then, and the others 1. */
typedef struct { uint8_t *text; uint64_t cap, read, end; } Buf;
#define B Buf *b = (Buf *)(uintptr_t)at
uint64_t opp_b_new(void) { return (uint64_t)(uintptr_t)calloc(1, sizeof(Buf)); }
void opp_b_clear(uint64_t at) { B; free(b->text); memset(b, 0, sizeof *b); }
void opp_b_free(uint64_t at) { opp_b_clear(at); free((void *)(uintptr_t)at); }
uint64_t opp_b_room(uint64_t at, uint64_t n) {
  B;
  if (b->cap - b->end >= n) return 1;
  /* What was read makes room, unless it is too little to be worth it. */
  if (b->read > b->cap / 8) {
    memmove(b->text, b->text + b->read, b->end - b->read);
    b->end -= b->read;
    b->read = 0;
    if (b->cap - b->end >= n) return 1;
  }
  uint64_t cap = b->cap ? b->cap : 32;
  if (n > 0x7fffff00 || b->end + n > 0x7fffff00) return 0;
  while (cap - b->end < n) cap *= 2;
  uint8_t *p = realloc(b->text, cap);
  if (!p) return 0;
  b->text = p;
  b->cap = cap;
  return 1;
}
uint64_t opp_b_put(uint64_t at, const uint8_t *s, uint64_t n) {
  B;
  if (b->cap - b->end < n && !opp_b_room(at, n)) return 0;
  if (n) memcpy(b->text + b->end, s, n);
  b->end += n;
  return 1;
}
uint64_t opp_b_from(uint64_t at, uint64_t from, uint64_t n) { return opp_b_put(at, (const uint8_t *)(uintptr_t)from, n); }
static uint64_t put_int(uint64_t at, int64_t x) {
  char t[40];
  int i = sizeof t;
  /* Numbers are doubles there, and shown with 14 digits. */
  if (x >= 100000000000000 || x <= -100000000000000) return opp_b_put(at, (uint8_t *)t, (uint64_t)snprintf(t, sizeof t, "%.14g", (double)x));
  uint64_t u = x < 0 ? 0 - (uint64_t)x : (uint64_t)x;
  do t[--i] = (char)('0' + u % 10); while (u /= 10);
  if (x < 0) t[--i] = '-';
  return opp_b_put(at, (uint8_t *)t + i, sizeof t - (uint64_t)i);
}
uint64_t opp_b_skip(uint64_t at, int64_t n) {
  B;
  if (n < 0) return 0;
  b->read = (uint64_t)n < b->end - b->read ? b->read + (uint64_t)n : b->end;
  if (b->read == b->end) b->read = b->end = 0;
  return 1;
}
uint64_t opp_b_reset(uint64_t at) { B; b->read = b->end = 0; return 1; }
/* The same for compiled loops: the arguments are c[1] and so on, and the result goes to c[0]. */
static void loop_put(uint64_t *c) { c[0] = opp_b_from(c[1], c[2], c[3]); }
static void loop_int(uint64_t *c) { c[0] = put_int(c[1], (int64_t)c[2]); }
static void loop_skip(uint64_t *c) { c[0] = opp_b_skip(c[1], (int64_t)c[2]); }
static void loop_reset(uint64_t *c) { c[0] = opp_b_reset(c[1]); }
/* `Strs` and `StrEnt` of lua/strs.blood, with a `Vec` as its address, length and capacity; `Bytes` is one of bytes since Blood 0.0.30. */
typedef struct { uint64_t off; uint32_t len, hash, next; uint8_t mark, live, word; } Ent;
#define STR_COST 32
typedef struct { uint64_t *at, len, cap; } Holes;
typedef struct { Ent *ents; uint64_t nents, most; uint8_t *blob; uint64_t end, room; uint32_t *buckets; uint64_t nbuckets, e; uint32_t free; uint64_t count, fresh, limit, dead; Holes *holes; uint64_t nholes, h; uint8_t born; uint64_t *copies, ncopies, o, *dropped, ndropped, r; } Strs;
/* The string with the `n` bytes at `d`. As `Strs.intern`, but 0 if a new one needs more memory or a collection, which are for
   the interpreter: compiled loops have addresses in there. `d` may be the free end of the pool already. */
static uint64_t text_id(Strs *s, const uint8_t *d, uint64_t n) {
  if (n == 1) return d[0] + 1u;
  const uint64_t mul = 0x9E3779B97F4A7C15u;
  uint64_t h = n * mul, w;
  if (n >= 8) {
    uint64_t i = 0;
    if (n >= 32) {
      /* Four parts at once, as hash_bytes. */
      uint64_t a[4] = { h, h + mul, h ^ mul, ~h }, v[4];
      for (; i + 32 <= n; i += 32) {
        memcpy(v, d + i, 32);
        for (int k = 0; k < 4; k++) { a[k] = (a[k] ^ v[k]) * mul; a[k] ^= a[k] >> 32; }
      }
      h = (a[0] ^ a[1]) * mul; h ^= h >> 32;
      h = (h ^ a[2]) * mul; h ^= h >> 32;
      h = (h ^ a[3]) * mul; h ^= h >> 32;
    }
    for (; i + 8 <= n; i += 8) { memcpy(&w, d + i, 8); h = (h ^ w) * mul; h ^= h >> 32; }
    memcpy(&w, d + n - 8, 8); h = (h ^ w) * mul;
  } else if (n > 4) {
    uint32_t x, y; memcpy(&x, d, 4); memcpy(&y, d + n - 4, 4); h = (h ^ (x | (uint64_t)y << 32)) * mul;
  }
  if (n > 4) h ^= h >> 48 << 32;
  else {
    /* Same reversible short-string hash as hash_bytes and Gen.short_sub. */
    uint32_t x = 0;
    if (n == 4) memcpy(&x, d, 4);
    else if (n) x = d[0] | d[n / 2] << 8 | d[n - 1] << 16;
    x = (x ^ (uint32_t)n) * 0x9e3779b9u;
    x = (x ^ (x >> 16)) * 0x85ebca6bu;
    h = (uint64_t)(x ^ (x >> 16)) << 32;
  }
  uint32_t id = s->buckets[(h >> 32) & (s->nbuckets - 1)];
  for (; id; id = s->ents[id].next) {
    Ent *e = s->ents + id;
    if (e->hash == (uint32_t)(h >> 32) && e->len == n && (n <= 4 || !memcmp(s->blob + e->off, d, n))) { if (s->born) e->mark = s->born; return id; }
  }
  if (s->fresh + n + STR_COST > s->limit || s->count >= s->nbuckets || (!s->free && s->nents >= s->most)) return 0;
  Holes *hole = n < s->nholes && s->holes[n].len ? &s->holes[n] : NULL;
  if (!hole && s->room - s->end < n) return 0;
  uint64_t off = hole ? hole->at[--hole->len] : s->end;
  if (n && s->blob + off != d) memcpy(s->blob + off, d, n);
  if (hole) s->dead -= n; else s->end += n;
  s->fresh += n + STR_COST;
  s->count++;
  id = s->free;
  if (id) s->free = s->ents[id].next; else id = (uint32_t)s->nents++;
  uint32_t *slot = &s->buckets[(h >> 32) & (s->nbuckets - 1)];
  s->ents[id] = (Ent){ .off = off, .len = (uint32_t)n, .hash = (uint32_t)(h >> 32), .next = *slot, .mark = s->born, .live = 1 };
  *slot = id;
  return id;
}
/* The one with the `c[2]` bytes at `c[1]`; the pool is `c[3]` bytes from `c`. */
static void loop_text(uint64_t *c) { c[0] = text_id((Strs *)((char *)c + (int64_t)c[3]), (const uint8_t *)(uintptr_t)c[1], c[2]); }
/* `string.char` of the `c[2]` whole numbers from `c[3]` on; 0 if one is no byte. The pool is `c[1]` bytes from `c`. */
static void loop_chars(uint64_t *c) {
  Strs *s = (Strs *)((char *)c + (int64_t)c[1]);
  uint8_t t[8];
  uint64_t n = c[2];
  c[0] = 0;
  for (uint64_t i = 0; i < n; i++) { if (c[3 + i] > 255) return; t[i] = (uint8_t)c[3 + i]; }
  c[0] = text_id(s, t, n);
}
/* Strings and numbers joined: `c[2]` & 7 of them from `c[3]` on. Of its other bits, 8 is for numbers of up to 14 digits, 16 << i says
   that number i is a whole one, and 1024 << i that it is a float, only with 8. The pool is `c[1]` bytes from `c`. As `Vm.concat`. */
static void loop_join(uint64_t *c) {
  Strs *s = (Strs *)((char *)c + (int64_t)c[1]);
  uint64_t n = c[2] & 7, old = c[2] & 8, end = s->end;
  /* Two strings are often the same two as before: `JOINS` of `Vm.area` knows, and `c` is `CALL` there. */
  uint64_t *was = c + (147 - 115) + ((c[3] * 31 + c[4]) & 63) * 2, both = (c[2] | 8) == 10 ? c[3] << 32 | c[4] : 0;
  if (both && *was == both) { c[0] = was[1]; if (s->born) s->ents[c[0]].mark = s->born; return; }
  c[0] = 0;
  for (uint64_t i = 0; i < n; i++) {
    uint64_t v = c[3 + i], len;
    const uint8_t *from;
    char t[40];
    if (c[2] & (16u | 1024u) << i) {
      uint64_t k = sizeof t, neg = v >> 63, u = neg ? 0 - v : v, dot = 0;
      if (c[2] & 1024u << i) {
        /* A decimal number with up to 14 digits that is nearest to this float is what %.14g gives. */
        double x, ten = 1; memcpy(&x, &v, 8); x = neg ? -x : x;
        if (!(x < 1e14) || (x < 1e-4 && v)) return;
        for (;; ten *= 10, dot++) {
          if (dot == 7) return;
          u = (uint64_t)(x * ten + 0.5);
          if (u < 100000000000000 && (double)u / ten == x) break;
        }
      } else if (old && u >= 100000000000000) return;
      for (uint64_t left = dot; left; left--) { t[--k] = (char)('0' + u % 10); u /= 10; }
      if (dot) t[--k] = '.';
      do t[--k] = (char)('0' + u % 10); while (u /= 10);
      if (neg) t[--k] = '-';
      from = (uint8_t *)t + k; len = sizeof t - k;
    } else { from = s->blob + s->ents[v].off; len = s->ents[v].len; }
    if (s->room - end < len) return;
    if (len) memcpy(s->blob + end, from, len);
    end += len;
  }
  if (end - s->end > 0x40000000) return;
  c[0] = text_id(s, s->blob + s->end, end - s->end);
  if (both && c[0]) { was[0] = both; was[1] = c[0]; }
}
/* String `c[2]` `c[3]` times; the pool is `c[1]` bytes from `c`. */
static void loop_rep(uint64_t *c) {
  Strs *s = (Strs *)((char *)c + (int64_t)c[1]);
  uint64_t len = s->ents[c[2]].len, n = (int64_t)c[3] > 0 ? c[3] : 0, room = s->room - s->end;
  c[0] = 0;
  if (room > 0x40000000) room = 0x40000000;
  if (len && n > room / len) return;
  uint8_t *to = s->blob + s->end;
  const uint8_t *from = s->blob + s->ents[c[2]].off;
  if (len == 1) memset(to, *from, n);
  else if (len) for (uint64_t i = 0; i < n; i++) memcpy(to + i * len, from, len);
  c[0] = text_id(s, to, len * n);
}
/* `Table` and `Node` of lua/table.blood. */
typedef struct { uint64_t kb, vb; uint32_t next; uint8_t kt, vt; } Node;
typedef struct { void *arr; uint64_t len, cap; Node *nodes; uint64_t nnodes, ncap; uint32_t n, last_free, meta; uint8_t absent, mark, live, bits; } Table;
/* t[k] = v without a metatable, as `Table.set`, for a key that is an object or a whole number: table `c[2]` of those `c[1]` bytes from `c`, key
   `c[3]`, value `c[4]`, and their types in `c[5]`. 0 if there is no room, or if
   another key would have to move, which is so in large tables only: loops may have its address. 2 for a number that belongs in the list. */
static void loop_key(uint64_t *c) {
  Table *t = *(Table **)((char *)c + (int64_t)c[1]) + c[2];
  uint8_t kt = (uint8_t)c[5], vt = (uint8_t)(c[5] >> 8);
  Node *a = t->nodes, *home, *f = NULL;
  uint64_t mask = t->nnodes - 1;
  c[0] = 2;
  if (kt == 3 && c[3] - 1 <= (t->bits & 2 ? t->len * 2 - t->bits / 8 : t->len)) return;
  c[0] = 0;
  if (!t->nnodes) return;
  t->absent = 0;
#define HOME(k) (((k) * 0x9E3779B97F4A7C15u >> 32) & mask)
  home = a + HOME(c[3]);
  for (Node *x = home;; x = a + x->next) {
    if (x->kb == c[3] && x->kt == kt) { x->vb = c[4]; x->vt = vt; c[0] = 1; return; }
    if (x->next == UINT32_MAX) break;
  }
  /* A cleared entry keeps its key, as loops may have its address: the new one goes after it, like after a live one. */
  if (home->kt) {
    if (mask >= 64 && a + HOME(home->kb) != home) return; /* SMALL_HASH */
#undef HOME
    while (t->last_free && !f) if (!a[--t->last_free].kt) f = a + t->last_free;
    if (!f) return;
    f->next = home->next;
    home->next = (uint32_t)(f - a);
    home = f;
  }
  home->kb = c[3]; home->vb = c[4]; home->kt = kt; home->vt = vt;
  c[0] = 1;
}
/* The number that the `c[2]` bytes at `c[1]` say: a float if `c[3]`, else an integer. NaN or INT64_MIN if they are not simply that.
   Up to 15 digits and a division are exact enough to give the nearest float. */
static void loop_num(uint64_t *c) {
  static const double ten[] = { 1, 1e1, 1e2, 1e3, 1e4, 1e5, 1e6, 1e7, 1e8, 1e9, 1e10, 1e11, 1e12, 1e13, 1e14, 1e15 };
  const uint8_t *p = (const uint8_t *)(uintptr_t)c[1], *e = p + c[2];
  int64_t m = 0; uint32_t digits = 0, part = 0, dot = 0, neg = 0;
  c[0] = c[3] ? 0x7ff8000000000000u : (uint64_t)1 << 63;
#define SPACE(x) ((x) == ' ' || ((x) >= 9 && (x) <= 13))
  while (p < e && SPACE(*p)) p++;
  while (p < e && SPACE(e[-1])) e--;
#undef SPACE
  if (p < e && (*p == '-' || *p == '+')) neg = *p++ == '-';
  for (; p < e; p++) {
    if (*p == '.' && !dot) { dot = 1; continue; }
    if (*p < '0' || *p > '9' || ++digits > 15) return;
    m = m * 10 + (*p - '0'); part += dot;
  }
  if (!digits || dot != c[3]) return;
  if (!dot) { if (m || !neg) c[0] = (uint64_t)(neg ? -m : m); return; } /* "-0" is a float in Luau. */
  double v = (double)m / ten[part];
  if (neg) v = -v;
  memcpy(c, &v, 8);
}
/* `string.upper` if `c[3]`, or else `string.lower`, of string `c[2]`. */
static void loop_case(uint64_t *c) {
  Strs *s = (Strs *)((char *)c + (int64_t)c[1]);
  const Ent *e = s->ents + c[2];
  /* `restrict` and a fixed length, so that the compiler does many bytes at once. */
  uint8_t *restrict to = s->blob + s->end, first = c[3] ? 'a' : 'A';
  const uint8_t *restrict from = s->blob + e->off;
  uint32_t n = e->len;
  c[0] = 0;
  uint32_t i = 0;
  while (i < n && (uint8_t)(from[i] - first) >= 26) i++;
  if (i == n) { c[0] = c[2]; if (s->born) s->ents[c[2]].mark = s->born; return; }
  if (s->room - s->end < n) return;
  for (i = 0; i < n; i++) { uint8_t x = from[i]; to[i] = x ^ (uint8_t)(((uint8_t)(x - first) < 26) << 5); }
  c[0] = text_id(s, to, n);
}
/* `tonumber` of the text at `c[1]` with `c[2]` bytes: `c[4]` is the type of a whole number and `c[5]` that of a float. Then
   `c[4]` is the result's, or 0 if the interpreter has to do it, as for whole floats if `c[6]`. */
static void loop_tonumber(uint64_t *c) {
  c[3] = 0; loop_num(c);
  if (c[0] != (uint64_t)1 << 63) return;
  c[3] = 1; loop_num(c);
  double v; memcpy(&v, c, 8);
  c[4] = v != v || (c[6] && v == (double)(int64_t)v) ? 0 : c[5];
}
/* Whether `x` is of class `%cl`, as `in_class` of lua/pattern.blood. */
static int in_class(int x, int cl) {
  int low = cl | 32, r, digit = x >= '0' && x <= '9', alpha = (x | 32) >= 'a' && (x | 32) <= 'z';
  if (low < 'a' || low > 'z') return x == cl;
  switch (low) {
    case 'a': r = alpha; break;
    case 'd': r = digit; break;
    case 's': r = x == ' ' || (x >= 9 && x <= 13); break;
    case 'w': r = alpha || digit; break;
    case 'l': r = x >= 'a' && x <= 'z'; break;
    case 'u': r = x >= 'A' && x <= 'Z'; break;
    case 'c': r = x < 32 || x == 127; break;
    case 'g': r = x > 32 && x < 127; break;
    case 'p': r = x > 32 && x < 127 && !alpha && !digit; break;
    case 'x': r = digit || ((x | 32) >= 'a' && (x | 32) <= 'f'); break;
    case 'z': r = x == 0; break;
    default: return x == cl;
  }
  return cl >= 'a' ? r : !r;
}
/* Whether the pattern is one class or set, which takes one byte. */
static int is_one(const uint8_t *p, uint64_t m) {
  if (m == 2 && p[0] == '%') return p[1] != 'b' && p[1] != 'f' && !(p[1] >= '0' && p[1] <= '9');
  if (m < 3 || p[0] != '[') return 0;
  uint64_t i = p[1] == '^' ? 2 : 1;
  do {
    if (i >= m) return 0;
    if (p[i++] == '%' && i < m) i++;
  } while (i < m && p[i] != ']');
  return i + 1 == m;
}
static int matches_one(int x, const uint8_t *p, uint64_t m) {
  if (p[0] == '%') return in_class(x, p[1]);
  uint64_t i = 1, end = m - 1;
  int sense = 1;
  if (p[i] == '^') { sense = 0; i++; }
  while (i < end) {
    if (p[i] == '%') { if (in_class(x, p[i + 1])) return sense; i += 2; }
    else if (i + 2 < end && p[i + 1] == '-') { if (p[i] <= x && x <= p[i + 2]) return sense; i += 3; }
    else { if (p[i] == x) return sense; i++; }
  }
  return !sense;
}
/* `Step` and `Plan` of lua/pattern.blood: patterns as `Plan.translate` leaves them. */
enum { P_OPEN, P_PLACE, P_CLOSE, P_LAST, P_BALANCE, P_EDGE, P_SAME, P_ONE, P_MANY, P_FEW, P_MAYBE };
typedef struct { uint64_t set; uint16_t next; uint8_t op, kind, c, d, low; } Step;
typedef struct { Step *steps; uint64_t n, a; uint64_t *sets; uint64_t nsets, b, key, first; uint32_t tries; uint8_t ready; } Plan;
#define PLANS 128
#define UNSURE 256
#define ANYWHERE (~(uint64_t)0)
/* A match of the `len` bytes at `s`. Lengths of captures are -1 for one that is open and -2 for a place. `bad` is set for what the
   interpreter has to do, as it gives an error there. */
typedef struct { const uint8_t *s; uint64_t len; const Plan *g; int bad; uint32_t depth, opens; uint64_t level, from[32]; int64_t cap[32]; } Matching;
static inline int fits_step(const Plan *g, const Step *x, uint8_t c) {
  if (x->kind == 0) return x->c == c;
  return x->kind == 1 || (g->sets[x->set + (c >> 6)] >> (c & 63) & 1);
}
static int in_plan(const Plan *g, uint64_t set, uint8_t c) { return g->sets[set + (c >> 6)] >> (c & 63) & 1; }
static int64_t go_on(Matching *m, uint64_t si, uint64_t k);
static int64_t or_back(Matching *m, uint64_t si, uint64_t k) {
  uint64_t level = m->level;
  uint32_t opens = m->opens;
  int64_t r = go_on(m, si, k);
  if (r < 0) {
    m->level = level;
    for (uint32_t shut = opens & ~m->opens, l = 0; shut; shut >>= 1, l++) if (shut & 1) m->cap[l] = -1;
    m->opens = opens;
  }
  return r;
}
/* `Match.go_on`: the end of the match from `si` on with the steps from `k` on, or -1. */
static int64_t go_on(Matching *m, uint64_t si, uint64_t k) {
  const Plan *g = m->g;
  const uint8_t *s = m->s;
  uint64_t len = m->len, n = g->n;
  int64_t r;
  if (++m->depth > 200) { m->bad = 1; goto no; }
  while (k < n) {
    const Step *x = g->steps + k++;
    switch (x->op) {
    case P_ONE:
      if (si >= len || !fits_step(g, x, s[si])) goto no;
      si++;
      break;
    case P_MANY: {
      uint64_t i = si, low = si + x->low;
      if (x->kind == 1) i = len; else while (i < len && fits_step(g, x, s[i])) i++;
      if (i < low) goto no;
      if (k == n) { si = i; goto yes; }
      for (;; i--) {
        if (x->next == UNSURE || (i < len && s[i] == x->next)) { r = or_back(m, i, k); if (r >= 0 || m->bad) goto out; }
        if (i == low) goto no;
      }
    }
    case P_FEW:
      for (;; si++) {
        if (x->next == UNSURE || (si < len && s[si] == x->next)) { r = or_back(m, si, k); if (r >= 0 || m->bad) goto out; }
        if (si >= len || !fits_step(g, x, s[si])) goto no;
      }
    case P_MAYBE:
      if (si < len && fits_step(g, x, s[si])) { r = or_back(m, si + 1, k); if (r >= 0 || m->bad) goto out; }
      break;
    case P_OPEN: case P_PLACE:
      if (m->level >= 32) { m->bad = 1; goto no; }
      m->from[m->level] = si;
      m->cap[m->level] = x->op == P_PLACE ? -2 : -1;
      if (x->op == P_OPEN) m->opens |= 1u << m->level;
      m->level++;
      break;
    case P_CLOSE: {
      uint64_t l = m->level;
      while (l && m->cap[l - 1] != -1) l--;
      if (!l) { m->bad = 1; goto no; }
      m->cap[l - 1] = (int64_t)(si - m->from[l - 1]);
      m->opens &= ~(1u << (l - 1));
      break;
    }
    case P_LAST:
      if (si != len) goto no;
      goto yes;
    case P_BALANCE: {
      uint64_t i = si, deep = 1;
      if (si >= len || s[si] != x->c) goto no;
      while (++i < len) {
        if (s[i] == x->d) { if (!--deep) break; } else if (s[i] == x->c) deep++;
      }
      if (i >= len) goto no;
      si = i + 1;
      break;
    }
    case P_EDGE:
      if (in_plan(g, x->set, si ? s[si - 1] : 0) || !in_plan(g, x->set, si < len ? s[si] : 0)) goto no;
      break;
    default: {
      uint64_t l = (uint64_t)x->c - '1';
      if (l >= m->level || m->cap[l] == -1) { m->bad = 1; goto no; }
      /* A place has no text: the interpreter knows what comes of that. */
      if (m->cap[l] < 0) { m->bad = 1; goto no; }
      uint64_t size = (uint64_t)m->cap[l];
      if (len - si < size || memcmp(s + m->from[l], s + si, size)) goto no;
      si += size;
    }
    }
  }
yes:
  r = (int64_t)si;
  goto out;
no:
  r = -1;
out:
  m->depth--;
  return r;
}
/* The end of the first match from `*si` on, which is where it begins then, or -1. */
static int64_t find_from(Matching *m, uint64_t *si, int anchor) {
  const Plan *g = m->g;
  uint64_t i = *si;
  for (;; i++) {
    if (!anchor && g->first != ANYWHERE) {
      const Step *x = g->steps + g->first;
      if (i >= m->len) return -1;
      if (x->kind == 0) {
        const uint8_t *q = memchr(m->s + i, x->c, m->len - i);
        if (!q) return -1;
        i = (uint64_t)(q - m->s);
      } else { while (i < m->len && !fits_step(g, x, m->s[i])) i++; if (i == m->len) return -1; }
    }
    m->level = m->opens = m->depth = 0;
    int64_t e = go_on(m, i, 0);
    if (m->bad) return -1;
    if (e >= 0) {
      /* An unfinished capture is an error. */
      if (m->opens) { m->bad = 1; return -1; }
      *si = i;
      return e;
    }
    if (anchor || i >= m->len) return -1;
  }
}
/* The plan of string `p`, or none if it is not translated. */
static const Plan *plan_of(Strs *s, uint64_t p, int *anchor) {
  *anchor = s->ents[p].len && s->blob[s->ents[p].off] == '^';
  const Plan *g = ((Plan **)s)[-3] + p % PLANS;
  return g->ready && g->key == p * 2 + 2 + (uint64_t)*anchor ? g : NULL;
}
/* What the last match in a loop was, for `loop_got`. */
static __thread struct { uint64_t text, from, to, level, at[32]; int64_t cap[32]; } last_match;
/* Capture `i` of a match of string `text` from `si` to `e`: its bits, and the type in `*tag`, or 0 there without room. */
static uint64_t capture(Strs *s, uint64_t text, uint64_t si, uint64_t e, uint64_t level, const uint64_t *from, const int64_t *cap, uint64_t i, uint32_t *tag) {
  uint64_t at = si, n = e - si;
  if (level) {
    at = from[i];
    if (cap[i] == -2) { *tag = 3; return at + 1; }
    n = (uint64_t)cap[i];
  }
  *tag = 5;
  if (n == s->ents[text].len) return text;
  uint64_t id = text_id(s, s->blob + s->ents[text].off + at, n);
  if (!id) *tag = 0;
  return id;
}
/* `string.match` of string `c[2]` with pattern `c[3]` from place `c[4]` on; the pool is `c[1]` bytes from `c`. In `c[5]`: 1 for `string.find`,
   2 for the old versions. With an address in `c[6]` the `c[7]` results go there, as values of 16 bytes, with nil for those that
   there are not. -1 if the interpreter has to do it, with nothing done; else where the match begins, or 0. */
static void loop_match(uint64_t *c) {
  Strs *s = (Strs *)((char *)c + (int64_t)c[1]);
  Matching m;
  int anchor;
  c[0] = (uint64_t)-1;
  if (!(m.g = plan_of(s, c[3], &anchor))) return;
  uint64_t n = s->ents[c[2]].len, want = c[7], si, count = 0;
  int64_t init = (int64_t)c[4], e = -1;
  m.s = s->blob + s->ents[c[2]].off; m.len = n; m.bad = 0;
  si = init > 0 ? (uint64_t)init - 1 : init == 0 || init < -(int64_t)n ? 0 : n + (uint64_t)init;
  if (si > n && c[5] & 2) si = n;
  if (si <= n) { e = find_from(&m, &si, anchor); if (m.bad) return; }
  if (!c[6]) {
    c[0] = e < 0 ? 0 : si + 1;
    if (e < 0) return;
    last_match.text = c[2]; last_match.from = si; last_match.to = (uint64_t)e; last_match.level = m.level;
    memcpy(last_match.at, m.from, m.level * 8); memcpy(last_match.cap, m.cap, m.level * 8);
    return;
  }
  uint64_t bits[8];
  uint32_t tag[8];
  if (e >= 0) {
    if (c[5] & 1) { bits[0] = si + 1; bits[1] = (uint64_t)e; tag[0] = tag[1] = 3; count = 2; }
    for (uint64_t i = 0; i < m.level + (!m.level && !(c[5] & 1)) && count < want; i++, count++) {
      bits[count] = capture(s, c[2], si, (uint64_t)e, m.level, m.from, m.cap, i, tag + count);
      if (!tag[count]) return;
    }
  }
  for (uint64_t i = 0; i < want; i++) {
    uint64_t *to = (uint64_t *)(uintptr_t)c[6] + 2 * i;
    to[0] = i < count ? bits[i] : 0;
    *(uint32_t *)(to + 1) = i < count ? tag[i] : 0;
  }
  c[0] = e < 0 ? 0 : si + 1;
}
/* What `loop_match` or `loop_gsub` found last: its capture `c[2]`, or 0 if there is no room for that; its end for -1. */
static void loop_got(uint64_t *c) {
  uint32_t tag;
  if ((int64_t)c[2] == -1) { c[0] = last_match.to; return; }
  c[0] = capture((Strs *)((char *)c + (int64_t)c[1]), last_match.text, last_match.from, last_match.to, last_match.level, last_match.at, last_match.cap, c[2], &tag);
}
/* `string.gsub` of string `c[2]` with pattern `c[3]` and string `c[4]`, at most `c[5]` times; the pool is `c[1]` bytes from `c`, and
   `c[6]` is 2 for the old versions. The string, or 0 if the interpreter has to do it, and in `c[7]` how often. */
static void loop_gsub(uint64_t *c) {
  Strs *s = (Strs *)((char *)c + (int64_t)c[1]);
  Matching m;
  int anchor;
  c[0] = 0;
  if (!(m.g = plan_of(s, c[3], &anchor))) return;
  uint64_t n = s->ents[c[2]].len, rn = s->ents[c[4]].len, end = s->end, done = 0, si = 0, times = 0, room = s->room;
  int64_t max = (int64_t)c[5], last = -1;
  const uint8_t *r = s->blob + s->ents[c[4]].off;
  m.s = s->blob + s->ents[c[2]].off; m.len = n; m.bad = 0;
#define ADD(from, size) do { uint64_t z = (size); if (room - end < z) return; if (z) memcpy(s->blob + end, (from), z); end += z; } while (0)
  while ((int64_t)times < max) {
    uint64_t at = si;
    int64_t e = find_from(&m, &at, anchor);
    if (m.bad) return;
    if (e < 0) break;
    if (e == last) { if (at >= n) break; si = at + 1; last = -1; if (anchor) break; continue; }
    times++;
    ADD(m.s + done, at - done);
    for (uint64_t i = 0; i < rn;) {
      const uint8_t *q = memchr(r + i, '%', rn - i);
      uint64_t k = q ? (uint64_t)(q - r) : rn;
      ADD(r + i, k - i);
      if (k == rn) break;
      uint8_t d = k + 1 < rn ? r[k + 1] : 0;
      i = k + 2;
      if (d == '%') ADD("%", 1);
      else if (d == '0' || (d == '1' && !m.level)) ADD(m.s + at, (uint64_t)e - at);
      else if (d >= '1' && d <= '9' && (uint64_t)(d - '1') < m.level && m.cap[d - '1'] >= 0) ADD(m.s + m.from[d - '1'], (uint64_t)m.cap[d - '1']);
      else return;
    }
    done = (uint64_t)e;
    /* As `Vm.after_match`. */
    if (c[6] & 2 && (uint64_t)e == at) { si = done + 1; last = -1; } else { si = done; last = c[6] & 2 ? -1 : e; }
    if (si > n || anchor) break;
  }
  c[7] = times;
  last_match.to = times;
  if (!times) { c[0] = c[2]; return; }
  ADD(m.s + done, n - done);
  if (end - s->end > 0x40000000) return;
  c[0] = text_id(s, s->blob + s->end, end - s->end);
}
/* `string.find` of string `c[3]` in string `c[2]` from place `c[4]` on, without patterns, or with a 4 in `c[5]` for one of a
   single class: the start, or 0 if it is not there, and the end
   in `c[2]`. -1 if the pattern has magic characters and `c[5]` has no 1; with an 8 there `loop_match` has a try. With a 2 in `c[5]` as in the old versions. */
static void loop_find(uint64_t *c) {
  Strs *s = (Strs *)((char *)c + (int64_t)c[1]);
  const uint8_t *t = s->blob + s->ents[c[2]].off, *p = s->blob + s->ents[c[3]].off;
  uint64_t n = s->ents[c[2]].len, m = s->ents[c[3]].len;
  int64_t init = (int64_t)c[4];
  c[0] = (uint64_t)-1;
  int one = 0;
  if (!(c[5] & 1))
    for (uint64_t i = 0; i < m; i++) if (p[i] && strchr("^$*+?.([%-", p[i])) {
      if (!(c[5] & 4) || !is_one(p, m)) {
        /* Loops take the end from the length of the pattern. */
        if (!(c[5] & 8)) return;
        c[6] = 0;
        loop_match(c);
        c[2] = last_match.to;
        return;
      }
      one = 1;
      break;
    }
  uint64_t at = init > 0 ? (uint64_t)init - 1 : init == 0 || init < -(int64_t)n ? 0 : n + (uint64_t)init;
  c[0] = 0;
  if (at > n) { if (!(c[5] & 2)) return; at = n; }
  if (one) {
    for (; at < n; at++) if (matches_one(t[at], p, m)) { c[0] = at + 1; c[2] = at + 1; return; }
    return;
  }
  if (!m) { c[0] = at + 1; c[2] = at; return; }
  for (; m <= n - at; at++) {
    const uint8_t *q = memchr(t + at, p[0], n - at - m + 1);
    if (!q) return;
    at = (uint64_t)(q - t);
    if (!memcmp(q, p, m)) { c[0] = at + 1; c[2] = at + m; return; }
  }
}
/* The strings of list `c[2]` of those `c[1]` bytes from `c`, with string `c[3]` (or nothing, for 0) between them; the pool is `c[4]`
   bytes from `c`. Only a list with no hash part or metatable and nothing but strings; 0 for another, and when there is no room. */
static void loop_concat(uint64_t *c) {
  Table *t = *(Table **)((char *)c + (int64_t)c[1]) + c[2];
  Strs *s = (Strs *)((char *)c + (int64_t)c[4]);
  uint64_t end = s->end, sep = c[3] ? s->ents[c[3]].len : 0;
  c[0] = 0;
  if (t->meta || t->nnodes) return;
  for (uint64_t i = 0; i < t->n; i++) {
    uint64_t id;
    if (t->bits & 2) { uint64_t q = ((uint64_t *)t->arr)[i]; if (q >> 47 != 0x1fff5) return; id = q & 0x7fffffffffff; }
    else { uint64_t *v = (uint64_t *)t->arr + 2 * i; if ((uint32_t)v[1] != 5) return; id = v[0]; }
    uint64_t len = s->ents[id].len, more = i ? sep : 0;
    if (s->room - end < more + len) return;
    if (more) memcpy(s->blob + end, s->blob + s->ents[c[3]].off, more);
    end += more;
    if (len) memcpy(s->blob + end, s->blob + s->ents[id].off, len);
    end += len;
  }
  if (end - s->end > 0x40000000) return;
  c[0] = text_id(s, s->blob + s->end, end - s->end);
}
/* `string.format(c[3], ...)` with the values from `c[4]` on, `c[2]` & 7 of them, for a format with nothing but text, `%%`, `%s` and,
   for whole numbers, `%d`, `%x` and `%X` with a `0` and a width below 100, and `%q` for strings without control characters other
   than newlines. Of the other bits of `c[2]`, 8 is for numbers of up to 14 digits and 16 << i says that value i is a number and not
   a string. Else 0, and when there is no room. The pool is `c[1]` bytes from `c`. */
static void loop_format(uint64_t *c) {
  Strs *s = (Strs *)((char *)c + (int64_t)c[1]);
  uint64_t n = c[2] & 7, old = c[2] & 8, end = s->end, used = 0, at = s->ents[c[3]].off, stop = at + s->ents[c[3]].len;
  c[0] = 0;
  while (at < stop) {
    const uint8_t *p = s->blob + at, *q = memchr(p, '%', stop - at);
    uint64_t len = q ? (uint64_t)(q - p) : stop - at;
    if (s->room - end < len) return;
    if (len) memcpy(s->blob + end, p, len);
    end += len;
    at += len;
    if (!q) break;
    uint64_t width = 0, zero = 0;
    if (++at == stop) return;
    if (s->blob[at] == '%') { if (s->room == end) return; s->blob[end++] = '%'; at++; continue; }
    if (s->blob[at] == '0') { zero = 1; at++; }
    for (int i = 0; i < 2 && at < stop && s->blob[at] >= '0' && s->blob[at] <= '9'; i++) width = width * 10 + s->blob[at++] - '0';
    if (at == stop || used == n) return;
    uint8_t how = s->blob[at++];
    uint64_t number = c[2] & 16u << used, v = c[4 + used++], more, neg = 0;
    const uint8_t *from;
    uint8_t t[24];
    if (how == 'q') {
      /* A string without control characters other than newlines, which all modes write the same. */
      if (number || zero || width) return;
      from = s->blob + s->ents[v].off; more = s->ents[v].len;
      if (s->room - end < 2 * more + 2) return;
      s->blob[end++] = '"';
      for (uint64_t i = 0; i < more; i++) {
        uint8_t b = from[i];
        if ((b < 32 && b != '\n') || b == 127) return;
        if (b == '"' || b == '\\' || b == '\n') s->blob[end++] = '\\';
        s->blob[end++] = b;
      }
      s->blob[end++] = '"';
      continue;
    }
    if (number) {
      uint64_t k = sizeof t, base = how == 'x' || how == 'X' ? 16 : 10;
      if (how != 's' && how != 'd' && base == 10) return;
      neg = base == 10 && v >> 63;
      uint64_t u = neg ? 0 - v : v;
      if (how == 's' && old && u >= 100000000000000) return;
      do t[--k] = (how == 'X' ? "0123456789ABCDEF" : "0123456789abcdef")[u % base]; while (u /= base);
      from = t + k; more = sizeof t - k;
    } else {
      if (how != 's' || zero || width) return;
      from = s->blob + s->ents[v].off; more = s->ents[v].len;
    }
    if (how == 's' && (zero || width)) return;
    uint64_t pad = width > more + neg ? width - more - neg : 0;
    if (s->room - end < more + neg + pad) return;
    if (!zero) { memset(s->blob + end, ' ', pad); end += pad; }
    if (neg) s->blob[end++] = '-';
    if (zero) { memset(s->blob + end, '0', pad); end += pad; }
    if (more) memcpy(s->blob + end, from, more);
    end += more;
  }
  if (end - s->end > 0x40000000) return;
  c[0] = text_id(s, s->blob + s->end, end - s->end);
}
/* `tonumber(c[2], c[3])` for a string that is a number in that base and has no more than 47 bits: the number, and 3, its tag, in
   `c[4]`. Else `INT64_MIN` and 0. The pool is `c[1]` bytes from `c`. */
static void loop_base(uint64_t *c) {
  Strs *s = (Strs *)((char *)c + (int64_t)c[1]);
  const uint8_t *p = s->blob + s->ents[c[2]].off, *e = p + s->ents[c[2]].len;
  uint64_t base = c[3], v = 0, digits = 0, neg = 0;
  c[0] = (uint64_t)1 << 63;
  c[4] = 0;
  if (base < 2 || base > 36) return;
#define SPACE(x) ((x) == ' ' || ((x) >= 9 && (x) <= 13))
  while (p < e && SPACE(*p)) p++;
  while (p < e && SPACE(e[-1])) e--;
#undef SPACE
  if (p < e && (*p == '-' || *p == '+')) neg = *p++ == '-';
  for (; p < e; p++, digits++) {
    uint64_t d = *p >= '0' && *p <= '9' ? (uint64_t)(*p - '0') : (*p | 32) >= 'a' && (*p | 32) <= 'z' ? (uint64_t)((*p | 32) - 'a' + 10) : 36;
    if (d >= base || v >= (uint64_t)1 << 47) return;
    v = v * base + d;
  }
  if (!digits) return;
  c[0] = neg ? 0 - v : v;
  c[4] = 3;
}
/* `ffi.copy`: `c[3]` bytes from `c[2]` to `c[1]`; 0, so that the interpreter does it, if that is more than `c[4]`. */
static void loop_move(uint64_t *c) {
  uint64_t n = c[3];
  if (n >= 1u << 31 || n > c[4]) { c[0] = 0; return; }
  opp_f_copy(c[1], c[2], n);
  c[0] = 1;
}
/* Where C can read string `c[2]`, as `Vm.c_text`; 0 if the interpreter has to make room for that, or to free something. */
static void loop_ctext(uint64_t *c) {
  Strs *s = (Strs *)((char *)c + (int64_t)c[1]);
  uint64_t id = c[2], n = s->ents[id].len;
  c[0] = 0;
  if (id >= s->ncopies) return;
  if (!s->copies[id]) {
    if (s->ndropped || s->fresh + n > s->limit) return;
    char *p = malloc(n + 1);
    if (!p) return;
    if (n) memcpy(p, s->blob + s->ents[id].off, n);
    p[n] = 0;
    s->copies[id] = (uint64_t)(uintptr_t)p;
    s->fresh += n;
  }
  c[0] = s->copies[id];
}
/* The string of the `c[3]` bytes at address `c[2]`, or 0. */
static void loop_bytes(uint64_t *c) {
  Strs *s = (Strs *)((char *)c + (int64_t)c[1]);
  c[0] = c[2] && c[3] < 1u << 31 ? text_id(s, (const uint8_t *)(uintptr_t)c[2], c[3]) : 0;
}
/* Element or field `c[3]` of C data `c[2]`: a number in memory, of a kind that `Vm.keep_spot` has written down in `SPOTS` of `Vm.area`.
   `c[1]` is where the userdata are. `c[4]` has 1 for a field and 2 for a store, of `c[5]` with tag `c[6]`. `c[7]` is the key's tag. `c[0]` = the tag + 1, or 0. */
static void loop_spot(uint64_t *c) {
  const char *u = (const char *)(uintptr_t)(c[1] + c[2] * 64);
  uint32_t head, type;
  uint64_t at, item = !(c[4] & 1);
  if (c[7] == 4) { double d; memcpy(&d, c + 3, 8); if (!(d > -1e15 && d < 1e15)) { c[0] = 0; return; } c[3] = (uint64_t)(int64_t)d; }
  memcpy(&head, u, 4); memcpy(&at, u + 8, 8); memcpy(&type, u + 24, 4);
  c[0] = 0;
  if (head != 0xcd) return;
  uint64_t what = (uint64_t)type << 32 | (item ? 0xffffffffu : (uint32_t)c[3]);
  uint32_t place = (type * 7 + (uint32_t)what) & 63;
  uint64_t *spots = c + (310 - 115), *spot = spots + place * 2;
  if (*spot != what) { spot = spots + (place ^ 1) * 2; if (*spot != what) return; }
  uint32_t kind = spot[1] & 255;
  int64_t step = (int64_t)spot[1] >> 16;
  at += item ? c[3] * (uint64_t)step : (uint64_t)step;
  if (c[4] & 2) {
    uint64_t v = c[5];
    if (spot[1] & 256 || kind == BOOL) return;
    if (kind == F32 || kind == F64) { if (c[6] == 3) { double d = (double)(int64_t)v; memcpy(&v, &d, 8); } else if (c[6] != 4) return; }
    else if (c[6] == 4) { double d; memcpy(&d, &v, 8); if (!(d > -1e15 && d < 1e15)) return; v = (uint64_t)(int64_t)d; }
    else if (c[6] != 3) return;
    opp_f_poke(at, kind, v);
    c[0] = 1;
    return;
  }
  c[2] = opp_f_peek(at, kind);
  if (kind == BOOL) { c[0] = 2 + c[2]; c[2] = 0; } else c[0] = kind == F32 || kind == F64 ? 5 : 4;
}
/* -1, 0 or 1: the `c[2]` bytes at `c[1]` come before, are or come after the `c[4]` at `c[3]`. */
static void loop_order(uint64_t *c) {
  uint64_t n = c[2] < c[4] ? c[2] : c[4];
  int r = n ? memcmp((void *)(uintptr_t)c[1], (void *)(uintptr_t)c[3], n) : 0;
  int64_t d = r ? r : c[2] < c[4] ? -1 : c[2] > c[4];
  c[0] = (uint64_t)(d < 0 ? -1ll : d > 0);
}
/* Takes slot `c[2]` out of the list at `c[1]`, whose last is `c[3]` and whose slots have `c[4]` bytes, and puts nil at the end. */
static void loop_shift(uint64_t *c) {
  uint64_t size = c[4], at = c[2] * size, last = c[3] * size;
  char *p = (char *)(uintptr_t)c[1];
  uint64_t none[2] = { size == 8 ? ~(uint64_t)0 : 0, 0 };
  memcpy(c, p + at, size);
  memmove(p + at, p + at + size, last - at);
  memcpy(p + last, none, size);
}
/* Luau's `math.noise`: Perlin noise, in the precision that its program has (`FixMathNoisePrecision` is off there). */
static const uint8_t noise_hash[257] = {
  151, 160, 137, 91, 90, 15, 131, 13, 201, 95, 96, 53, 194, 233, 7, 225, 140, 36, 103, 30, 69, 142, 8, 99, 37, 240, 21, 10, 23, 190, 6, 148, 247,
  120, 234, 75, 0, 26, 197, 62, 94, 252, 219, 203, 117, 35, 11, 32, 57, 177, 33, 88, 237, 149, 56, 87, 174, 20, 125, 136, 171, 168, 68, 175, 74, 165,
  71, 134, 139, 48, 27, 166, 77, 146, 158, 231, 83, 111, 229, 122, 60, 211, 133, 230, 220, 105, 92, 41, 55, 46, 245, 40, 244, 102, 143, 54, 65, 25,
  63, 161, 1, 216, 80, 73, 209, 76, 132, 187, 208, 89, 18, 169, 200, 196, 135, 130, 116, 188, 159, 86, 164, 100, 109, 198, 173, 186, 3, 64, 52, 217,
  226, 250, 124, 123, 5, 202, 38, 147, 118, 126, 255, 82, 85, 212, 207, 206, 59, 227, 47, 16, 58, 17, 182, 189, 28, 42, 223, 183, 170, 213, 119, 248,
  152, 2, 44, 154, 163, 70, 221, 153, 101, 155, 167, 43, 172, 9, 129, 22, 39, 253, 19, 98, 108, 110, 79, 113, 224, 232, 178, 185, 112, 104, 218, 246,
  97, 228, 251, 34, 242, 193, 238, 210, 144, 12, 191, 179, 162, 241, 81, 51, 145, 235, 249, 14, 239, 107, 49, 192, 214, 31, 181, 199, 106, 157, 184,
  84, 204, 176, 115, 121, 50, 45, 127, 4, 150, 254, 138, 236, 205, 93, 222, 114, 67, 29, 24, 72, 243, 141, 128, 195, 78, 66, 215, 61, 156, 180, 151
};
static float noise_fade(float t) {
#pragma STDC FP_CONTRACT OFF
  return t * t * t * (t * (t * 6 - 15) + 10);
}
static float noise_mix(float t, float a, float b) {
#pragma STDC FP_CONTRACT OFF
  return a + t * (b - a);
}
static float noise_grad(int h, float x, float y, float z) {
#pragma STDC FP_CONTRACT OFF
  static const signed char way[16][3] = { { 1, 1, 0 }, { -1, 1, 0 }, { 1, -1, 0 }, { -1, -1, 0 }, { 1, 0, 1 }, { -1, 0, 1 }, { 1, 0, -1 }, { -1, 0, -1 }, { 0, 1, 1 }, { 0, -1, 1 }, { 0, 1, -1 }, { 0, -1, -1 }, { 1, 1, 0 }, { 0, -1, 1 }, { -1, 1, 0 }, { 0, -1, -1 } };
  const signed char *g = way[noise_hash[h] & 15];
  return g[0] * x + g[1] * y + g[2] * z;
}
double opp_b_noise(double x0, double y0, double z0) {
#pragma STDC FP_CONTRACT OFF
  double in[3] = { x0, y0, z0 };
  int at[3];
  float d[3];
  for (int i = 0; i < 3; i++) {
    float v = (float)in[i], low = __builtin_floorf(v);
    at[i] = (low > -2147483649.0 && low < 2147483648.0 ? (int)low : (int)(-2147483647 - 1)) & 255;
    d[i] = v - low;
  }
  const uint8_t *p = noise_hash;
  float x = d[0], y = d[1], z = d[2], u = noise_fade(x), v = noise_fade(y), w = noise_fade(z);
  int a = (p[at[0]] + at[1]) & 255, aa = (p[a] + at[2]) & 255, ab = (p[a + 1] + at[2]) & 255;
  int b = (p[at[0] + 1] + at[1]) & 255, ba = (p[b] + at[2]) & 255, bb = (p[b + 1] + at[2]) & 255;
  float la = noise_mix(u, noise_grad(aa, x, y, z), noise_grad(ba, x - 1, y, z));
  float lb = noise_mix(u, noise_grad(ab, x, y - 1, z), noise_grad(bb, x - 1, y - 1, z));
  float lc = noise_mix(u, noise_grad(aa + 1, x, y, z - 1), noise_grad(ba + 1, x - 1, y, z - 1));
  float ld = noise_mix(u, noise_grad(ab + 1, x, y - 1, z - 1), noise_grad(bb + 1, x - 1, y - 1, z - 1));
  return noise_mix(w, noise_mix(v, la, lb), noise_mix(v, lc, ld));
}
/* The same for the numbers at `c[1]` to `c[3]`. */
static void loop_noise(uint64_t *c) { double x[4]; memcpy(x, c, sizeof x); x[0] = opp_b_noise(x[1], x[2], x[3]); memcpy(c, x, 8); }
/* `math.random` of Luau for `c[1]` arguments, or from `c[2]` to `c[3]`. `c` is `CALL` of `Vm.area`, where its generator is VM_AREA + CALL * 8 - VM_RNG bytes before. As `Vm.luau_random`. */
static uint64_t loop_draw(uint64_t *rng) {
  uint64_t old = *rng;
  *rng = old * 6364136223846793005ull + 105;
  uint32_t x = (uint32_t)(((old >> 18) ^ old) >> 27), r = (uint32_t)(old >> 59);
  return (uint32_t)(x >> r | x << ((32 - r) & 31));
}
static void loop_random(uint64_t *c) {
  uint64_t *rng = c - (688 + 115 * 8 - 656) / 8;
  if (!c[1]) { uint64_t low = loop_draw(rng); double x = (double)(low | loop_draw(rng) << 32) / 18446744073709551616.0; memcpy(c, &x, 8); return; }
  c[0] = c[2] + ((c[3] - c[2] + 1) * loop_draw(rng) >> 32);
}
/* Luau's vectors, as lua/vector.blood has them, with the parts of a new one: function `op` of `vector`, or 16 and the number of an operator, or
   32 for `==`. The `n` values at `a` are pairs of bits and tag, and so is the result at `to`; 0 if the interpreter has to do it. */
typedef struct { float p[3]; } Vec3;
static float vec_dot(const float *a, const float *b) {
  float x = a[0] * b[0], y = a[1] * b[1], z = a[2] * b[2];
  x = x + y;
  return x + z;
}
static int vec_do(uint8_t *vm, uint32_t op, uint32_t n, uint32_t meta, const uint64_t *a, uint64_t *to) {
#pragma STDC FP_CONTRACT OFF
  uint8_t *uds = (uint8_t *)(uintptr_t)*(uint64_t *)(vm + 5840);
  Vec3 v[3], r;
  int is[3] = { 0, 0, 0 };
  if (!n || n > 3) return 0;
  for (uint32_t i = 0; i < n; i++) {
    uint32_t tag = (uint32_t)a[i * 2 + 1];
    if (tag == 9) {
      const uint8_t *u = uds + (a[i * 2] << 6);
      if (*(const uint32_t *)u != 0x7EC) return 0;
      memcpy(v + i, u + 8, 12);
      is[i] = 1;
    } else if (tag == 3 || tag == 4) {
      double d;
      if (tag == 3) d = (double)(int64_t)a[i * 2]; else memcpy(&d, a + i * 2, 8);
      v[i].p[0] = v[i].p[1] = v[i].p[2] = (float)d;
    } else return 0;
  }
  const float *x = v[0].p, *y = v[1].p, *z = v[2].p;
  double number = 0;
  int single = 0;
  if (op == 32) {
    if (!is[0] || !is[1]) return 0;
    to[0] = x[0] == y[0] && x[1] == y[1] && x[2] == y[2];
    to[1] = 1;
    return 1;
  } else if (op >= 16) {
    op -= 16;
    if (op <= 1 && !(is[0] && is[1])) return 0;
    if (op == 12 ? !is[0] : !(is[0] || is[1])) return 0;
    for (int i = 0; i < 3; i++) switch (op) {
      case 0: r.p[i] = x[i] + y[i]; break;
      case 1: r.p[i] = x[i] - y[i]; break;
      case 2: r.p[i] = x[i] * y[i]; break;
      case 5: r.p[i] = x[i] / y[i]; break;
      case 6: r.p[i] = (float)__builtin_floor((double)x[i] / (double)y[i]); break;
      case 12: r.p[i] = -x[i]; break;
      default: return 0;
    }
  } else if (op == 4) {
    if (n < 2 || is[0] || is[1] || is[2]) return 0;
    r.p[0] = x[0]; r.p[1] = y[0]; r.p[2] = n > 2 ? z[0] : 0;
  } else {
    static const uint8_t need[14] = { 1, 9, 1, 3, 9, 2, 2, 1, 2, 1, 1, 1, 1, 1 };
    if (op > 13 || n < need[op]) return 0;
    for (uint32_t i = 0; i < (op == 10 || op == 11 ? n : need[op]); i++) if (!is[i]) return 0;
    if (op == 8 && (n < 3 || is[2])) return 0;
    if (op == 6) { number = vec_dot(x, y); single = 1; }
    if (op == 9) { number = __builtin_sqrtf(vec_dot(x, x)); single = 1; }
    float k = op == 12 ? 1 / __builtin_sqrtf(vec_dot(x, x)) : 0;
    for (int i = 0; i < 3; i++) switch (op) {
      case 0: r.p[i] = __builtin_fabsf(x[i]); break;
      case 2: r.p[i] = (float)__builtin_ceil(x[i]); break;
      case 3: if (!(y[i] <= z[i])) return 0; r.p[i] = x[i] < y[i] ? y[i] : x[i]; if (r.p[i] > z[i]) r.p[i] = z[i]; break;
      case 5: { int j = (i + 1) % 3, l = (i + 2) % 3; float p = x[j] * y[l], q = x[l] * y[j]; r.p[i] = p - q; break; }
      case 7: r.p[i] = (float)__builtin_floor(x[i]); break;
      case 8: { float d = y[i] - x[i], m = d * z[0]; r.p[i] = z[0] == 1 ? y[i] : x[i] + m; break; }
      case 10: r.p[i] = x[i]; for (uint32_t j = 1; j < n; j++) if (r.p[i] < v[j].p[i]) r.p[i] = v[j].p[i]; break;
      case 11: r.p[i] = x[i]; for (uint32_t j = 1; j < n; j++) if (v[j].p[i] < r.p[i]) r.p[i] = v[j].p[i]; break;
      case 12: r.p[i] = x[i] * k; break;
      case 13: r.p[i] = (float)(x[i] > 0) - (float)(x[i] < 0); break;
    }
  }
  if (single) { memcpy(to, &number, 8); to[1] = 4; return 1; }
  /* As `Asm.new_box`. */
  uint64_t *boxes = (uint64_t *)(vm + 688 + 438 * 8), *fresh = (uint64_t *)(vm + 480);
  if (fresh[0] > fresh[1] || !*boxes) return 0;
  uint32_t id = ((uint32_t *)(boxes + 1))[--*boxes];
  uint8_t *u = uds + ((uint64_t)id << 6);
  *(uint32_t *)u = 0x7EC;
  memcpy(u + 8, r.p, 12);
  *(uint32_t *)(u + 20) = 0;
  *(uint32_t *)(u + 24) = meta;
  *(uint32_t *)(u + 56) = vm[501] + 256u;
  *fresh += 100;
  to[0] = id;
  to[1] = 9;
  return 1;
}
/* The same for what is from `c[1]` on: `c[0]` is `op`, and from bit 8 on `n` and from bit 32 on the metatable. That gets the result's tag, or 0, and `c[1]` its bits. */
static void loop_vec(uint64_t *c) {
  uint64_t to[2];
  c[0] = vec_do((uint8_t *)c - 688 - 115 * 8, c[0] & 255, c[0] >> 8 & 255, (uint32_t)(c[0] >> 32), c + 1, to) ? to[1] : 0;
  c[1] = to[0];
}
uint64_t opp_b_at(uint32_t which) {
  static void (*const all[])(uint64_t *) = { loop_put, loop_int, loop_skip, loop_reset, loop_text, loop_num, loop_join, loop_rep, loop_key, loop_case, loop_tonumber, loop_find, loop_concat, loop_format, loop_base, loop_chars, loop_move, loop_spot, loop_order, loop_shift, loop_match, loop_got, loop_gsub, loop_ctext, loop_bytes, loop_noise, loop_random, loop_vec };
  return (uint64_t)(uintptr_t)all[which];
}

static __thread int last_error;
int32_t opp_f_errno(int32_t set, int32_t v) { int old = last_error; if (set) last_error = v; return old; }

#ifndef OPP_WEB
/* `sig` says where each of the `n` words goes: i, an integer register; d, a floating-point one, g too, with a float; s, the stack.
   Two words after a 2 go into registers together or not at all. `kind` is I or D when both result registers are of that class.
   ARM64 has more: b, h and w are integers of 1, 2 and 4 bytes; 1 to 4 begin a struct of that many words; r is the address for a
   large result; before e, an even register; after v, variable arguments. `kind` H is a struct of floats, in up to four registers. */
#define MAX_WORDS 128
typedef struct { uint64_t fn, n, w[MAX_WORDS]; char kind, sig[2 * MAX_WORDS]; uint64_t out[4]; } Call;

#ifdef __aarch64__
/* All registers for arguments, then what comes back in them. `stack` has `size` bytes, a multiple of 16. */
typedef struct { uint64_t x[9], d[8], fn, size, *stack; } Regs;
void opp_arm_call(Regs *r);
__asm__(
  ASM_START("opp_arm_call")
  "stp x29,x30,[sp,#-32]!\nmov x29,sp\nstr x19,[sp,#16]\nmov x19,x0\nldp x9,x10,[x0,#144]\nsub sp,sp,x9\n"
  "1:\ncbz x9,2f\nsub x9,x9,#16\nadd x13,x10,x9\nldp x11,x12,[x13]\nadd x13,sp,x9\nstp x11,x12,[x13]\nb 1b\n2:\n"
  "ldp d0,d1,[x19,#72]\nldp d2,d3,[x19,#88]\nldp d4,d5,[x19,#104]\nldp d6,d7,[x19,#120]\nldp x8,x9,[x19,#64]\nldr x16,[x19,#136]\n"
  "ldp x6,x7,[x19,#48]\nldp x4,x5,[x19,#32]\nldp x2,x3,[x19,#16]\nldp x0,x1,[x19]\nblr x16\n"
  "stp x0,x1,[x19]\nstp d0,d1,[x19,#72]\nstp d2,d3,[x19,#88]\nmov sp,x29\nldr x19,[sp,#16]\nldp x29,x30,[sp],#32\nret\n");

static void do_call(Call *c) {
  Regs r = { .fn = c->fn };
  uint64_t s[2 * MAX_WORDS + 2] = { 0 }, ng = 0, nf = 0, ns = 0, k = 0;
  int group = 0, whole = 0, spill = 0, even = 0, var = 0; /* words left of a struct, its first one, not in registers, … */
  for (const char *p = c->sig; *p; p++) {
    char w = *p;
    if (w == 'v') { var = 1; continue; }
    if (w == 'e') { even = 1; continue; }
    if (w >= '1' && w <= '4') {
      int fp = p[1] == 'd' || p[1] == 'g';
      group = w - '0', whole = 1;
      if (even && !fp) ng = (ng + 1) & ~1ull;
      spill = (fp ? nf : ng) + (uint64_t)group > 8;
#ifdef _WIN32
      if (var) spill = 0; /* split between registers and the stack */
#endif
      if (spill) { if (fp) nf = 8; else ng = 8; }
      continue;
    }
    uint64_t v = c->w[k++];
    if (w == 'r') { r.x[8] = v; continue; }
    int fp = w == 'd' || w == 'g', stack = spill;
#ifdef _WIN32
    if (var) fp = 0;
#endif
#ifdef __APPLE__
    if (var) stack = 1;
#endif
    if (stack) {} else if (fp ? nf < 8 : ng < 8) { if (fp) r.d[nf++] = v; else r.x[ng++] = v; } else stack = 1;
    if (stack) {
      uint64_t size = w == 'g' || w == 'w' ? 4 : w == 'h' ? 2 : w == 'b' ? 1 : 8, align = size;
#ifdef __APPLE__
      if (!group && var) size = align = 8;
#else
      if (!group) size = align = 8;
#endif
      if (group && whole) align = even ? 16 : 8;
#ifdef __APPLE__
      if (group && whole && w == 'g' && !var) align = 4;
#endif
      ns = (ns + align - 1) & ~(align - 1);
      memcpy((char *)s + ns, &v, size);
      ns += size;
    }
    whole = 0;
    if (group && !--group) { spill = even = 0; }
  }
  r.size = (ns + 15) & ~15ull;
  r.stack = s;
  errno = last_error;
  opp_arm_call(&r);
  last_error = errno;
  if (c->kind == 'H') memcpy(c->out, r.d, 32);
  else { memcpy(c->out, r.x, 16); memcpy(&c->out[2], r.d, 16); }
}
#else
static void do_call(Call *c) {
  void *fn = (void *)(uintptr_t)c->fn;
  uint64_t s[MAX_WORDS] = { 0 }, k = 0;
  errno = last_error;
#ifdef _WIN32
  /* A variadic call has each of the first four in both kinds of register. */
  double f[4];
  for (; k < c->n; k++) s[k] = c->w[k];
  memcpy(f, s, sizeof f);
#define HEAD f[0], f[1], f[2], f[3]
#define S4(i) s[i], s[i + 1], s[i + 2], s[i + 3]
#define S16(i) S4(i), S4(i + 4), S4(i + 8), S4(i + 12)
#define GO(T) (k <= 4 ? ((T (*)(double, ...))fn)(HEAD) : k <= 8 ? ((T (*)(double, ...))fn)(HEAD, S4(4)) \
  : k <= 20 ? ((T (*)(double, ...))fn)(HEAD, S16(4)) \
  : ((T (*)(double, ...))fn)(HEAD, S16(4), S16(20), S16(36), S16(52), S16(68), S16(84), S16(100), S4(116), S4(120), S4(124)))
  if (c->kind == 'D') { double d = GO(double); memcpy(&c->out[2], &d, 8); } else c->out[0] = GO(uint64_t);
#else
  typedef struct { uint64_t w[8]; } S8;
  typedef struct { uint64_t w[32]; } S32;
  typedef struct { uint64_t w[MAX_WORDS]; } SAll;
  typedef struct { uint64_t a, b; } II;
  typedef struct { uint64_t a; double b; } ID;
  typedef struct { double a, b; } DD;
  uint64_t g[6] = { 0 }, ng = 0, nf = 0, ns = 0;
  double f[8] = { 0 };
  int both = 0;
  for (const char *p = c->sig; *p; p++) {
    char where = *p;
    if (where == '2') {
      uint64_t ints = (p[1] == 'i') + (p[2] == 'i');
      both = ng + ints <= 6 && nf + 2 - ints <= 8 ? 0 : 2;
      continue;
    }
    if (where == 'g') where = 'd';
    if (both > 0) { where = 's'; both--; }
    if (where == 'i' && ng < 6) g[ng++] = c->w[k++];
    else if (where == 'd' && nf < 8) memcpy(&f[nf++], &c->w[k++], 8);
    else s[ns++] = c->w[k++];
  }
#define HEAD g[0], g[1], g[2], g[3], g[4], g[5], f[0], f[1], f[2], f[3], f[4], f[5], f[6], f[7]
  /* A struct this big goes on the stack, which is where the words that are left belong. */
#define GO(T) (ns == 0 ? ((T (*)(uint64_t, ...))fn)(HEAD) : ns <= 8 ? ((T (*)(uint64_t, ...))fn)(HEAD, *(S8 *)s) \
  : ns <= 32 ? ((T (*)(uint64_t, ...))fn)(HEAD, *(S32 *)s) : ((T (*)(uint64_t, ...))fn)(HEAD, *(SAll *)s))
  if (c->kind == 'I') { II r = GO(II); c->out[0] = r.a; c->out[1] = r.b; }
  else if (c->kind == 'D') { DD r = GO(DD); memcpy(&c->out[2], &r, 16); }
  else { ID r = GO(ID); c->out[0] = r.a; memcpy(&c->out[2], &r.b, 8); }
#endif
  last_error = errno;
}
#endif
/* A call as machine code makes it: c[0] is the function and then what it returned, 1 to 6 are the arguments, 7 has the
   result's kind, or 0, how many arguments there are, and a bit for each that is a float. */
void opp_f_direct(uint64_t *c) {
  void *fn = (void *)(uintptr_t)c[0];
  uint64_t n = c[7] >> 8 & 255, floats = c[7] >> 16, x;
  struct { uint64_t a; double b; } r = { 0, 0 };
  errno = last_error;
#if defined(_WIN32) && !defined(__aarch64__)
  double f[6] = { 0 };
  memcpy(f, c + 1, n * 8);
  (void)floats;
  if ((c[7] & 255) == F32 || (c[7] & 255) == F64) r.b = ((double (*)(double, ...))fn)(f[0], f[1], f[2], f[3], f[4], f[5]);
  else r.a = ((uint64_t (*)(double, ...))fn)(f[0], f[1], f[2], f[3], f[4], f[5]);
#else
  uint64_t g[6] = { 0 }, ng = 0, nf = 0;
  double f[6] = { 0 };
  for (uint64_t i = 0; i < n; i++) if (floats >> i & 1) memcpy(&f[nf++], &c[1 + i], 8); else g[ng++] = c[1 + i];
#define DIRECT(T) ((T (*)(uint64_t, uint64_t, uint64_t, uint64_t, uint64_t, uint64_t, double, double, double, double, double, double))fn) \
    (g[0], g[1], g[2], g[3], g[4], g[5], f[0], f[1], f[2], f[3], f[4], f[5])
#ifdef __aarch64__
  if ((c[7] & 255) == F32 || (c[7] & 255) == F64) r.b = DIRECT(double); else r.a = DIRECT(uint64_t);
#else
  typedef struct { uint64_t a; double b; } ID;
  ID q = DIRECT(ID);
  r.a = q.a; r.b = q.b;
#endif
#endif
  last_error = errno;
  memcpy(&x, &r.b, 8);
  switch (c[7] & 255) {
    case I8: x = (uint64_t)(int8_t)r.a; break;
    case U8: x = (uint8_t)r.a; break;
    case I16: x = (uint64_t)(int16_t)r.a; break;
    case U16: x = (uint16_t)r.a; break;
    case I32: x = (uint64_t)(int32_t)r.a; break;
    case U32: x = (uint32_t)r.a; break;
    case F32: x = opp_f_double(x); break;
    case F64: break;
    case BOOL: x = (r.a & 255) != 0; break;
    default: x = r.a;
  }
  c[0] = x;
}
uint64_t opp_f_direct_at(void) { return (uint64_t)(uintptr_t)opp_f_direct; }

static __thread Call waiting;
/* What a call runs on a stack of its own, so that C can call Lua from there. */
static int run_waiting(lua_State *L) {
  Call c = waiting;
  (void)L;
  do_call(&c);
  memcpy(waiting.out, c.out, sizeof c.out);
  return 0;
}
/* Makes the call, or, to `wait`, prepares it and returns the C function that will. */
uint64_t opp_f_call(uint64_t fn, const char *sig, const uint64_t *w, uint64_t n, uint64_t *out, int32_t wait) {
  Call here, *c = wait ? &waiting : &here;
  if (n > MAX_WORDS) n = MAX_WORDS;
  c->fn = fn;
  c->n = n;
  memcpy(c->w, w, n * 8);
  c->kind = sig[0];
  snprintf(c->sig, sizeof c->sig, "%s", sig + 1);
  memset(c->out, 0, sizeof c->out);
  if (wait) return (uint64_t)(uintptr_t)run_waiting;
  do_call(c);
  memcpy(out, c->out, sizeof c->out);
  return 0;
}
void opp_f_result(uint64_t *out) { memcpy(out, waiting.out, sizeof waiting.out); }

/* Callbacks: one function for each, all that a new one needs is its number. */
#if SUPPORTED
typedef struct { uint64_t a; double b; } Back;
static Back call_back(uint64_t number, uint64_t *g, double *f, uint64_t *s) {
  Back r = { 0, 0 };
  int e = errno;
  if (!cur) { fputs("opp: C called back into Lua from outside of a call of it\n", stderr); abort(); }
  uint64_t *q = cur->r;
  q[1] = number;
  q[2] = (uint64_t)(uintptr_t)g;
  q[3] = (uint64_t)(uintptr_t)f;
  q[4] = (uint64_t)(uintptr_t)s;
  q[5] = (uint64_t)(uintptr_t)&r;
  ask(cur, C_CALLBACK);
  errno = e;
  return *(volatile Back *)&r;
}
#define EIGHT(X, a, b) X(a, b, 0) X(a, b, 1) X(a, b, 2) X(a, b, 3) X(a, b, 4) X(a, b, 5) X(a, b, 6) X(a, b, 7)
#define ALL64(X, a) EIGHT(X, a, 0) EIGHT(X, a, 1) EIGHT(X, a, 2) EIGHT(X, a, 3) EIGHT(X, a, 4) EIGHT(X, a, 5) EIGHT(X, a, 6) EIGHT(X, a, 7)
#ifdef __aarch64__
/* The registers for arguments are saved below what the caller put on the stack. */
double opp_arm_back(uint64_t number, uint64_t *g, double *f, uint64_t *s) {
  Back r = call_back(number, g, f, s);
  g[0] = r.a;
  return r.b;
}
extern char opp_arm_backs[] __asm__(SYM("opp_arm_backs"));
#define ONE(a, b, c) "mov w9,#((" #a "*8+" #b ")*8+" #c ")\nb 0b\n"
__asm__(
  ".text\n.p2align 4\n0:\nstp x29,x30,[sp,#-144]!\nmov x29,sp\n"
  "stp x0,x1,[sp,#16]\nstp x2,x3,[sp,#32]\nstp x4,x5,[sp,#48]\nstp x6,x7,[sp,#64]\nstp d0,d1,[sp,#80]\nstp d2,d3,[sp,#96]\nstp d4,d5,[sp,#112]\nstp d6,d7,[sp,#128]\n"
  "mov w0,w9\nadd x1,sp,#16\nadd x2,sp,#80\nadd x3,sp,#144\nbl " SYM("opp_arm_back") "\nldr x0,[sp,#16]\nldp x29,x30,[sp],#144\nret\n"
  ".p2align 4\n.globl " SYM("opp_arm_backs") "\n" SYM("opp_arm_backs") ":\n" ALL64(ONE, 0) ALL64(ONE, 1) ALL64(ONE, 2) ALL64(ONE, 3));
uint64_t opp_f_back(uint64_t number) { return number < 256 ? (uint64_t)(uintptr_t)(opp_arm_backs + 8 * number) : 0; }
#elif defined(_WIN32)
/* Argument i is in g[i], or in f[i] if it is a float among the first four. The caller has left room for those before the rest. */
uint64_t opp_win_back(uint64_t number, uint64_t *g, double *f) {
  Back r = call_back(number, g, f, g + 4);
  f[0] = r.b;
  return r.a;
}
extern char opp_win_backs[];
#define ONE(a, b, c) "movl $0" #a #b #c ",%eax\njmp opp_win_go\n.p2align 4\n"
__asm__(
  ".text\n.p2align 4\nopp_win_go:\nmovq %rcx,8(%rsp)\nmovq %rdx,16(%rsp)\nmovq %r8,24(%rsp)\nmovq %r9,32(%rsp)\nsubq $88,%rsp\n"
  "movsd %xmm0,40(%rsp)\nmovsd %xmm1,48(%rsp)\nmovsd %xmm2,56(%rsp)\nmovsd %xmm3,64(%rsp)\n"
  "movl %eax,%ecx\nleaq 96(%rsp),%rdx\nleaq 40(%rsp),%r8\ncall opp_win_back\nmovsd 40(%rsp),%xmm0\naddq $88,%rsp\nret\n"
  ".p2align 4\n.globl opp_win_backs\nopp_win_backs:\n" ALL64(ONE, 0) ALL64(ONE, 1) ALL64(ONE, 2) ALL64(ONE, 3));
uint64_t opp_f_back(uint64_t number) { return number < 256 ? (uint64_t)(uintptr_t)(opp_win_backs + 16 * number) : 0; }
#else
typedef struct { uint64_t w[16]; } Rest;
#define ONE(a, b, c) static Back back_##a##b##c(uint64_t g0, uint64_t g1, uint64_t g2, uint64_t g3, uint64_t g4, uint64_t g5, \
    double f0, double f1, double f2, double f3, double f4, double f5, double f6, double f7, Rest s) { \
  uint64_t g[] = { g0, g1, g2, g3, g4, g5 }; double f[] = { f0, f1, f2, f3, f4, f5, f6, f7 }; \
  return call_back(0##a##b##c, g, f, s.w); }
#define NAME(a, b, c) back_##a##b##c,
ALL64(ONE, 0) ALL64(ONE, 1) ALL64(ONE, 2) ALL64(ONE, 3)
uint64_t opp_f_back(uint64_t number) {
  static void *const all[] = { ALL64(NAME, 0) ALL64(NAME, 1) ALL64(NAME, 2) ALL64(NAME, 3) };
  return number < sizeof all / sizeof *all ? (uint64_t)(uintptr_t)all[number] : 0;
}
#endif
#else
uint64_t opp_f_back(uint64_t number) { (void)number; return 0; }
#endif
#endif
