# How the work is done

## Build

- `bench/pgo.sh` makes the tuned build that gets released. A plain `blood build` works too, but it's slower and needs a processor with AVX2.
- `BLOOD_CPU=x86-64-v2` keeps builds working on processors since about 2011. The scripts set it. The C library needs it as well.
- A build that should load C modules needs `--export-rt`. `libopp.so` can't have it.
- After changing the library code in `lua/mode.blood` or any opcode, run `tests/ready.sh make`. The test suite fails otherwise.
- After changing anything in `lua/`, rebuild the playground with `web/build.sh`.

## Test

`tests/run.sh ../lua` is the whole suite. It keeps an existing `out/opp`, so build that first, or it tests an old program. With `PARTS` it runs only some of its parts, as GitHub does on three machines side by side.

Every part runs on two builds: the normal one, and an *eager* one (`tests/eager.sh`) that compiles everything on first use, has the older-processor path on and checks each garbage collection twice. Most compiler bugs only show in the second.

Before calling compiler work done:

1. Add a case to `tests/loops.lua` and `tests/loops51.lua`. What LuaJIT prints for the second one goes into `loops51.txt`.
2. Check that the new test fails without the fix.
3. Run thousands of random programs of the kind that fits. `tests/fuzz.sh` runs `COUNT` of each kind. If no generator in `tests/fuzz` mixes what you changed, write one. The changes that nobody mixed are where the mistakes were.
4. Run the full suite to the end. It has found crashes that 40,000 random programs missed.
5. Run LuaJIT's benchmarks for their **output**, not only their time.

GitHub runs the suite on Linux, and Lua's tests and our benchmarks on real Windows and Intel Mac machines, after every push. Blood can't compile for Intel Macs, so Linux compiles for both (`tests/cross.sh`) and `tests/port.sh` links and tests on the target.

## Measure

- Count user cycles with `perf stat`, pinned to one fast core (`taskset -c 2`), and take the median of 3. Without pinning, about 7% of runs move to a slow core and count far too much.
- One benchmark at a time. Four at once made `coro` 1.7 times slower.
- Quote medians. Averages are pulled up by `meta` and `inherit`, whose loops mostly disappear.
- Compare tuned builds with tuned builds. Where code happens to land moves a benchmark by up to 6%, so look at instruction counts before believing a small change.
- A change may cost 1% on average and 5% on a single benchmark. More needs a good reason.
- O++ checks for Ctrl-C in every compiled loop, LuaJIT by default doesn't. That costs about 1.5% on average.

New numbers go into the table in the main `README.md`. `bench/chart.py` then draws the charts, and the website reads the same table. The text around it has to be updated by hand.

## Release

What takes long runs side by side where that is safe. Benchmarks are not: they need a quiet machine and take turns.

- **On GitHub**, a branch `release-VERSION` starts everything. `tuned` builds the ARM64 Linux program of the release, then `tuned-suite` tests that program while the three `speed` jobs measure it. If those got different processors (`CPU part` in their logs), run the odd one again before publishing: `fill.py` refuses such numbers. Don't also start the speed job on `main` before a release: it measures the same twice.
- **Here**, `out/dev/release` has the scripts (not in git): `local.sh VERSION` does steps 1, 4 and 5 and the x86-64 measurements, `publish.sh VERSION RUN` publishes, and `fill.py` writes the numbers into the README and the website. Start `local.sh` right after the push; it does not wait for GitHub.
- **Slow engines run less often**: PUC Lua 3 times instead of 5, and what is not published (O++ and Luau without their compilers) once. They had taken more than half of the time.

1. The full suite, LuaJIT's own tests and the real programs pass on the exact build that will be released.
2. Raise the version in `cli/main.blood`.
3. Push a branch `release-VERSION`. `release.yml` then builds and tests everything, packs all archives but the Linux one for x86-64 (`tests/pack.sh`) and tries each on its system (`tests/open.sh`). They are its artifact `release`; nothing is published. The one for x86-64 Linux is built on AlmaLinux 9, so that it runs with glibc 2.34, and packed here.
4. Pack x86-64 Linux in a container of Ubuntu 24.04 with `rpm`, `xz-utils`, `python3` and `binutils`: `tests/pack.sh linux-x86_64 PROGRAM DIR` makes the `.tar.xz`, the `.deb` and the `.rpm` (`tests/pkg.sh`). `tests/install.sh IMAGE PACKAGE` installs, tries and removes a package: Debian 12, Ubuntu 22.04, Fedora, AlmaLinux 9.
5. Check all files for private paths with `strings`.
6. The archives need `LICENSE` and `LICENSE-fpfmt`.
7. Publish, then update the README, the install page, the website and the article. They must not link to a release before it exists.
8. Homebrew and Scoop: `tests/taps.sh VERSION DIR`, with the release's `.sha256` files in DIR, writes `oplusplus.rb` and `oplusplus.json`. They belong into `Formula` of [homebrew-tap](https://github.com/lutvzn/homebrew-tap) and `bucket` of [scoop-bucket](https://github.com/lutvzn/scoop-bucket). Then start the workflow `taps` by hand: it installs the newest release from both.

Measure the 61 benchmarks of the website before publishing, not after: in 0.6 only they showed that `mandel` had become 1.57 times as slow. GitHub's ARM64 machines have two kinds of processors, so compare two versions only within one run (`arm64.yml` with `speed` and `bases`).
