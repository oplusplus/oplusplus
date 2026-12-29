/* A module that uses most of Lua's C API. tests/cmod.lua has to print the same with it in O++ as in C Lua. */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "lua.h"
#include "lauxlib.h"

static int values(lua_State *L) { /* the types of the arguments, and what they convert to */
  luaL_Buffer b;
  int n = lua_gettop(L);
  luaL_buffinit(L, &b);
  for (int i = 1; i <= n + 1; i++) {
    int isnum, isint;
    double d = lua_tonumberx(L, i, &isnum);
    long long k = lua_tointegerx(L, i, &isint);
    char s[200];
    snprintf(s, sizeof s, "%s %d%d%d%d%d%d %d %g %d %lld;", luaL_typename(L, i), lua_isnumber(L, i), lua_isstring(L, i), lua_isinteger(L, i),
      lua_iscfunction(L, i), lua_isuserdata(L, i), lua_toboolean(L, i), isnum, d, isint, k);
    luaL_addstring(&b, s);
  }
  luaL_pushresult(&b);
  return 1;
}
static int stack(lua_State *L) {
  lua_settop(L, 0);
  for (int i = 1; i <= 6; i++) lua_pushinteger(L, i);
  lua_rotate(L, 2, 2); lua_insert(L, 1); lua_remove(L, 3); lua_replace(L, 2); lua_copy(L, 1, 3);
  lua_pushvalue(L, -2); lua_settop(L, 7); lua_settop(L, -2);
  lua_pushfstring(L, "%s|%d|%I|%f|%c|%%|%U|%s", "text", -7, (LUAI_UACINT)1 << 40, 2.5, 'x', 0x20ACL, (char *)NULL);
  lua_pushnumber(L, 3.0); lua_pushstring(L, "10"); lua_arith(L, LUA_OPADD);
  lua_pushinteger(L, 7); lua_pushinteger(L, 2); lua_arith(L, LUA_OPIDIV);
  lua_pushinteger(L, 7); lua_arith(L, LUA_OPBNOT);
  lua_pushliteral(L, "a"); lua_pushinteger(L, 1); lua_pushnumber(L, 1.5); lua_concat(L, 3);
  lua_pushboolean(L, lua_compare(L, 1, 2, LUA_OPLE)); lua_pushboolean(L, lua_rawequal(L, 1, 3));
  lua_pushinteger(L, lua_absindex(L, -1)); lua_pushinteger(L, (lua_Integer)lua_stringtonumber(L, "0x10"));
  return lua_gettop(L);
}
static int tables(lua_State *L) { /* t: plain and raw access, next, length */
  static int key;
  lua_newtable(L);
  lua_getfield(L, 1, "x"); lua_setfield(L, 2, "x");
  lua_geti(L, 1, 1); lua_seti(L, 2, 1);
  lua_pushliteral(L, "k"); lua_gettable(L, 1); lua_rawseti(L, 2, 2);
  lua_pushliteral(L, "raw"); lua_pushliteral(L, "k"); lua_rawget(L, 1); lua_rawset(L, 2);
  lua_pushinteger(L, 5); lua_rawsetp(L, 2, &key); lua_rawgetp(L, 2, &key); lua_setfield(L, 2, "p");
  lua_pushnil(L); lua_rawsetp(L, 2, &key);
  lua_len(L, 1); lua_setfield(L, 2, "len"); lua_pushinteger(L, luaL_len(L, 1)); lua_setfield(L, 2, "len2");
  lua_pushinteger(L, (lua_Integer)lua_rawlen(L, 1)); lua_setfield(L, 2, "rawlen");
  lua_Integer sum = 0;
  for (lua_pushnil(L); lua_next(L, 1); lua_pop(L, 1)) sum += lua_isinteger(L, -1) ? lua_tointeger(L, -1) : 100;
  lua_pushinteger(L, sum); lua_setfield(L, 2, "sum");
  luaL_getsubtable(L, 2, "sub"); lua_pushinteger(L, 9); lua_setfield(L, -2, "nine"); lua_pop(L, 1);
  return 1;
}

typedef struct { double x; char tag[64]; } Point;
static int point(lua_State *L) {
  double x = luaL_checknumber(L, 1);
  const char *tag = luaL_optstring(L, 2, "none");
  Point *p = lua_newuserdatauv(L, sizeof *p, 2);
  p->x = x; strcpy(p->tag, tag);
  luaL_setmetatable(L, "cmod.point");
  lua_pushvalue(L, 1); lua_setiuservalue(L, -2, 1);
  lua_pushinteger(L, lua_setiuservalue(L, (lua_pushnil(L), -2), 3)); lua_pop(L, 1);
  return 1;
}
static Point *arg(lua_State *L, int i) { return luaL_checkudata(L, i, "cmod.point"); }
static int p_get(lua_State *L) {
  Point *p = arg(L, 1);
  lua_pushnumber(L, p->x); lua_pushstring(L, p->tag); lua_getiuservalue(L, 1, 1); lua_pushinteger(L, lua_getiuservalue(L, 1, 3));
  lua_remove(L, -2); lua_pushinteger(L, (lua_Integer)lua_rawlen(L, 1));
  return 5;
}
static int p_add(lua_State *L) { lua_settop(L, 2); Point *a = arg(L, 1), *b = arg(L, 2); double x = a->x + b->x; lua_settop(L, 0); lua_pushnumber(L, x); return point(L); }
static int p_gc(lua_State *L) { arg(L, 1)->x = -1; lua_getfield(L, LUA_REGISTRYINDEX, "cmod.freed"); lua_Integer n = lua_tointeger(L, -1); lua_pushinteger(L, n + 1); lua_setfield(L, LUA_REGISTRYINDEX, "cmod.freed"); return 0; }
static int freed(lua_State *L) { lua_getfield(L, LUA_REGISTRYINDEX, "cmod.freed"); return 1; }

static int count(lua_State *L) { /* a closure with two upvalues */
  lua_Integer n = lua_tointeger(L, lua_upvalueindex(1)) + lua_tointeger(L, lua_upvalueindex(2));
  lua_pushinteger(L, n); lua_copy(L, -1, lua_upvalueindex(1));
  lua_pushboolean(L, lua_isnone(L, lua_upvalueindex(3)));
  return 2;
}
static int counter(lua_State *L) { luaL_checkinteger(L, 1); luaL_checkinteger(L, 2); lua_settop(L, 2); lua_pushcclosure(L, count, 2); return 1; }

static int handler(lua_State *L) { lua_pushfstring(L, "<%s>", luaL_tolstring(L, 1, NULL)); return 1; }
static int protect(lua_State *L) { /* f, args: calls it without and with a handler */
  int n = lua_gettop(L);
  lua_newtable(L);
  for (int h = 0; h < 2; h++) {
    if (h) lua_pushcfunction(L, handler);
    int at = lua_gettop(L);
    for (int i = 1; i <= n; i++) lua_pushvalue(L, i);
    int status = lua_pcall(L, n - 1, 2, h ? at : 0);
    lua_pushinteger(L, status); lua_rawseti(L, n + 1, h * 4 + 1);
    lua_pushinteger(L, lua_gettop(L) - at); lua_rawseti(L, n + 1, h * 4 + 2);
    luaL_tolstring(L, -1, NULL); lua_rawseti(L, n + 1, h * 4 + 3);
    lua_settop(L, n + 1);
  }
  return 1;
}
static int fail(lua_State *L) {
  switch (luaL_checkinteger(L, 1)) {
    case 1: return luaL_error(L, "code %d", 42);
    case 2: return luaL_argerror(L, 1, "is bad");
    case 3: lua_newtable(L); return lua_error(L);
    case 4: lua_getfield(L, 1, "x"); return 0;
    case 5: { static const char *const list[] = { "one", "two", NULL }; lua_pushinteger(L, luaL_checkoption(L, 2, "two", list)); return 1; }
    case 6: luaL_checktype(L, 2, LUA_TTABLE); return 0;
    default: lua_pushnil(L); lua_pushinteger(L, 1); lua_compare(L, -1, -2, LUA_OPLT); return 0;
  }
}
static int depth(lua_State *L) { /* C calls Lua calls C */
  lua_Integer n = luaL_checkinteger(L, 1);
  if (n == 0) return luaL_error(L, "bottom");
  lua_pushvalue(L, 2); lua_pushinteger(L, n - 1); lua_pushvalue(L, 2);
  lua_call(L, 2, LUA_MULTRET);
  return lua_gettop(L) - 2;
}
static int load(lua_State *L) {
  int status = luaL_loadbufferx(L, luaL_checkstring(L, 1), lua_rawlen(L, 1), "=chunk", NULL);
  lua_pushinteger(L, status); lua_insert(L, -2);
  return 2;
}
static int buffers(lua_State *L) { /* long enough to move to the heap */
  luaL_Buffer b;
  lua_Integer n = luaL_checkinteger(L, 1);
  luaL_buffinit(L, &b);
  for (lua_Integer i = 0; i < n; i++) { luaL_addchar(&b, (char)('a' + i % 26)); if (i % 1000 == 0) { lua_pushinteger(L, i); luaL_addvalue(&b); } }
  luaL_addgsub(&b, "x.y.z", ".", "--");
  luaL_pushresult(&b);
  return 1;
}
static int refs(lua_State *L) {
  lua_settop(L, 1); lua_newtable(L); lua_pushvalue(L, 1);
  int a = luaL_ref(L, 2); lua_pushnil(L); int none = luaL_ref(L, 2);
  lua_pushinteger(L, 5); int b = luaL_ref(L, 2); luaL_unref(L, 2, a); lua_pushinteger(L, 6); int c = luaL_ref(L, 2);
  lua_pushboolean(L, a == c && b != a && none == LUA_REFNIL);
  lua_rawgeti(L, 2, c); lua_rawgeti(L, LUA_REGISTRYINDEX, LUA_RIDX_GLOBALS); lua_getglobal(L, "_G"); lua_pushboolean(L, lua_rawequal(L, -1, -2));
  lua_remove(L, -2); lua_remove(L, -2);
  return 3;
}
static int who(lua_State *L) { /* the caller's place and names */
  lua_Debug ar;
  lua_getstack(L, 0, &ar); lua_getinfo(L, "nS", &ar);
  lua_pushfstring(L, "%s %s %s", ar.name, ar.namewhat, ar.what);
  lua_getstack(L, 1, &ar); lua_getinfo(L, "Slu", &ar);
  lua_pushfstring(L, "%s:%d %s %d", ar.short_src, ar.currentline, ar.what, ar.nparams);
  lua_pushinteger(L, lua_getstack(L, 100, &ar));
  lua_pushstring(L, lua_getlocal(L, (lua_getstack(L, 1, &ar), &ar), 1)); lua_insert(L, -2);
  return 5;
}
static int writer(lua_State *L, const void *p, size_t n, void *b) { (void)L; if (p) luaL_addlstring(b, p, n); return 0; }
static int dump(lua_State *L) {
  luaL_Buffer b;
  lua_settop(L, 1); luaL_buffinitsize(L, &b, 100000); lua_pushvalue(L, 1);
  lua_dump(L, writer, &b, 0); lua_pop(L, 1); luaL_pushresult(&b);
  luaL_loadbuffer(L, lua_tostring(L, -1), lua_rawlen(L, -1), "=dumped");
  return 1;
}
static int yield(lua_State *L) { return lua_yield(L, lua_gettop(L)); }
static int closing(lua_State *L) { lua_settop(L, 2); lua_toclose(L, 1); lua_toclose(L, 2); lua_closeslot(L, 2); lua_pushliteral(L, "end"); return 1; }
/* how, two values to close, and what to do after: fails in one of several ways with both pending. */
static int failing(lua_State *L) {
  int how = (int)luaL_checkinteger(L, 1);
  lua_settop(L, 4); lua_toclose(L, 2); lua_pushliteral(L, "between"); lua_toclose(L, 3);
  if (how == 1) return luaL_error(L, "failed in C");
  if (how == 2) { lua_pushvalue(L, 4); lua_call(L, 0, 0); }
  if (how == 3) { lua_closeslot(L, 3); return luaL_error(L, "after one was closed"); }
  if (how == 4) { lua_settop(L, 1); return luaL_error(L, "after both were closed"); }
  lua_pushinteger(L, how); return 1;
}
static int keep(lua_State *L) { /* a string's address has to stay good while garbage comes and goes */
  const char *s = luaL_checkstring(L, 1);
  int good = 1;
  for (int i = 0; i < 20000; i++) { lua_pushfstring(L, "garbage %d", i); lua_newtable(L); lua_newuserdatauv(L, 100, 0); lua_pop(L, 3); }
  good = strcmp(s, lua_tostring(L, 1)) == 0 && s == lua_tostring(L, 1);
  lua_pushboolean(L, good); lua_pushstring(L, s);
  return 2;
}
static int sum(lua_State *L) { double s = 0; int n = lua_gettop(L); for (int i = 1; i <= n; i++) s += luaL_checknumber(L, i); lua_pushnumber(L, s); return 1; }

/* Coroutines that C creates, resumes, looks into and uses as a spare stack. */
static int drive(lua_State *L) { /* f, args: runs f to its end, doubling every number it yields; what happened as a table */
  int n = lua_gettop(L) - 1, nres, status, out = 0;
  lua_State *co = lua_newthread(L);
  lua_insert(L, 1);
  lua_newtable(L); lua_insert(L, 2);
  lua_xmove(L, co, n + 1);
  while ((status = lua_resume(co, L, n, &nres)) == LUA_YIELD) {
    for (int i = -nres; i < 0; i++) {
      lua_pushfstring(co, "%s:%s", luaL_typename(co, i), luaL_tolstring(co, i, NULL)); lua_remove(co, -2);
      lua_xmove(co, L, 1); lua_rawseti(L, 2, ++out);
    }
    lua_pushfstring(L, "yield %d %d %d", nres, lua_gettop(co), lua_status(co)); lua_rawseti(L, 2, ++out);
    n = nres;
    for (int i = 0; i < n; i++) if (lua_isnumber(co, i - n)) { lua_pushnumber(co, lua_tonumber(co, i - n) * 2); lua_replace(co, i - n - 1); }
    if (out > 60) { lua_pop(co, nres); break; }
  }
  if (status == LUA_YIELD) { lua_pushfstring(L, "closed %d", lua_closethread(co, L)); lua_rawseti(L, 2, ++out); }
  else if (status != LUA_OK) {
    luaL_traceback(L, co, lua_tostring(co, -1), 0); lua_rawseti(L, 2, ++out);
    lua_pushfstring(L, "failed %d %d %d", status, lua_gettop(co) >= 1, lua_status(co)); lua_rawseti(L, 2, ++out);
    lua_pushfstring(L, "closed %d %d", lua_closethread(co, L), lua_gettop(co)); lua_rawseti(L, 2, ++out);
  } else {
    lua_pushfstring(L, "done %d %d", nres, lua_gettop(co)); lua_rawseti(L, 2, ++out);
    for (; nres > 0; nres--) { luaL_tolstring(co, 1, NULL); lua_xmove(co, L, 1); lua_rawseti(L, 2, ++out); lua_remove(co, 1); }
  }
  lua_settop(L, 2);
  lua_insert(L, 1); /* the table and the coroutine */
  return 2;
}
static int again(lua_State *L) { /* one coroutine for many calls */
  int nres; lua_Integer sum = 0, n = luaL_checkinteger(L, 2);
  lua_State *co = lua_newthread(L);
  for (lua_Integer i = 1; i <= n; i++) {
    lua_pushvalue(L, 1); lua_pushinteger(L, i); lua_xmove(L, co, 2);
    if (lua_resume(co, L, 1, &nres) != LUA_OK) return luaL_error(L, "%s", lua_tostring(co, -1));
    sum += lua_tointeger(co, -1); lua_pop(co, nres);
  }
  lua_pushinteger(L, sum); lua_pushinteger(L, lua_gettop(co));
  return 2;
}
static int spare(lua_State *L) { /* everything on another stack */
  lua_State *a = lua_newthread(L), *b = lua_newthread(L);
  lua_newtable(a); lua_pushliteral(a, "v"); lua_setfield(a, 1, "k"); lua_getfield(a, 1, "k"); lua_pushinteger(a, 7); lua_concat(a, 2);
  lua_pushcfunction(a, sum); lua_pushinteger(a, 1); lua_pushinteger(a, 2); lua_call(a, 2, 1);
  lua_pushvalue(L, 1); lua_xmove(L, a, 1); int status = lua_pcall(a, 0, 1, 0);
  luaL_tolstring(a, -1, NULL); lua_remove(a, -2);
  lua_xmove(a, b, 3); lua_pushinteger(b, lua_gettop(a)); lua_pushinteger(b, status); lua_pushboolean(b, lua_pushthread(b)); lua_remove(b, -2);
  luaL_checkstack(b, 200, NULL); for (int i = 0; i < 100; i++) lua_pushinteger(b, i);
  lua_pop(b, 100); lua_gc(L, LUA_GCCOLLECT);
  luaL_Buffer buf; luaL_buffinit(b, &buf); for (int i = 0; i < 3000; i++) luaL_addchar(&buf, 'z'); luaL_pushresult(&buf);
  lua_pushinteger(b, (lua_Integer)lua_rawlen(b, -1)); lua_remove(b, -2);
  int n = lua_gettop(b); lua_xmove(b, L, n);
  return n;
}
static int look(lua_State *L) { /* a coroutine from Lua */
  lua_State *co = lua_tothread(L, 1); lua_Debug ar; int at = 0;
  if (!co) return luaL_error(L, "no thread");
  lua_pushinteger(L, lua_status(co)); lua_pushinteger(L, lua_status(co) > LUA_YIELD ? 0 : lua_gettop(co)); /* a failed one keeps what it had */ lua_pushinteger(L, co == L);
  if (co != L && lua_getstack(co, 1, &ar)) { lua_getinfo(co, "Slf", &ar); at = ar.currentline; lua_pushboolean(L, lua_isfunction(co, -1)); lua_pop(co, 1);
    lua_pushstring(L, lua_getlocal(co, &ar, 1)); lua_xmove(co, L, 1); }
  lua_pushinteger(L, at);
  return lua_gettop(L) - 1;
}
static int resume(lua_State *L) { /* coroutine.resume */
  lua_State *co = lua_tothread(L, 1); int nres, n = lua_gettop(L) - 1;
  lua_xmove(L, co, n);
  int status = lua_resume(co, L, n, &nres);
  if (status > LUA_YIELD) { lua_pushboolean(L, 0); lua_xmove(co, L, 1); return 2; }
  lua_pushboolean(L, 1); lua_xmove(co, L, nres);
  return nres + 1;
}

static int pointer(lua_State *L) { lua_pushlightuserdata(L, (void *)(uintptr_t)strtoull(luaL_checkstring(L, 1), NULL, 16)); return 1; }
static const luaL_Reg funcs[] = { {"pointer", pointer}, {"drive", drive}, {"again", again}, {"spare", spare}, {"look", look}, {"resume", resume}, {"values", values}, {"stack", stack}, {"tables", tables}, {"point", point}, {"freed", freed}, {"counter", counter},
  {"protect", protect}, {"fail", fail}, {"depth", depth}, {"load", load}, {"buffers", buffers}, {"refs", refs}, {"who", who}, {"dump", dump},
  {"yield", yield}, {"closing", closing}, {"failing", failing}, {"keep", keep}, {"sum", sum}, {"later", NULL}, {NULL, NULL} };
static const luaL_Reg methods[] = { {"get", p_get}, {"__add", p_add}, {"__gc", p_gc}, {NULL, NULL} };
int luaopen_cmod(lua_State *L) {
  luaL_newmetatable(L, "cmod.point"); luaL_setfuncs(L, methods, 0); lua_pushvalue(L, -1); lua_setfield(L, -2, "__index");
  luaL_newlib(L, funcs);
  lua_pushstring(L, luaL_checkstring(L, 1)); lua_setfield(L, -2, "name");
  return 1;
}
int luaopen_cmod_sub(lua_State *L) { lua_pushliteral(L, "submodule"); return 1; }
