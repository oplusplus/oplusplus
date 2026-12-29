/* The parts of native/ffi.c that need no system, for WebAssembly, where there is no C library: what they take from one is here. */
#include <stddef.h>
#include <stdint.h>
#define OPP_WEB
#define memcpy __builtin_memcpy
#define memmove __builtin_memmove
#define memset __builtin_memset
#define memcmp __builtin_memcmp
void *blood_alloc(size_t n, size_t align);
void blood_free(void *p, size_t n);

/* Before each piece: where it really begins, and its size from there. */
typedef struct { char *at; size_t size; } Head;
static int posix_memalign(void **p, size_t align, size_t n) {
  if (n > 0x7fffffff || align > 0x100000) return 1;
  size_t size = n + align + sizeof(Head);
  char *at = blood_alloc(size, 16);
  if (!at) return 1;
  Head *h = (Head *)(((uintptr_t)at + sizeof(Head) + align - 1) / align * align) - 1;
  h->at = at;
  h->size = size;
  *p = h + 1;
  return 0;
}
static void *malloc(size_t n) { void *p; return posix_memalign(&p, 16, n) ? NULL : p; }
static void *calloc(size_t k, size_t n) { void *p = malloc(k * n); if (p) memset(p, 0, k * n); return p; }
static void free(void *p) { if (p) { Head h = ((Head *)p)[-1]; blood_free(h.at, h.size); } }
static void *realloc(void *p, size_t n) {
  void *q = malloc(n);
  if (!q || !p) return q;
  Head *h = (Head *)p - 1;
  size_t had = h->size - (size_t)((char *)p - h->at);
  memcpy(q, p, had < n ? had : n);
  free(p);
  return q;
}
static void *memchr(const void *s, int c, size_t n) { for (const uint8_t *p = s; n--; p++) if (*p == (uint8_t)c) return (void *)p; return NULL; }
static char *strchr(const char *s, int c) { for (; *s != (char)c; s++) if (!*s) return NULL; return (char *)s; }
static size_t strlen(const char *s) { size_t n = 0; while (s[n]) n++; return n; }
/* Only for "%.14g" of a whole number from 1e14 on, as `put_int` has it. */
static int snprintf(char *t, size_t size, const char *how, double x) {
  (void)size; (void)how;
  uint64_t u = (uint64_t)(x < 0 ? -x : x), ten = 1;
  int e = 13, n = 0, last = 13;
  while (u / ten >= 100000000000000) { ten *= 10; e++; }
  uint64_t q = u / ten, r = u % ten;
  if (r > ten / 2 || (ten > 1 && r == ten / 2 && q & 1)) q++;
  if (q == 100000000000000) { q /= 10; e++; }
  char d[14];
  for (int i = 13; i >= 0; i--) { d[i] = (char)('0' + q % 10); q /= 10; }
  while (last > 0 && d[last] == '0') last--;
  if (x < 0) t[n++] = '-';
  t[n++] = d[0];
  if (last) t[n++] = '.';
  for (int i = 1; i <= last; i++) t[n++] = d[i];
  t[n++] = 'e'; t[n++] = '+'; t[n++] = (char)('0' + e / 10); t[n++] = (char)('0' + e % 10);
  return n;
}
#include "../native/ffi.c"

uint64_t opp_c_copy(const uint8_t *s, size_t n) {
  char *p = malloc(n + 1);
  if (!p) __builtin_trap();
  memcpy(p, s, n);
  p[n] = 0;
  return (uint64_t)(uintptr_t)p;
}
void opp_c_free(uint64_t p) { free((void *)(uintptr_t)p); }
void opp_c_read(uint8_t *out, uint64_t at, uint64_t n) { memcpy(out, (void *)(uintptr_t)at, n); }
typedef uint32_t Piece(uint32_t vm);
void opp_w_run(void *vm, uint32_t at) { while (at) at = ((Piece *)(uintptr_t)at)((uint32_t)(uintptr_t)vm); }
extern double opp_math(uint32_t f, double x, double y);
uint64_t opp_w_math(void) { return (uintptr_t)opp_math; }
#include "step.c"
