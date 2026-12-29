/* Lua's C API, for modules written in C. lua/lauxlib.c, which is Lua's own, does the luaL_ part on top of this.

   Every running C function has a stack of its own. For what only the interpreter can do, `ask` switches back to
   `opp_c_run`'s caller, which does it and runs the function on; see lua/capi.blood. So an error need not jump over
   anybody's frames: the interpreter just never runs that stack again. */
#define _GNU_SOURCE
#pragma STDC FP_CONTRACT OFF
#include <stdarg.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#ifndef _WIN32
#include <dlfcn.h>
#include <sys/mman.h>
#include <unistd.h>
#endif

#pragma GCC visibility push(default)
#include "lua/lua.h"
#include "lua/lauxlib.h"
#pragma GCC visibility pop

/* As in value.blood. ABSENT is what an index without a value gives. */
enum { NIL, FALSE_, TRUE_, INT, FLT, STR, TAB, FN, NAT, UDATA, THR, LIGHT, ABSENT = 13 };
typedef struct { uint64_t bits; uint32_t tag, pad; } TV;

/* As in capi.blood. */
enum {
  DONE, C_STR, C_TEXT, C_GET, C_GETS, C_SET, C_SETS, C_RAWGET, C_RAWSET, C_TABLE, C_CALL, C_PCALL, C_ERROR, C_UDATA,
  C_BLOCK, C_GETMETA, C_SETMETA, C_GETUP, C_SETUP, C_FUNC, C_CLOSURE, C_POINTER, C_LEN, C_RAWLEN, C_NEXT, C_CONCAT,
  C_ARITH, C_COMPARE, C_LOAD, C_GETUV, C_SETUV, C_ROOM, C_NUMBER, C_REGISTRY, C_YIELD, C_VIEW,
  C_NEWTHREAD, C_RESUME, C_MOVE, C_STATUS, C_CLOSE, C_THREAD, C_WIDE, C_CALLBACK, C_TBC
};
/* Built-in functions, by their number in native.blood. */
enum { N_COLLECT = 1, N_WARN = 12, N_DUMP = 26, N_GETINFO = 121, N_GETLOCAL = 122, N_GETUPVALUE = 125, N_JOIN = 126,
  N_UPVALUEID = 127, N_SETLOCAL = 130, N_SETUPVALUE = 132 };

#define STACK (1u << 20)
#define MAX_TBC 32

typedef struct Ctx {
  void *sp, *home;       /* where this stack and the interpreter's stopped */
  TV *base;              /* the function's first argument */
  int64_t n;             /* values from there on */
  uint64_t *r;           /* a request and its answer */
  lua_State *L;
  lua_CFunction f;
  char *stack;
  struct Ctx *next;
  int ntbc, tbc[MAX_TBC];
} Ctx;

/* One for each coroutine. `view` is the part of a waiting one's stack that C sees. A coroutine that waits for the running
   one to return has no view: what a function does with it goes to the one that runs, so a kept main state works too. */
struct lua_State { uint64_t id; lua_CFunction panic; Ctx view; };

static __thread Ctx *cur;
/* The waiting coroutine whose view has changes that the interpreter does not know of, or null. */
static __thread lua_State *viewed;
static __thread Ctx *pool;

/* swap(&save, to): saves the stack and goes on where `to` stopped. With a jump, as the processor would guess a `ret` wrong. */
#ifdef __APPLE__
#define SYM(name) "_" name
#define ASM_START(name) ".text\n.p2align 4\n.private_extern _" name "\n.globl _" name "\n_" name ":\n"
#elif defined(_WIN32)
#define SYM(name) name
#define ASM_START(name) ".text\n.p2align 4\n.globl " name "\n" name ":\n"
#else
#define SYM(name) name
#define ASM_START(name) ".text\n.p2align 4\n.hidden " name "\n.type " name ",%function\n.globl " name "\n" name ":\n"
#endif
#if (defined(__x86_64__) || defined(__aarch64__)) && !defined(_WIN32)
void opp_c_swap(void **save, void *to);
#ifdef __aarch64__
__asm__(
  ASM_START("opp_c_swap")
  "stp x19,x20,[sp,#-160]!\nstp x21,x22,[sp,#16]\nstp x23,x24,[sp,#32]\nstp x25,x26,[sp,#48]\nstp x27,x28,[sp,#64]\nstp x29,x30,[sp,#80]\n"
  "stp d8,d9,[sp,#96]\nstp d10,d11,[sp,#112]\nstp d12,d13,[sp,#128]\nstp d14,d15,[sp,#144]\n"
  "mov x9,sp\nstr x9,[x0]\nmov sp,x1\n"
  "ldp x21,x22,[sp,#16]\nldp x23,x24,[sp,#32]\nldp x25,x26,[sp,#48]\nldp x27,x28,[sp,#64]\nldp x29,x16,[sp,#80]\n"
  "ldp d8,d9,[sp,#96]\nldp d10,d11,[sp,#112]\nldp d12,d13,[sp,#128]\nldp d14,d15,[sp,#144]\nldp x19,x20,[sp],#160\nbr x16\n");
static void *fresh(Ctx *c, void (*start)(void)) {
  void **top = (void **)(c->stack + STACK) - 22;
  memset(top, 0, 22 * sizeof(void *));
  top[11] = (void *)start;
  return top;
}
#else
__asm__(
  ASM_START("opp_c_swap")
  "pushq %rbp\npushq %rbx\npushq %r12\npushq %r13\npushq %r14\npushq %r15\n"
  "movq %rsp,(%rdi)\nmovq %rsi,%rsp\n"
  "popq %r15\npopq %r14\npopq %r13\npopq %r12\npopq %rbx\npopq %rbp\npopq %rcx\njmpq *%rcx\n");
static void *fresh(Ctx *c, void (*start)(void)) {
  void **top = (void **)(c->stack + STACK);
  memset(top - 8, 0, 8 * sizeof(void *));
  top[-2] = (void *)start;
  return top - 8;
}
#endif
#define SUPPORTED 1
#elif defined(__x86_64__) || defined(__aarch64__)
/* With fibers, for the callbacks of ffi. shortcut: no modules yet, as those want a lua55.dll. */
void opp_win_swap(void **save, void *to), *opp_win_fiber(void *old, void (*start)(void));
#define opp_c_swap opp_win_swap
static void *fresh(Ctx *c, void (*start)(void)) { return opp_win_fiber(c->sp, start); }
#define SUPPORTED 1
#else
/* shortcut: only x86-64 and ARM64. Others need their own `opp_c_swap`. */
static void opp_c_swap(void **save, void *to) { (void)save; (void)to; }
static void *fresh(Ctx *c, void (*start)(void)) { (void)c; (void)start; return NULL; }
#define SUPPORTED 0
#endif
#ifdef _WIN32
/* In sys.c, as the names in windows.h clash with those here. */
void *opp_win_open(const char *path), *opp_win_find(void *lib, const char *name);
size_t opp_win_why(char *out, size_t n);
#endif

/* Its lowest page stops a stack that grows too long. */
static char *new_stack(void) {
#ifdef _WIN32
  static char own; /* the fiber has its own */
  return &own;
#else
#ifdef __FreeBSD__
#define STACK_FLAGS 0 /* its MAP_STACK makes one that grows by itself */
#elif defined(MAP_STACK)
#define STACK_FLAGS (MAP_NORESERVE | MAP_STACK)
#else
#define STACK_FLAGS MAP_NORESERVE
#endif
  char *p = mmap(NULL, STACK, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS | STACK_FLAGS, -1, 0);
  if (p == MAP_FAILED) return NULL;
  mprotect(p, (size_t)sysconf(_SC_PAGESIZE), PROT_NONE);
  return p;
#endif
}

static uint64_t ask(Ctx *c, int op) {
  Ctx *me = cur;
  lua_State *v = viewed;
  uint64_t *r = me->r;
  r[0] = (uint64_t)op;
  r[7] = (uint64_t)me->n;
  r[8] = v ? v->id + 1 : 0;
  r[9] = v ? (uint64_t)v->view.n : 0;
  r[10] = c != me; /* to be done on that other stack */
  viewed = NULL;
  opp_c_swap(&me->sp, me->home);
  if (c != me) viewed = v;
  return r[0];
}
static uint64_t ask1(Ctx *c, int op, uint64_t a) { c->r[1] = a; return ask(c, op); }
static uint64_t ask2(Ctx *c, int op, uint64_t a, uint64_t b) { c->r[1] = a; c->r[2] = b; return ask(c, op); }
static uint64_t askv(Ctx *c, int op, TV v) { return ask2(c, op, v.bits, v.tag); }
static Ctx *view(lua_State *L) {
  if (viewed == L) return &L->view;
  if (!ask1(cur, C_VIEW, L->id)) return cur;
  L->view.r = cur->r;
  L->view.L = L;
  viewed = L;
  return &L->view;
}
static inline Ctx *of(lua_State *L) { return L == cur->L ? cur : view(L); }
static TV answer(Ctx *c) { TV v = { c->r[0], (uint32_t)c->r[1], 0 }; return v; }

static inline TV make(uint32_t tag, uint64_t bits) { TV v = { bits, tag, 0 }; return v; }
static inline void push(Ctx *c, TV v) { c->base[c->n++] = v; }
static inline int real(int idx) { return idx > LUA_REGISTRYINDEX; }
static inline TV *slot(Ctx *c, int idx) { return idx > 0 ? c->base + idx - 1 : c->base + c->n + idx; }
static TV at(Ctx *c, int idx) {
  if (idx > 0) return idx <= c->n ? c->base[idx - 1] : make(ABSENT, 0);
  if (real(idx)) return c->base[c->n + idx];
  if (idx == LUA_REGISTRYINDEX) return make(TAB, ask1(c, C_REGISTRY, 0));
  ask1(c, C_GETUP, (uint64_t)(LUA_REGISTRYINDEX - idx - 1));
  return answer(c);
}

static void close_slot(Ctx *c, int64_t i) {
  TV v = c->base[i];
  lua_State *L = c->L;
  ask1(c, C_TBC, 0);
  push(c, v);
  if (luaL_getmetafield(L, -1, "__close") != LUA_TNIL) { push(c, v); push(c, make(NIL, 0)); lua_callk(L, 2, 0, 0, NULL); }
  c->n--;
  c->base[i] = make(NIL, 0);
}
/* Closes the pending slots from `n` on. */
static void close_from(Ctx *c, int64_t n) {
  while (c->ntbc > 0 && c->tbc[c->ntbc - 1] >= n) close_slot(c, c->tbc[--c->ntbc]);
}

/* What a new stack runs: one function after the other. */
static void start(void) {
  for (;;) {
    Ctx *c = cur;
    int n = c->f(c->L);
    if (c->ntbc > 0) close_from(c, 0);
    c->r[1] = (uint64_t)(int64_t)n;
    ask(c, DONE);
  }
}

/* What native.blood calls. */

uint64_t opp_c_state(uint64_t id) {
  char *p = SUPPORTED ? calloc(1, LUA_EXTRASPACE + sizeof(lua_State)) : NULL;
  if (!p) return 0;
  ((lua_State *)(p + LUA_EXTRASPACE))->id = id;
  return (uint64_t)(uintptr_t)(p + LUA_EXTRASPACE);
}
/* `n` values from `stk[base]` on are what C sees of a waiting coroutine. */
void opp_c_view(uint64_t state, TV *stk, uint64_t base, uint64_t n) {
  Ctx *v = &((lua_State *)(uintptr_t)state)->view;
  v->base = stk + base;
  v->n = (int64_t)n;
}
void opp_c_unstate(uint64_t state) { free((char *)(uintptr_t)state - LUA_EXTRASPACE); }

uint64_t opp_c_start(uint64_t state, uint64_t f) {
  Ctx *c = pool;
  if (c) pool = c->next;
  else {
    c = calloc(1, sizeof(Ctx));
    if (!c) return 0;
    if (!(c->stack = new_stack())) { free(c); return 0; }
    c->sp = fresh(c, start);
  }
  c->L = (lua_State *)(uintptr_t)state;
  c->f = (lua_CFunction)(uintptr_t)f;
  c->ntbc = 0;
  return (uint64_t)(uintptr_t)c;
}
/* Runs the function up to its next request. `stk[base]` is its first argument; r[7] is the number of its values. */
void opp_c_run(uint64_t ctx, TV *stk, uint64_t base, uint64_t *r) {
  Ctx *c = (Ctx *)(uintptr_t)ctx, *before = cur;
  c->base = stk + base;
  c->r = r;
  c->n = (int64_t)r[7];
  cur = c;
  opp_c_swap(&c->home, c->sp);
  cur = before;
}
/* After DONE; or in the middle, for an error. */
void opp_c_end(uint64_t ctx, int32_t failed) {
  Ctx *c = (Ctx *)(uintptr_t)ctx;
  if (failed) c->sp = fresh(c, start);
  c->next = pool;
  pool = c;
}
uint64_t opp_c_copy(const uint8_t *s, size_t n) {
  char *p = malloc(n + 1);
  if (!p) abort();
  if (n) memcpy(p, s, n);
  p[n] = 0;
  return (uint64_t)(uintptr_t)p;
}
void opp_c_free(uint64_t p) { free((void *)(uintptr_t)p); }
/* On Windows only for ffi: `lib` 0 is then the program and what C programs normally use. */
uint64_t opp_c_open(const char *path, int32_t global) {
#ifdef _WIN32
  (void)global;
  return (uint64_t)(uintptr_t)opp_win_open(path);
#else
  return SUPPORTED ? (uint64_t)(uintptr_t)dlopen(path, RTLD_NOW | (global ? RTLD_GLOBAL : RTLD_LOCAL)) : 0;
#endif
}
uint64_t opp_c_find(uint64_t lib, const char *name) {
#ifdef _WIN32
  return (uint64_t)(uintptr_t)opp_win_find((void *)(uintptr_t)lib, name);
#else
#ifndef __linux__
  if (!lib) return (uint64_t)(uintptr_t)dlsym(RTLD_DEFAULT, name); /* not 0 there */
#endif
  return (uint64_t)(uintptr_t)dlsym((void *)(uintptr_t)lib, name);
#endif
}
void opp_c_read(uint8_t *out, uint64_t at, uint64_t n) { if (n) memcpy(out, (const void *)(uintptr_t)at, n); }
/* Copies the reason for the last failure and returns its length. */
uint64_t opp_c_why(uint8_t *out, size_t n) {
  const char *e = NULL;
#ifdef _WIN32
  char text[256];
  if (opp_win_why(text, sizeof text)) e = text;
#else
  e = dlerror();
#endif
  if (!e) e = "unknown error";
  size_t len = strlen(e) < n ? strlen(e) : n;
  memcpy(out, e, len);
  return len;
}

/* The API, in the order of lua.h. */

static const lua_Number version = LUA_VERSION_NUM;

lua_State *lua_newstate(lua_Alloc f, void *ud, unsigned seed) { (void)f; (void)ud; (void)seed; return NULL; }
void lua_close(lua_State *L) { (void)L; }
lua_State *lua_newthread(lua_State *L) {
  Ctx *c = of(L);
  ask(c, C_NEWTHREAD);
  push(c, make(THR, c->r[0]));
  return (lua_State *)(uintptr_t)c->r[1];
}
int lua_closethread(lua_State *L, lua_State *from) { (void)from; return (int)ask1(cur, C_CLOSE, of(L)->L->id); }
int lua_resume(lua_State *L, lua_State *from, int narg, int *nres) {
  (void)from;
  int status = (int)ask2(cur, C_RESUME, of(L)->L->id, (uint64_t)narg);
  *nres = (int)cur->r[1];
  return status;
}
/* shortcut: no continuations yet; a module that yields in the middle of its C code needs them. */
int lua_yieldk(lua_State *L, int nresults, lua_KContext ctx, lua_KFunction k) {
  (void)ctx;
  if (k) return luaL_error(L, "O++ does not support yielding with a continuation yet");
  ask1(of(L), C_YIELD, (uint64_t)nresults);
  __builtin_unreachable();
}
int lua_status(lua_State *L) { Ctx *c = of(L); return c == cur ? LUA_OK : (int)ask1(cur, C_STATUS, L->id); }
lua_CFunction lua_atpanic(lua_State *L, lua_CFunction f) { lua_CFunction old = L->panic; L->panic = f; return old; }
lua_Number lua_version(lua_State *L) { (void)L; return version; }

int lua_absindex(lua_State *L, int idx) { (void)L; return idx > 0 || !real(idx) ? idx : (int)of(L)->n + idx + 1; }
int lua_gettop(lua_State *L) { (void)L; return (int)of(L)->n; }
void lua_settop(lua_State *L, int idx) {
  Ctx *c = of(L);
  int64_t n = idx >= 0 ? idx : c->n + idx + 1;
  (void)L;
  if (c->ntbc > 0) close_from(c, n);
  while (c->n < n) push(c, make(NIL, 0));
  c->n = n;
}
void lua_pushvalue(lua_State *L, int idx) { Ctx *c = of(L); TV v = at(c, idx); (void)L; push(c, v); }
static void reverse(TV *a, TV *b) { while (a < b) { TV t = *a; *a++ = *b; *b-- = t; } }
void lua_rotate(lua_State *L, int idx, int n) {
  Ctx *c = of(L);
  TV *last = c->base + c->n - 1, *first = slot(c, idx), *mid = n >= 0 ? last - n : first - n - 1;
  (void)L;
  reverse(first, mid);
  reverse(mid + 1, last);
  reverse(first, last);
}
static void put(Ctx *c, int idx, TV v) {
  if (real(idx)) { *slot(c, idx) = v; return; }
  c->r[3] = (uint64_t)(LUA_REGISTRYINDEX - idx - 1);
  askv(c, C_SETUP, v);
}
void lua_copy(lua_State *L, int from, int to) { Ctx *c = of(L); (void)L; put(c, to, at(c, from)); }
int lua_checkstack(lua_State *L, int n) { (void)L; return (int)ask1(of(L), C_ROOM, (uint64_t)n); }
void lua_xmove(lua_State *from, lua_State *to, int n) {
  uint64_t a = of(from)->L->id, b = of(to)->L->id;
  if (a == b || n <= 0) return;
  cur->r[3] = (uint64_t)n;
  ask2(cur, C_MOVE, a, b);
}

static int type_of(uint32_t tag) {
  static const signed char types[] = { LUA_TNIL, LUA_TBOOLEAN, LUA_TBOOLEAN, LUA_TNUMBER, LUA_TNUMBER, LUA_TSTRING, LUA_TTABLE,
    LUA_TFUNCTION, LUA_TFUNCTION, LUA_TUSERDATA, LUA_TTHREAD, LUA_TLIGHTUSERDATA, LUA_TNONE, LUA_TNONE };
  return types[tag];
}
static TV number(Ctx *c, TV v) {
  if (v.tag == INT || v.tag == FLT) return v;
  if (v.tag != STR) return make(NIL, 0);
  askv(c, C_NUMBER, v);
  return answer(c);
}
static double as_double(TV v) { double d; if (v.tag == INT) return (double)(int64_t)v.bits; memcpy(&d, &v.bits, 8); return d; }
int lua_type(lua_State *L, int idx) { (void)L; return type_of(at(of(L), idx).tag); }
const char *lua_typename(lua_State *L, int t) {
  static const char *const names[] = { "no value", "nil", "boolean", "userdata", "number", "string", "table", "function", "userdata", "thread" };
  (void)L;
  return names[t + 1];
}
int lua_isnumber(lua_State *L, int idx) { Ctx *c = of(L); (void)L; return number(c, at(c, idx)).tag != NIL; }
int lua_isstring(lua_State *L, int idx) { uint32_t t = at(of(L), idx).tag; (void)L; return t == STR || t == INT || t == FLT; }
int lua_isinteger(lua_State *L, int idx) { (void)L; return at(of(L), idx).tag == INT; }
int lua_isuserdata(lua_State *L, int idx) { uint32_t t = at(of(L), idx).tag; (void)L; return t == UDATA || t == LIGHT; }
lua_Number lua_tonumberx(lua_State *L, int idx, int *isnum) {
  Ctx *c = of(L);
  TV v = number(c, at(c, idx));
  (void)L;
  if (isnum) *isnum = v.tag != NIL;
  return v.tag == NIL ? 0 : as_double(v);
}
lua_Integer lua_tointegerx(lua_State *L, int idx, int *isnum) {
  Ctx *c = of(L);
  TV v = number(c, at(c, idx));
  int ok = v.tag == INT;
  (void)L;
  if (v.tag == FLT) {
    double d = as_double(v);
    if (d >= -9223372036854775808.0 && d < 9223372036854775808.0 && (double)(int64_t)d == d) { ok = 1; v.bits = (uint64_t)(int64_t)d; }
  }
  if (isnum) *isnum = ok;
  return ok ? (lua_Integer)v.bits : 0;
}
int lua_toboolean(lua_State *L, int idx) { uint32_t t = at(of(L), idx).tag; (void)L; return t != NIL && t != FALSE_ && t != ABSENT; }
const char *lua_tolstring(lua_State *L, int idx, size_t *len) {
  Ctx *c = of(L);
  TV v = at(c, idx);
  (void)L;
  if (v.tag != STR && v.tag != INT && v.tag != FLT) { if (len) *len = 0; return NULL; }
  askv(c, C_TEXT, v);
  TV s = make(STR, c->r[0]);
  const char *p = (const char *)(uintptr_t)c->r[1];
  if (len) *len = c->r[2];
  if (v.tag != STR) put(c, idx, s);
  return p;
}
lua_Unsigned lua_rawlen(lua_State *L, int idx) { Ctx *c = of(L); (void)L; return askv(c, C_RAWLEN, at(c, idx)); }
lua_CFunction lua_tocfunction(lua_State *L, int idx) {
  Ctx *c = of(L);
  TV v = at(c, idx);
  (void)L;
  return v.tag == FN || v.tag == NAT ? (lua_CFunction)(uintptr_t)askv(c, C_FUNC, v) : NULL;
}
/* shortcut: null for the built-in functions, which have no C address. */
int lua_iscfunction(lua_State *L, int idx) { return at(of(L), idx).tag == NAT || lua_tocfunction(L, idx) != NULL; }
void *lua_touserdata(lua_State *L, int idx) {
  Ctx *c = of(L);
  TV v = at(c, idx);
  (void)L;
  if (v.tag == LIGHT) return (void *)(uintptr_t)v.bits;
  return v.tag == UDATA ? (void *)(uintptr_t)ask1(c, C_BLOCK, v.bits) : NULL;
}
lua_State *lua_tothread(lua_State *L, int idx) {
  TV v = at(of(L), idx);
  return v.tag == THR ? (lua_State *)(uintptr_t)ask1(cur, C_THREAD, v.bits) : NULL;
}
const void *lua_topointer(lua_State *L, int idx) {
  Ctx *c = of(L);
  TV v = at(c, idx);
  (void)L;
  if (v.tag < STR || v.tag == ABSENT) return NULL;
  if (v.tag == LIGHT) return (void *)(uintptr_t)v.bits;
  return (void *)(uintptr_t)askv(c, C_POINTER, v);
}

static TV pop(Ctx *c) { return c->base[--c->n]; }
void lua_arith(lua_State *L, int op) {
  Ctx *c = of(L);
  int one = op == LUA_OPUNM || op == LUA_OPBNOT;
  TV b = c->base[c->n - 1], a = one ? b : c->base[c->n - 2];
  (void)L;
  c->r[3] = b.bits; c->r[4] = b.tag; c->r[5] = (uint64_t)op;
  askv(c, C_ARITH, a);
  c->n -= one ? 1 : 2;
  push(c, answer(c));
}
static int compare(Ctx *c, int i, int j, int op) {
  TV a = at(c, i), b = at(c, j);
  if (a.tag == ABSENT || b.tag == ABSENT) return 0;
  if (op == 3 && a.tag != INT && a.tag != FLT) return a.tag == b.tag && a.bits == b.bits;
  c->r[3] = b.bits; c->r[4] = b.tag; c->r[5] = (uint64_t)op;
  return (int)askv(c, C_COMPARE, a);
}
int lua_rawequal(lua_State *L, int i, int j) { (void)L; return compare(of(L), i, j, 3); }
int lua_compare(lua_State *L, int i, int j, int op) { (void)L; return compare(of(L), i, j, op); }

void lua_pushnil(lua_State *L) { (void)L; push(of(L), make(NIL, 0)); }
/* `Value.foreign`. */
void lua_pushnumber(lua_State *L, lua_Number n) { uint64_t b; memcpy(&b, &n, 8); if (b >= 0xfff8800000000000) b = 0xfff8000000000000; (void)L; push(of(L), make(FLT, b)); }
void lua_pushinteger(lua_State *L, lua_Integer n) { (void)L; push(of(L), make(INT, (uint64_t)n)); }
void lua_pushboolean(lua_State *L, int b) { (void)L; push(of(L), make(b ? TRUE_ : FALSE_, 0)); }
/* Lists of 8-byte values have room for 47 bits, enough for every address but not for every number. */
static TV light(lua_State *L, const void *p) {
  uint64_t b = (uint64_t)(uintptr_t)p;
  if (b >> 47) ask(of(L), C_WIDE);
  return make(LIGHT, b);
}
void lua_pushlightuserdata(lua_State *L, void *p) { (void)L; push(of(L), light(L, p)); }
const char *lua_pushlstring(lua_State *L, const char *s, size_t len) {
  Ctx *c = of(L);
  (void)L;
  ask2(c, C_STR, (uint64_t)(uintptr_t)s, len);
  push(c, make(STR, c->r[0]));
  return (const char *)(uintptr_t)c->r[1];
}
const char *lua_pushstring(lua_State *L, const char *s) {
  if (!s) { lua_pushnil(L); return NULL; }
  return lua_pushlstring(L, s, strlen(s));
}
const char *lua_pushexternalstring(lua_State *L, const char *s, size_t len, lua_Alloc f, void *ud) {
  const char *p = lua_pushlstring(L, s, len);
  if (f) f(ud, (void *)s, len + 1, 0);
  return p;
}
const char *lua_pushvfstring(lua_State *L, const char *fmt, va_list args) {
  Ctx *c = of(L);
  int parts = 0;
  lua_pushlstring(L, "", 0);
  for (;;) {
    const char *e = strchr(fmt, '%');
    char buf[64];
    lua_pushlstring(L, fmt, e ? (size_t)(e - fmt) : strlen(fmt));
    parts++;
    if (!e) break;
    switch (e[1]) {
      case 's': { const char *s = va_arg(args, const char *); lua_pushstring(L, s ? s : "(null)"); break; }
      case 'c': buf[0] = (char)va_arg(args, int); lua_pushlstring(L, buf, 1); break;
      case 'd': lua_pushinteger(L, va_arg(args, int)); break;
      case 'I': lua_pushinteger(L, (lua_Integer)va_arg(args, LUAI_UACINT)); break;
      case 'f': lua_pushnumber(L, (lua_Number)va_arg(args, LUAI_UACNUMBER)); break;
      case 'p': snprintf(buf, sizeof buf, "%p", va_arg(args, void *)); lua_pushstring(L, buf); break;
      case 'U': {
        unsigned long x = va_arg(args, unsigned long);
        unsigned first = 0x3f;
        int k = 1;
        if (x < 0x80) buf[63] = (char)x;
        else {
          do { buf[64 - k++] = (char)(0x80 | (x & 0x3f)); x >>= 6; first >>= 1; } while (x > first);
          buf[64 - k] = (char)((~first << 1) | x);
        }
        lua_pushlstring(L, buf + 64 - k, (size_t)k);
        break;
      }
      case '%': lua_pushlstring(L, "%", 1); break;
      default: luaL_error(L, "invalid conversion '%%%c' to 'lua_pushfstring'", e[1]);
    }
    parts++;
    fmt = e + 2;
    if (parts > 100) { lua_concat(L, parts + 1); parts = 0; }
  }
  lua_concat(L, parts + 1);
  (void)c;
  return lua_tolstring(L, -1, NULL);
}
const char *lua_pushfstring(lua_State *L, const char *fmt, ...) {
  va_list args;
  va_start(args, fmt);
  const char *p = lua_pushvfstring(L, fmt, args);
  va_end(args);
  return p;
}
void lua_pushcclosure(lua_State *L, lua_CFunction f, int n) {
  Ctx *c = of(L);
  (void)L;
  ask2(c, C_CLOSURE, (uint64_t)(uintptr_t)f, (uint64_t)n);
  c->n -= n;
  push(c, answer(c));
}
int lua_pushthread(lua_State *L) {
  Ctx *c = of(L);
  push(c, make(THR, c->L->id));
  return c->L->id == 0;
}

static int pushed(Ctx *c) { TV v = answer(c); push(c, v); return type_of(v.tag); }
static void key(Ctx *c, TV k) { c->r[3] = k.bits; c->r[4] = k.tag; }
static void name(Ctx *c, const char *k) { c->r[3] = (uint64_t)(uintptr_t)k; c->r[4] = strlen(k); }
static void value(Ctx *c, TV v) { c->r[5] = v.bits; c->r[6] = v.tag; }
static TV top(Ctx *c) { return c->base[c->n - 1]; }
static TV globals(Ctx *c) {
  TV reg = make(TAB, ask1(c, C_REGISTRY, 0));
  key(c, make(INT, LUA_RIDX_GLOBALS));
  askv(c, C_RAWGET, reg);
  return answer(c);
}
int lua_getglobal(lua_State *L, const char *k) { Ctx *c = of(L); TV t = globals(c); (void)L; name(c, k); askv(c, C_GETS, t); return pushed(c); }
int lua_gettable(lua_State *L, int idx) { Ctx *c = of(L); TV t = at(c, idx); (void)L; key(c, top(c)); askv(c, C_GET, t); c->n--; return pushed(c); }
int lua_getfield(lua_State *L, int idx, const char *k) { Ctx *c = of(L); TV t = at(c, idx); (void)L; name(c, k); askv(c, C_GETS, t); return pushed(c); }
int lua_geti(lua_State *L, int idx, lua_Integer n) { Ctx *c = of(L); TV t = at(c, idx); (void)L; key(c, make(INT, (uint64_t)n)); askv(c, C_GET, t); return pushed(c); }
int lua_rawget(lua_State *L, int idx) { Ctx *c = of(L); TV t = at(c, idx); (void)L; key(c, top(c)); askv(c, C_RAWGET, t); c->n--; return pushed(c); }
static int rawgetk(lua_State *L, int idx, TV k) { Ctx *c = of(L); TV t = at(c, idx); key(c, k); askv(c, C_RAWGET, t); return pushed(c); }
int lua_rawgeti(lua_State *L, int idx, lua_Integer n) { (void)L; return rawgetk(L, idx, make(INT, (uint64_t)n)); }
int lua_rawgetp(lua_State *L, int idx, const void *p) { (void)L; return rawgetk(L, idx, light(L, p)); }
void lua_createtable(lua_State *L, int narr, int nrec) { Ctx *c = of(L); (void)L; ask2(c, C_TABLE, (uint64_t)narr, (uint64_t)nrec); push(c, make(TAB, c->r[0])); }
void *lua_newuserdatauv(lua_State *L, size_t size, int nuv) {
  Ctx *c = of(L);
  void *p = malloc(size ? size : 1);
  if (!p) luaL_error(L, "not enough memory");
  c->r[3] = (uint64_t)nuv;
  ask2(c, C_UDATA, (uint64_t)(uintptr_t)p, size);
  push(c, make(UDATA, c->r[0]));
  return p;
}
int lua_getmetatable(lua_State *L, int idx) {
  Ctx *c = of(L);
  TV v = at(c, idx);
  (void)L;
  if (v.tag == ABSENT || !askv(c, C_GETMETA, v)) return 0;
  push(c, make(TAB, c->r[0]));
  return 1;
}
int lua_getiuservalue(lua_State *L, int idx, int n) {
  Ctx *c = of(L);
  TV v = at(c, idx);
  (void)L;
  ask2(c, C_GETUV, v.bits, (uint64_t)n);
  int t = pushed(c);
  return c->r[2] ? t : LUA_TNONE;
}

void lua_setglobal(lua_State *L, const char *k) { Ctx *c = of(L); TV t = globals(c); (void)L; name(c, k); value(c, top(c)); askv(c, C_SETS, t); c->n--; }
void lua_settable(lua_State *L, int idx) { Ctx *c = of(L); TV t = at(c, idx); (void)L; key(c, c->base[c->n - 2]); value(c, top(c)); askv(c, C_SET, t); c->n -= 2; }
void lua_setfield(lua_State *L, int idx, const char *k) { Ctx *c = of(L); TV t = at(c, idx); (void)L; name(c, k); value(c, top(c)); askv(c, C_SETS, t); c->n--; }
void lua_seti(lua_State *L, int idx, lua_Integer n) { Ctx *c = of(L); TV t = at(c, idx); (void)L; key(c, make(INT, (uint64_t)n)); value(c, top(c)); askv(c, C_SET, t); c->n--; }
void lua_rawset(lua_State *L, int idx) { Ctx *c = of(L); TV t = at(c, idx); (void)L; key(c, c->base[c->n - 2]); value(c, top(c)); askv(c, C_RAWSET, t); c->n -= 2; }
static void rawsetk(lua_State *L, int idx, TV k) { Ctx *c = of(L); TV t = at(c, idx); key(c, k); value(c, top(c)); askv(c, C_RAWSET, t); c->n--; }
void lua_rawseti(lua_State *L, int idx, lua_Integer n) { (void)L; rawsetk(L, idx, make(INT, (uint64_t)n)); }
void lua_rawsetp(lua_State *L, int idx, const void *p) { (void)L; rawsetk(L, idx, light(L, p)); }
int lua_setmetatable(lua_State *L, int idx) {
  Ctx *c = of(L);
  TV v = at(c, idx), m = top(c);
  (void)L;
  c->r[3] = m.tag == TAB ? m.bits : 0;
  askv(c, C_SETMETA, v);
  c->n--;
  return 1;
}
int lua_setiuservalue(lua_State *L, int idx, int n) {
  Ctx *c = of(L);
  TV v = at(c, idx);
  (void)L;
  value(c, top(c));
  ask2(c, C_SETUV, v.bits, (uint64_t)n);
  c->n--;
  return (int)c->r[0];
}

static void results(Ctx *c, int64_t f, int want) {
  if (want < 0) return;
  while (c->n < f + want) push(c, make(NIL, 0));
  c->n = f + want;
}
/* shortcut: without the continuation `k`, so a coroutine can't yield inside the call; Lua reports that as an error. */
void lua_callk(lua_State *L, int nargs, int nresults, lua_KContext ctx, lua_KFunction k) {
  Ctx *c = of(L);
  int64_t f = c->n - nargs - 1;
  (void)L; (void)ctx; (void)k;
  ask2(c, C_CALL, (uint64_t)f, (uint64_t)nargs);
  results(c, f, nresults);
}
int lua_pcallk(lua_State *L, int nargs, int nresults, int errfunc, lua_KContext ctx, lua_KFunction k) {
  Ctx *c = of(L);
  int64_t f = c->n - nargs - 1;
  TV h = errfunc ? at(c, errfunc) : make(NIL, 0);
  (void)L; (void)ctx; (void)k;
  c->r[3] = h.bits; c->r[4] = h.tag;
  int status = (int)ask2(c, C_PCALL, (uint64_t)f, (uint64_t)nargs);
  if (status == LUA_OK) results(c, f, nresults);
  return status;
}
int lua_load(lua_State *L, lua_Reader reader, void *data, const char *chunk, const char *mode) {
  Ctx *c = of(L);
  luaL_Buffer b;
  if (!chunk) chunk = "?";
  luaL_buffinit(L, &b);
  for (;;) {
    size_t n;
    const char *s = reader(L, data, &n);
    if (!s || n == 0) break;
    luaL_addlstring(&b, s, n);
  }
  luaL_pushresult(&b);
  size_t len;
  const char *s = lua_tolstring(L, -1, &len);
  c->r[3] = (uint64_t)(uintptr_t)chunk; c->r[4] = strlen(chunk);
  c->r[5] = !mode || strchr(mode, 't'); c->r[6] = !mode || strchr(mode, 'b');
  ask2(c, C_LOAD, (uint64_t)(uintptr_t)s, len);
  c->n--;
  pushed(c);
  return (int)c->r[2];
}
int lua_dump(lua_State *L, lua_Writer writer, void *data, int strip) {
  Ctx *c = of(L);
  TV f = top(c);
  if (f.tag != FN) return 1;
  push(c, make(NAT, N_DUMP));
  push(c, f);
  lua_pushboolean(L, strip);
  lua_callk(L, 2, 1, 0, NULL);
  size_t n;
  const char *s = lua_tolstring(L, -1, &n);
  int status = writer(L, s, n, data);
  if (status == 0) status = writer(L, NULL, 0, data);
  lua_settop(L, -2);
  return status;
}
int lua_isyieldable(lua_State *L) { return (int)ask1(of(L), C_REGISTRY, 2); }
void lua_setwarnf(lua_State *L, lua_WarnFunction f, void *ud) { (void)L; (void)f; (void)ud; }
void lua_warning(lua_State *L, const char *msg, int tocont) {
  /* The parts of a message come one by one, `warn` wants them all. */
  static __thread char buf[1024];
  size_t n = strlen(buf);
  snprintf(buf + n, sizeof buf - n, "%s", msg);
  if (tocont) return;
  push(of(L), make(NAT, N_WARN));
  lua_pushstring(L, buf);
  buf[0] = 0;
  lua_callk(L, 1, 0, 0, NULL);
}
int lua_gc(lua_State *L, int what, ...) {
  static const char *const names[] = { "stop", "restart", "collect", "count", "count", "step", "isrunning", "generational", "incremental" };
  if (what < 0 || what > LUA_GCINC) return what == LUA_GCPARAM ? 0 : -1;
  Ctx *c = of(L);
  push(c, make(NAT, N_COLLECT));
  lua_pushstring(L, names[what]);
  lua_callk(L, 1, 1, 0, NULL);
  int r = 0;
  if (what == LUA_GCCOUNT) r = (int)lua_tonumberx(L, -1, NULL);
  else if (what == LUA_GCCOUNTB) { double kb = lua_tonumberx(L, -1, NULL); r = (int)((kb - (double)(int64_t)kb) * 1024); }
  else if (what == LUA_GCSTEP || what == LUA_GCISRUNNING) r = lua_toboolean(L, -1);
  else if (what >= LUA_GCGEN) r = strcmp(lua_tolstring(L, -1, NULL), "generational") == 0 ? LUA_GCGEN : LUA_GCINC;
  lua_settop(L, -2);
  return r;
}
int lua_error(lua_State *L) { Ctx *c = of(L); (void)L; askv(c, C_ERROR, pop(c)); __builtin_unreachable(); }
int lua_next(lua_State *L, int idx) {
  Ctx *c = of(L);
  TV t = at(c, idx);
  (void)L;
  key(c, top(c));
  uint64_t more = askv(c, C_NEXT, t);
  c->n--;
  if (!more) return 0;
  push(c, make((uint32_t)c->r[2], c->r[1]));
  push(c, make((uint32_t)c->r[4], c->r[3]));
  return 1;
}
void lua_concat(lua_State *L, int n) {
  Ctx *c = of(L);
  if (n == 0) { lua_pushlstring(L, "", 0); return; }
  if (n == 1) return;
  ask1(c, C_CONCAT, (uint64_t)n);
  c->n -= n;
  push(c, answer(c));
}
void lua_len(lua_State *L, int idx) { Ctx *c = of(L); (void)L; askv(c, C_LEN, at(c, idx)); push(c, answer(c)); }
unsigned lua_numbertocstring(lua_State *L, int idx, char *buff) {
  Ctx *c = of(L);
  TV v = at(c, idx);
  (void)L;
  if (v.tag != INT && v.tag != FLT) return 0;
  askv(c, C_TEXT, v);
  memcpy(buff, (const char *)(uintptr_t)c->r[1], c->r[2] + 1);
  return (unsigned)c->r[2] + 1;
}
size_t lua_stringtonumber(lua_State *L, const char *s) {
  Ctx *c = of(L);
  lua_pushstring(L, s);
  TV v = number(c, pop(c));
  if (v.tag == NIL) return 0;
  push(c, v);
  return strlen(s) + 1;
}
static void *alloc(void *ud, void *p, size_t old, size_t n) { (void)ud; (void)old; if (n) return realloc(p, n); free(p); return NULL; }
lua_Alloc lua_getallocf(lua_State *L, void **ud) { (void)L; if (ud) *ud = NULL; return alloc; }
void lua_setallocf(lua_State *L, lua_Alloc f, void *ud) { (void)L; (void)f; (void)ud; }
/* The interpreter knows the slots too, for errors. */
void lua_toclose(lua_State *L, int idx) {
  Ctx *c = of(L);
  if (!lua_toboolean(L, idx)) return;
  if (luaL_getmetafield(L, idx, "__close") == LUA_TNIL) luaL_error(L, "variable '(C temporary)' got a non-closable value");
  lua_pop(L, 1);
  if (c->ntbc == MAX_TBC) luaL_error(L, "too many slots to close");
  c->tbc[c->ntbc++] = lua_absindex(L, idx) - 1;
  ask1(c, C_TBC, (uint64_t)c->tbc[c->ntbc - 1] + 1);
}
void lua_closeslot(lua_State *L, int idx) {
  Ctx *c = of(L);
  int i = lua_absindex(L, idx) - 1;
  if (c->ntbc > 0 && c->tbc[c->ntbc - 1] == i) { c->ntbc--; close_slot(c, i); }
}

/* The debug interface goes through the `debug` library. A level is kept in `i_ci`, plus one. All
   of it runs on the current stack; for another coroutine, `other` adds it as the first argument. */
static int other(lua_State *L) {
  if (of(L) == cur) return 0;
  push(cur, make(THR, L->id));
  return 1;
}
/* A value to or from the stack that `L` has. */
static void give(lua_State *L) { lua_xmove(cur->L, L, 1); }
static void take(lua_State *L) { lua_xmove(L, cur->L, 1); }
static int info(lua_State *L, int64_t level, const char *what) {
  Ctx *c = cur;
  push(c, make(NAT, N_GETINFO));
  int o = other(L);
  /* Level 0 is `getinfo` itself, except in another coroutine. */
  push(c, make(INT, (uint64_t)(level - o)));
  lua_pushstring(c->L, what);
  lua_callk(c->L, 2 + o, 1, 0, NULL);
  if (top(c).tag == TAB) return 1;
  c->n--;
  return 0;
}
int lua_getstack(lua_State *L, int level, lua_Debug *ar) {
  if (level < 0 || !info(L, (int64_t)level + 1, "l")) return 0;
  cur->n--;
  ar->i_ci = (struct CallInfo *)(uintptr_t)(level + 1);
  return 1;
}
static int int_field(lua_State *L, const char *k) {
  int r = lua_getfield(L, -1, k) == LUA_TBOOLEAN ? lua_toboolean(L, -1) : (int)lua_tointegerx(L, -1, NULL);
  cur->n--;
  return r;
}
static const char *text_field(lua_State *L, const char *k, size_t *n) {
  lua_getfield(L, -1, k);
  const char *s = lua_tolstring(L, -1, n);
  cur->n--;
  return s;
}
int lua_getinfo(lua_State *L, const char *what, lua_Debug *ar) {
  Ctx *c = cur;
  lua_State *to = L;
  if (*what == '>') {
    take(L);
    L = c->L;
    TV f = pop(c);
    push(c, make(NAT, N_GETINFO));
    push(c, f);
    lua_pushstring(L, what + 1);
    lua_callk(L, 2, 1, 0, NULL);
    what++;
  } else if (!info(L, (int64_t)(intptr_t)ar->i_ci, what)) return 0;
  L = c->L;
  int f = 0, lines = 0;
  for (; *what; what++) switch (*what) {
    case 'S': {
      const char *s = text_field(L, "short_src", NULL);
      snprintf(ar->short_src, sizeof ar->short_src, "%s", s ? s : "?");
      ar->source = text_field(L, "source", &ar->srclen);
      ar->what = text_field(L, "what", NULL);
      ar->linedefined = int_field(L, "linedefined");
      ar->lastlinedefined = int_field(L, "lastlinedefined");
      break;
    }
    case 'l': ar->currentline = int_field(L, "currentline"); break;
    case 'u':
      ar->nups = (unsigned char)int_field(L, "nups");
      ar->nparams = (unsigned char)int_field(L, "nparams");
      ar->isvararg = (char)int_field(L, "isvararg");
      break;
    case 'n':
      ar->name = text_field(L, "name", NULL);
      ar->namewhat = text_field(L, "namewhat", NULL);
      if (!ar->namewhat) ar->namewhat = "";
      break;
    case 't': ar->istailcall = (char)int_field(L, "istailcall"); ar->extraargs = (unsigned char)int_field(L, "extraargs"); break;
    case 'r': ar->ftransfer = int_field(L, "ftransfer"); ar->ntransfer = int_field(L, "ntransfer"); break;
    case 'f': f = 1; break;
    case 'L': lines = 1; break;
  }
  int t = (int)c->n;
  if (f) { lua_getfield(L, t, "func"); give(to); }
  if (lines) { lua_getfield(L, t, "activelines"); give(to); }
  if (of(to) == c) {
    memmove(c->base + t - 1, c->base + t, (size_t)(c->n - t) * sizeof(TV));
    c->n--;
  } else c->n = t - 1;
  return 1;
}
/* Calls a `debug` function that returns a name and a value; leaves the value on L's stack. */
static const char *named(lua_State *L, int nargs, int keep) {
  Ctx *c = cur;
  lua_callk(c->L, nargs, 2, 0, NULL);
  const char *s = lua_tolstring(c->L, -2, NULL);
  TV v = pop(c);
  c->n--;
  if (s && keep) { push(c, v); give(L); }
  return s;
}
const char *lua_getlocal(lua_State *L, const lua_Debug *ar, int n) {
  Ctx *c = cur;
  int o = 0;
  if (!ar) take(L);
  TV f = ar ? make(INT, (uint64_t)(uintptr_t)ar->i_ci) : pop(c);
  push(c, make(NAT, N_GETLOCAL));
  if (ar) { o = other(L); f.bits -= (uint64_t)o; }
  push(c, f); lua_pushinteger(c->L, n);
  return named(L, 2 + o, ar != NULL);
}
const char *lua_setlocal(lua_State *L, const lua_Debug *ar, int n) {
  Ctx *c = cur;
  take(L);
  TV v = pop(c);
  push(c, make(NAT, N_SETLOCAL));
  int o = other(L);
  push(c, make(INT, (uint64_t)(uintptr_t)ar->i_ci - (uint64_t)o)); lua_pushinteger(c->L, n); push(c, v);
  return named(L, 3 + o, 0);
}
const char *lua_getupvalue(lua_State *L, int idx, int n) {
  Ctx *c = cur;
  TV f = at(of(L), idx);
  push(c, make(NAT, N_GETUPVALUE)); push(c, f); lua_pushinteger(c->L, n);
  return named(L, 2, 1);
}
const char *lua_setupvalue(lua_State *L, int idx, int n) {
  Ctx *c = cur;
  TV f = at(of(L), idx);
  take(L);
  TV v = pop(c);
  push(c, make(NAT, N_SETUPVALUE)); push(c, f); lua_pushinteger(c->L, n); push(c, v);
  return named(L, 3, 0);
}
void *lua_upvalueid(lua_State *L, int idx, int n) {
  Ctx *c = cur;
  TV f = at(of(L), idx);
  push(c, make(NAT, N_UPVALUEID)); push(c, f); lua_pushinteger(c->L, n);
  lua_callk(c->L, 2, 1, 0, NULL);
  void *p = top(c).tag == LIGHT ? (void *)(uintptr_t)top(c).bits : NULL;
  c->n--;
  return p;
}
void lua_upvaluejoin(lua_State *L, int i, int n, int j, int m) {
  Ctx *c = cur;
  TV f = at(of(L), i), g = at(of(L), j);
  push(c, make(NAT, N_JOIN)); push(c, f); lua_pushinteger(c->L, n); push(c, g); lua_pushinteger(c->L, m);
  lua_callk(c->L, 4, 0, 0, NULL);
}
/* shortcut: no hooks from C. */
void lua_sethook(lua_State *L, lua_Hook f, int mask, int count) { (void)f; (void)count; if (f && mask) luaL_error(L, "O++ does not support 'lua_sethook'"); }
lua_Hook lua_gethook(lua_State *L) { (void)L; return NULL; }
int lua_gethookmask(lua_State *L) { (void)L; return 0; }
int lua_gethookcount(lua_State *L) { (void)L; return 0; }

#include "ffi.c"
