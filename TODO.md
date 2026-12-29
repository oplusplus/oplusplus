# To do

In this order. Background is in [`notes/status.md`](notes/status.md).

- [ ] **Find out whether `gc` is still 15% slower** (and `trees` 4%) than before version 0.4. It came with the change that lets a compiled loop go on inside a function's machine code (`framed` in `lua/tcode.blood`). Check first whether it is the change itself or only how the tuned build turned out.
- [ ] **The slowest of the 61 published benchmarks** against LuaJIT, measured with 0.6. x86-64: `sieve` 0.64x, `basic` 0.70x, `raytrace` 0.71x, `scimark` 0.73x, `ray` 0.77x. ARM64 (Neoverse N2): `scimark` 0.56x, `sieve` 0.58x, `recursive-ack` 0.59x. `basic`, `trig` and `queen` were looked at on 28 December (see `AGENTS.md`): `basic` is at about 0.87x on average, as LuaJIT's own time varies, and `queen` runs 9% fewer instructions on ARM64. Left there: calls, as in `recursive-ack`, with 2.8 times LuaJIT's instructions.
- [ ] **A separate loop for each system in `ecs`**, only if other programs would gain too. Its systems go through one loop in tiny-ecs, which is made for one of them. Three copies of that loop in the library gain 14% (264 to 228M cycles, 28 December), so no more than that is in it.

- [ ] **Try what x86-64-v3 processors can do.** Two separate experiments, each kept only if it clearly gains
  something; compare as described under "How to measure small gains" in `AGENTS.md`. Expected: little, as v2 cost 0.4% on
  average when it was chosen (24 benchmarks, `sieve` 3%).
  1. The whole program built with `BLOOD_CPU=x86-64-v3` in `bench/pgo.sh`, against the v2 build of the same code. If it
     pays, decide how to ship it, since the download has to run on processors since about 2011.
  2. AVX's three-operand instructions for floats in machine code, where `Jit.newer` is set (it already checks for AVX), so
     that copies go away as they did on ARM64 (`Asm.origin`). Look at `n-body`, `mandel` and `scimark` first. The code
     for older processors stays, and the eager build (`OLD_CPU`) has to keep testing it.

  Not planned: v4 (AVX-512). There is no processor here to test it on, and it is mostly for many equal values at once.

- [ ] **WinGet**, put off. What it takes is in `notes/status.md` under "Put off".

## Ideas for the loop compiler

What is left of the plan from before 0.4. What was done and what gained nothing is in `AGENTS.md`. Measure first what each could gain.

- [ ] Join bounds checks with constant distances, and leave out those that follow from others. Never across a round in which the index may wrap or change its type.
- [ ] More rules for constants: shifts, rotations and masks in a row, `(a + 1) + 2`, and conversions that change nothing.
- [ ] Better choice of what stays in registers around calls.
- [ ] `putf` and `put` of LuaJIT's `string.buffer` without leaving machine code.
