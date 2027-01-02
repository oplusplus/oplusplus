/* Checks the C interface: values, tables, errors, callbacks that use the state, and closing. */
#include <assert.h>
#include <stdio.h>
#include <string.h>
#include "../out/opp.h"
#define S(s) (const uint8_t *)(s), strlen(s)

static int text_is(uint64_t L, int i, const char *want) {
  uint8_t b[512]; int64_t n = opp_to_string(L, i, b, sizeof b);
  return n >= (int64_t)strlen(want) && !memcmp(b, want, strlen(want));
}
static int32_t add(uint64_t L, uint64_t ctx) {
  if (opp_top(L) != 2) { opp_push_string(L, S("two numbers, please")); return -1; }
  opp_push_integer(L, opp_to_integer(L, 1) + opp_to_integer(L, 2) + *(int *)ctx);
  return 1;
}
/* Calls its first argument, on the same state, with the others doubled. */
static int32_t twice(uint64_t L, uint64_t ctx) {
  int n = opp_top(L); (void)ctx;
  opp_push_value(L, 1);
  for (int i = 2; i <= n; i++) opp_push_integer(L, 2 * opp_to_integer(L, i));
  assert(opp_close(L) == -1);
  return opp_call(L, n - 1);
}
int main(void) {
  uint64_t L = opp_open();
  assert(L && opp_top(L) == 0 && opp_type(L, 1) == -1);

  assert(opp_eval(L, S("return 1, 2.5, 'x', nil, true, {10, 20, k = 'v'}"), S("=t")) == 6);
  assert(opp_type(L, 1) == 2 && opp_to_integer(L, 1) == 1);
  assert(opp_type(L, 2) == 3 && opp_to_number(L, 2) == 2.5 && opp_to_integer(L, 2) == 0);
  assert(text_is(L, 3, "x") && opp_to_string(L, 3, NULL, 0) == 1 && opp_to_string(L, 4, NULL, 0) == -1);
  assert(!opp_to_boolean(L, 4) && opp_to_boolean(L, 5) && opp_len(L, 6) == 2);
  opp_push_string(L, S("k")); assert(opp_get(L, 6) == 0 && text_is(L, -1, "v")); opp_pop(L, 1);
  int seen = 0; opp_push_nil(L);
  while (opp_next(L, 6) == 1) { seen++; opp_pop(L, 1); }
  assert(seen == 3 && opp_top(L) == 6 && opp_pop(L, 7) == -1 && opp_pop(L, 6) == 0);

  opp_push_table(L); opp_push_integer(L, 1); opp_push_number(L, 0.5); assert(opp_set(L, 1) == 0);
  opp_push_nil(L); opp_push_nil(L); assert(opp_set(L, 1) == -1); /* a nil key */
  assert(opp_get(L, 1) == -1 && opp_next(L, 1) == -1 && opp_top(L) == 1); /* no key */
  assert(opp_set_global(L, S("cfg")) == 0 && opp_top(L) == 0);
  assert(opp_eval(L, S("return cfg[1]"), S("=t")) == 1 && opp_to_number(L, 1) == 0.5); opp_pop(L, 1);

  assert(opp_eval(L, S("local x = nil + 1"), S("=t")) == -1 && text_is(L, -1, "t:1: attempt to perform arithmetic on a nil value"));
  assert(opp_eval(L, S("x ="), S("=t")) == -1 && text_is(L, -1, "t:1: unexpected symbol near <eof>")); opp_pop(L, 2);

  int bias = 100;
  opp_push_function(L, add, (uint64_t)&bias); opp_set_global(L, S("add"));
  opp_push_function(L, twice, 0); opp_set_global(L, S("twice"));
  assert(opp_eval(L, S("return add(1, 2), pcall(add, 1)"), S("=t")) == 3);
  assert(opp_to_integer(L, 1) == 103 && !opp_to_boolean(L, 2) && text_is(L, 3, "two numbers, please")); opp_pop(L, 3);
  assert(opp_eval(L, S("return twice(function(a, b) return add(a, b), collectgarbage() end, 3, 4)"), S("=t")) == 2);
  assert(opp_to_integer(L, 1) == 114); opp_pop(L, 2);
  /* A script can't change the addresses that a function of the host has. */
  assert(opp_eval(L, S("local n = 0 for i = 1, 5 do if debug.getupvalue(add, i) or debug.setupvalue(add, i, 1) then n = n + 1 end end return n, add(1, 2)"), S("=t")) == 2);
  assert(opp_to_integer(L, 1) == 0 && opp_to_integer(L, 2) == 103); opp_pop(L, 2);
  /* An error inside a callback's own call comes out as the callback's error. */
  assert(opp_eval(L, S("return pcall(twice, function() error('deep', 0) end)"), S("=t")) == 2);
  assert(!opp_to_boolean(L, 1) && text_is(L, 2, "deep")); opp_pop(L, 2);

  opp_get_global(L, S("add")); opp_push_integer(L, 5); opp_push_integer(L, 6);
  assert(opp_call(L, 2) == 1 && opp_to_integer(L, -1) == 111 && opp_top(L) == 1);
  assert(opp_call(L, 1) == -1 && opp_top(L) == 1); /* not enough values */
  /* Values on the stack survive collections and callbacks. */
  opp_eval(L, S("local t = {} for i = 1, 2e5 do t = {t[1], add(i, i)} end return 1"), S("=t"));
  assert(opp_to_integer(L, 1) == 111);

  opp_limit_memory(L, 32 << 20);
  assert(opp_eval(L, S("local ok, e = pcall(function() local t = {} while true do t = {t} end end) return e"), S("=t")) == 1);
  assert(text_is(L, -1, "not enough memory")); opp_pop(L, 1);
  assert(opp_eval(L, S("local t = {} while true do t = {t} end"), S("=t")) == -1 && text_is(L, -1, "not enough memory")); opp_pop(L, 1);
  opp_limit_memory(L, 0);

  uint64_t O = opp_open(); /* Lua 5.1 mode is for one state */
  assert(opp_lua51(O) == 0 && opp_eval(O, S("return unpack({_VERSION, 4 / 2 .. ''})"), S("=t")) == 2 && text_is(O, 1, "Lua 5.1") && text_is(O, 2, "2"));
  uint64_t U = opp_open(); /* and so is Luau mode, also for functions from here */
  assert(opp_luau(U) == 0 && opp_push_function(U, add, (uint64_t)&bias) == 0 && opp_set_global(U, S("add")) == 0);
  assert(opp_eval(U, S("local n: number = add(1, 2) n += 1 return _VERSION, `{n}`, vector.one"), S("=t")) == 3 && text_is(U, 1, "Luau") && text_is(U, 2, "104"));
  assert(opp_eval(U, S("continue = 1 error('no')"), S("=t")) == -1 && opp_close(U) == 0);
  uint64_t P = opp_open();
  assert(opp_opp(P) == 0 && opp_eval(P, S("local n n += "), S("=t")) == -1);
  opp_pop(P, 1);
  assert(opp_eval(P, S("local f = |a| -> a ?? 'none' return _VERSION, f(), ('a b'):split(' ')[2]"), S("=t")) == 3 && text_is(P, 1, "Lua 5.5") && text_is(P, 2, "none") && text_is(P, 3, "b") && opp_close(P) == 0);
  assert(opp_close(O) == 0 && opp_eval(L, S("return 4 / 2 .. ''"), S("=t")) == 1 && text_is(L, -1, "2.0")); opp_pop(L, 1);

  uint64_t B = opp_open(); /* the sandbox, with functions of ours */
  assert(opp_stopped(B) == 0 && opp_sandbox(B, 100000, 16 << 20, 0) == 0);
  assert(opp_push_function(B, add, (uint64_t)&bias) == 0 && opp_set_global(B, S("add")) == 0);
  assert(opp_eval(B, S("return io, require, debug, add(1, 2)"), S("=t")) == 4 && opp_type(B, 1) == 0 && opp_type(B, 2) == 0 && opp_type(B, 3) == 0 && opp_to_integer(B, 4) == 103);
  opp_pop(B, 4);
  assert(opp_eval(B, S("while true do pcall(function() while true do end end) end"), S("=t")) == -1 && opp_stopped(B) == 1); opp_pop(B, 1);
  assert(opp_eval(B, S("pcall(string.rep, 'x', 1 << 30) return 1"), S("=t")) == -1 && opp_stopped(B) == 1); opp_pop(B, 1);
  assert(opp_eval(B, S("error('mine')"), S("=t")) == -1 && opp_stopped(B) == 0); opp_pop(B, 1);
  assert(opp_eval(B, S("for i = 1, 90000 do end return 7"), S("=t")) == 1 && opp_to_integer(B, 1) == 7 && opp_stopped(B) == 0);
  assert(opp_lua51(B) == -1 && opp_close(B) == 0 && opp_sandbox(B, 0, 0, 0) == -1);

  uint64_t M = opp_open(); /* states are independent */
  opp_get_global(M, S("add")); assert(opp_type(M, 1) == 0 && opp_close(M) == 0);
  assert(opp_eval(L, S("setmetatable({}, {__gc = function() print('closed') end})"), S("=t")) == 0);
  assert(opp_close(L) == 0 && opp_close(L) == -1 && opp_eval(L, S("return 1"), S("=t")) == -1 && opp_top(0) == -1);
  puts("ok");
}
