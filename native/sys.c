/* What O++ needs from the system besides Blood's `std`: memory for machine code, Ctrl-C, and the C library. */
#ifndef _WIN32
#define _GNU_SOURCE
#endif
#pragma STDC FP_CONTRACT OFF
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#ifdef __x86_64__
#include <cpuid.h>
#endif
#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#else
#include <signal.h>
#include <sys/mman.h>
#include <unistd.h>
#include <sys/time.h>
#ifdef __GLIBC__
#include <malloc.h>
#endif
#endif

/* The code area of a state: pages are writable or executable, never both. Only address space until it is used. */
static uintptr_t page(void) {
#ifdef __x86_64__
  return 4096;
#elif defined(_WIN32)
  static SYSTEM_INFO i;
  if (!i.dwPageSize) GetSystemInfo(&i);
  return i.dwPageSize;
#else
  static uintptr_t size;
  return size ? size : (size = (uintptr_t)sysconf(_SC_PAGESIZE));
#endif
}

static char *reserve(uint64_t size) {
#if !defined(__x86_64__) && !defined(__aarch64__)
  (void)size;
  return NULL;
#elif defined(_WIN32)
  return VirtualAlloc(NULL, size, MEM_RESERVE, PAGE_NOACCESS);
#else
  void *p = mmap(NULL, size, PROT_READ | PROT_EXEC, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
  return p == MAP_FAILED ? NULL : p;
#endif
}
static int writable(char *at, size_t n) {
#ifdef _WIN32
  return VirtualAlloc(at, n, MEM_COMMIT, PAGE_READWRITE) != NULL;
#else
  return mprotect(at, n, PROT_READ | PROT_WRITE) == 0;
#endif
}
static int executable(char *at, size_t n) {
#ifdef _WIN32
  DWORD old;
  return VirtualProtect(at, n, PAGE_EXECUTE_READ, &old) && FlushInstructionCache(GetCurrentProcess(), at, n);
#else
  if (mprotect(at, n, PROT_READ | PROT_EXEC)) return 0;
#ifdef __aarch64__
  /* Its caches for code and data do not know of each other. */
  __builtin___clear_cache(at, at + n);
#endif
  return 1;
#endif
}
/* Copies code to offset `at` of the area, which it makes if `base` is 0. The area, or 0: then none of its code may run any more. */
uint64_t opp_s_install(uint64_t base, uint64_t size, uint64_t at, const uint8_t *code, size_t n) {
  char *area = base ? (char *)(uintptr_t)base : reserve(size);
  if (!area) return 0;
  char *from = (char *)((uintptr_t)(area + at) & ~(page() - 1));
  size_t len = (size_t)(area + at + n - from + page() - 1) & ~(size_t)(page() - 1);
  if (!writable(from, len)) return 0;
  memcpy(area + at, code, n);
  return executable(from, len) ? (uint64_t)(uintptr_t)area : 0;
}
void opp_s_free(uint64_t base, uint64_t size) {
#ifdef _WIN32
  (void)size;
  VirtualFree((void *)(uintptr_t)base, 0, MEM_RELEASE);
#else
  munmap((void *)(uintptr_t)base, size);
#endif
}

/* As in `Vm.target`: 1 for ARM64, 2 if C's `char` has no sign, 4 for a Mac, 8 for a BSD. */
uint32_t opp_s_target(void) {
  uint32_t t = (char)-1 > 0 ? 2 : 0;
#ifdef __aarch64__
  t |= 1;
#endif
#ifdef __APPLE__
  t |= 4;
#elif defined(__FreeBSD__)
  t |= 8;
#endif
  return t;
}

/* 0 if the processor is too old for how O++ is built (x86-64-v2), 2 if it has FMA and BMI2, else 1. */
int32_t opp_s_cpu(void) {
#ifdef __x86_64__
  const unsigned old = 1u << 9 | 1u << 13 | 1u << 19 | 1u << 20 | 1u << 23; /* SSSE3, CMPXCHG16B, SSE4.1, SSE4.2, POPCNT */
  const unsigned avx = 1u << 12 | 1u << 27 | 1u << 28;                      /* FMA, XGETBV, AVX */
  unsigned a, b, c, d;
  if (!__get_cpuid(1, &a, &b, &c, &d) || (c & old) != old) return 0;
  if ((c & avx) != avx || !__get_cpuid_count(7, 0, &a, &b, &c, &d) || !(b & 1u << 8)) return 1;
  __asm__("xgetbv" : "=a"(a), "=d"(d) : "c"(0));
  return (a & 6) == 6 ? 2 : 1; /* whether the system keeps the registers too */
#else
  return 1;
#endif
}

/* The state that Ctrl-C interrupts. Its flag gets its own address, and there is no room for calls any more. */
static uint64_t *volatile watched;
static volatile unsigned flag, limits;
static volatile unsigned struck, ticks;
static void halt(uint64_t *w) {
  ((volatile uint64_t *)w)[flag] = (uint64_t)(uintptr_t)w;
  ((volatile uint64_t *)w)[limits] = 0;
  ((volatile uint64_t *)w)[limits + 1] = 0;
}
static int interrupt(void) {
  uint64_t *w = watched;
  if (!w) return 0;
  watched = NULL;
  struck = 1;
  halt(w);
  return 1;
}
#ifdef _WIN32
static BOOL WINAPI on_event(DWORD e) { return e == CTRL_C_EVENT && interrupt(); }
#else
static void on_signal(int s) { (void)s; interrupt(); }
#endif
void opp_s_watch(uint64_t *state, uint32_t stop, uint32_t limit, int32_t on) {
  flag = stop;
  limits = limit;
  watched = on ? state : NULL;
#ifdef _WIN32
  static int set;
  if (!set) set = SetConsoleCtrlHandler(on_event, TRUE);
#else
  struct sigaction a;
  memset(&a, 0, sizeof a);
  a.sa_handler = on ? on_signal : SIG_DFL;
  a.sa_flags = SA_RESETHAND;
  sigaction(SIGINT, &a, NULL);
#endif
}

/* For `jit.profile`: halts the state every `ms` milliseconds of processor time (on Windows, of real time), until `ms`
   is 0. Whether that is possible. */
static uint64_t *volatile sampled;
#ifdef _WIN32
static VOID CALLBACK on_tick(PVOID p, BOOLEAN fired) {
  (void)p, (void)fired;
#else
static void on_tick(int s) {
  (void)s;
#endif
  uint64_t *w = sampled;
  if (w) ticks++, halt(w);
}
int32_t opp_s_sample(uint64_t *state, uint32_t stop, uint32_t limit, uint32_t ms) {
  flag = stop;
  limits = limit;
  sampled = ms ? state : NULL;
#ifdef _WIN32
  static HANDLE timer;
  if (timer) DeleteTimerQueueTimer(NULL, timer, INVALID_HANDLE_VALUE);
  timer = NULL;
  return !ms || CreateTimerQueueTimer(&timer, NULL, on_tick, NULL, ms, ms, 0);
#else
  struct itimerval t;
  t.it_interval.tv_sec = ms / 1000;
  t.it_interval.tv_usec = ms % 1000 * 1000;
  t.it_value = t.it_interval;
  if (ms) {
    struct sigaction a;
    memset(&a, 0, sizeof a);
    a.sa_handler = on_tick;
    a.sa_flags = SA_RESTART;
    sigaction(SIGPROF, &a, NULL);
  }
  return setitimer(ITIMER_PROF, &t, NULL) == 0;
#endif
}
/* For `opp --test`: halts the state after `ms` milliseconds, as Ctrl-C does, and then each time that it goes on after the error,
   until `ms` is 0. Whether it had to. */
static uint64_t *volatile timed;
static volatile unsigned late;
#ifdef _WIN32
static VOID CALLBACK on_time(PVOID p, BOOLEAN fired) {
  (void)p, (void)fired;
#else
static void on_time(int s) {
  (void)s;
#endif
  uint64_t *w = timed;
  if (w) late = struck = 1, halt(w);
}
int32_t opp_s_deadline(uint64_t *state, uint32_t stop, uint32_t limit, uint32_t ms) {
  int32_t was = (int32_t)late;
  flag = stop;
  limits = limit;
  timed = ms ? state : NULL;
  late = 0;
#ifdef _WIN32
  static HANDLE timer;
  if (timer) DeleteTimerQueueTimer(NULL, timer, INVALID_HANDLE_VALUE);
  timer = NULL;
  if (ms) CreateTimerQueueTimer(&timer, NULL, on_time, NULL, ms, 0, 0);
#else
  struct itimerval t;
  memset(&t, 0, sizeof t);
  if (ms) {
    t.it_value.tv_sec = ms / 1000;
    t.it_value.tv_usec = ms % 1000 * 1000;
    struct sigaction a;
    memset(&a, 0, sizeof a);
    a.sa_handler = on_time;
    a.sa_flags = SA_RESTART;
    sigaction(SIGALRM, &a, NULL);
  }
  setitimer(ITIMER_REAL, &t, NULL);
#endif
  if (!ms && was) struck = 0;
  return was;
}
/* For `opp --sandbox`: ends the process after `s` seconds of processor time, or on Windows of any time. Whatever it is doing then, such as
   matching a pattern in one endless step, so what it has printed last may be lost. */
#ifdef _WIN32
static VOID CALLBACK on_end(PVOID p, BOOLEAN fired) {
  (void)p, (void)fired;
  static const char m[] = "opp: stopped by the sandbox: too much time\n";
  DWORD n;
  WriteFile(GetStdHandle(STD_ERROR_HANDLE), m, sizeof m - 1, &n, NULL);
  TerminateProcess(GetCurrentProcess(), 1);
}
#else
static void on_end(int s) {
  (void)s;
  static const char m[] = "opp: stopped by the sandbox: too much time\n";
  ssize_t n = write(2, m, sizeof m - 1);
  (void)n;
  _exit(1);
}
#endif
void opp_s_time_limit(uint32_t s) {
#ifdef _WIN32
  static HANDLE timer;
  if (timer) DeleteTimerQueueTimer(NULL, timer, INVALID_HANDLE_VALUE);
  timer = NULL;
  CreateTimerQueueTimer(&timer, NULL, on_end, NULL, s * 1000, 0, 0);
#else
  struct sigaction a;
  memset(&a, 0, sizeof a);
  a.sa_handler = on_end;
  sigaction(SIGPROF, &a, NULL);
  struct itimerval t;
  memset(&t, 0, sizeof t);
  t.it_value.tv_sec = s;
  setitimer(ITIMER_PROF, &t, NULL);
#endif
}
/* Why the state was halted: how many samples are due, plus 2^31 for Ctrl-C. */
uint32_t opp_s_halted(void) {
  unsigned n = ticks, c = struck;
  ticks = struck = 0;
  if (late && timed) struck = 1, halt(timed);
  return (n & 0x7fffffff) | (c ? 0x80000000u : 0);
}

/* In the order of the `LM_` constants. */
uint64_t opp_s_math(uint64_t f) {
  static double (*const one[])(double) = { sin, cos, tan, asin, acos, NULL, exp, log, log2, log10 };
  static double (*const two[])(double, double) = { pow, fmod };
  static double (*const more[])(double) = { cosh, sinh, tanh };
  if (f > 12) return (uint64_t)(uintptr_t)more[f - 13];
  return (uint64_t)(uintptr_t)(f == 5 ? (void *)atan2 : f < 10 ? (void *)one[f] : (void *)two[f - 10]);
}

/* Microseconds of processor time, or -1. */
int64_t opp_s_clock(void) {
#ifdef _WIN32
  /* `clock` counts real time there. */
  FILETIME made, ended, kernel, user;
  if (!GetProcessTimes(GetCurrentProcess(), &made, &ended, &kernel, &user)) return -1;
  return (int64_t)((((uint64_t)kernel.dwHighDateTime + user.dwHighDateTime) << 32) + kernel.dwLowDateTime + user.dwLowDateTime) / 10;
#elif defined(__FreeBSD__)
  /* `clock` only counts in steps of 1/128 s there. */
  struct timespec t;
  if (clock_gettime(CLOCK_PROCESS_CPUTIME_ID, &t)) return -1;
  return (int64_t)t.tv_sec * 1000000 + t.tv_nsec / 1000;
#else
  clock_t c = clock();
  return c == (clock_t)-1 ? -1 : (int64_t)c * (1000000 / CLOCKS_PER_SEC);
#endif
}

/* Local time as C has it. */
static int local(int64_t t, struct tm *x) {
  time_t at = (time_t)t;
#ifdef _WIN32
  return localtime_s(x, &at) == 0;
#else
  tzset();
  return localtime_r(&at, x) != NULL;
#endif
}
int64_t opp_s_zone(int64_t t, int32_t *dst) {
  struct tm x;
  if (!local(t, &x)) return 0;
  *dst = x.tm_isdst > 0;
#ifdef _WIN32
  return (int64_t)_mkgmtime64(&x) - t;
#else
  return x.tm_gmtoff;
#endif
}
uint64_t opp_s_zone_name(int64_t t, uint8_t *out, size_t n) {
  struct tm x;
  return local(t, &x) ? strftime((char *)out, n, "%Z", &x) : 0;
}
int64_t opp_s_mktime(const int32_t *f) {
  struct tm x = { .tm_year = f[0], .tm_mon = f[1], .tm_mday = f[2], .tm_hour = f[3], .tm_min = f[4], .tm_sec = f[5], .tm_isdst = f[6] };
  time_t t = mktime(&x);
  return t == (time_t)-1 ? INT64_MIN : (int64_t)t;
}

/* On Windows Blood's descriptors are not the C library's, so `io.popen` runs the command to its end there. */
uint64_t opp_s_popen(const char *cmd, int32_t write, int32_t *fd) {
#ifdef _WIN32
  (void)cmd; (void)write; (void)fd;
  return 0;
#else
  FILE *p = popen(cmd, write ? "w" : "r");
  if (p) *fd = fileno(p);
  return (uint64_t)(uintptr_t)p;
#endif
}
int32_t opp_s_pclose(uint64_t p) {
#ifdef _WIN32
  (void)p;
  return 0;
#else
  return pclose((FILE *)(uintptr_t)p);
#endif
}

void opp_s_trim(void) {
#ifdef __GLIBC__
  malloc_trim(0);
#endif
}
/* With the first large block, Blood's runtime tells glibc to keep blocks up to 32 MB in the heap, where one that grows past
   that is copied. glibc's own way, which adapts to what the program frees, moves the pages. The runtime leaves it alone if
   this variable is there: call with 1 before that block and with 0 after it. */
void opp_s_keep_malloc(int32_t on) {
#ifdef __GLIBC__
  static int ours;
  if (on) ours = !getenv("GLIBC_TUNABLES") && !setenv("GLIBC_TUNABLES", "", 0);
  else if (ours) unsetenv("GLIBC_TUNABLES");
#else
  (void)on;
#endif
}
/* Unlike Blood's own exit, runs what C modules registered with `atexit`. */
void opp_s_exit(int32_t code) { exit(code); }

#ifdef _WIN32
void opp_win_swap(void **save, void *to) {
  *save = IsThreadAFiber() ? GetCurrentFiber() : ConvertThreadToFiberEx(NULL, FIBER_FLAG_FLOAT_SWITCH);
  SwitchToFiber(to);
}
void *opp_win_fiber(void *old, void (*start)(void)) {
  if (old) DeleteFiber(old);
  void *f = CreateFiberEx(0, 1 << 20, FIBER_FLAG_FLOAT_SWITCH, (LPFIBER_START_ROUTINE)(void *)start, NULL);
  if (!f) abort();
  return f;
}
void *opp_win_open(const char *path) { return LoadLibraryA(path); }
/* `lib` NULL is the program and what C programs normally use. */
void *opp_win_find(void *lib, const char *name) {
  if (lib) return (void *)GetProcAddress((HMODULE)lib, name);
  static const char *const usual[] = { NULL, "ucrtbase.dll", "msvcrt.dll", "kernel32.dll", "user32.dll", "gdi32.dll" };
  for (int i = 0; i < 6; i++) {
    HMODULE h = i ? LoadLibraryA(usual[i]) : GetModuleHandleA(NULL);
    void *p = h ? (void *)GetProcAddress(h, name) : NULL;
    if (p) return p;
  }
  return NULL;
}
size_t opp_win_why(char *out, size_t n) {
  DWORD k = FormatMessageA(FORMAT_MESSAGE_FROM_SYSTEM | FORMAT_MESSAGE_IGNORE_INSERTS | FORMAT_MESSAGE_MAX_WIDTH_MASK, NULL, GetLastError(), 0, out, (DWORD)n, NULL);
  while (k && out[k - 1] == ' ') k--;
  if (k) out[k] = 0;
  return k;
}
#endif
