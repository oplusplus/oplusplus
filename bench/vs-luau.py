#!/usr/bin/env python3
"""O++ in Luau mode against Luau's own program: bench/vs-luau.py ROUNDS LUAU OPP. The benchmarks of LuaJIT and Luau, taking turns; median ms, or with
CYCLES=1 millions of user cycles (needs perf). Speeds are Luau's compiler (-O2 --codegen) and interpreter (-O2, run only once) divided by O++. Both get the same file: the
program behind a few lines with what Luau lacks. bench/luajit.sh and bench/luau.sh have the lists and must have run once. ONLY="name..." chooses some.
Left out: what reads its input, which Luau's program can't, and `series`, which prints times."""
import os, re, statistics as st, subprocess, sys, tempfile, time
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); rounds, luau, opp = int(sys.argv[1]), *sys.argv[2:4]
only, cycles = os.environ.get("ONLY", "").split(), "CYCLES" in os.environ
def listed(name): return [l.split() for l in re.search(r"<<'P'\n(.*?)\nP\n", open(os.path.join(root, "bench", name)).read(), re.S)[1].split("\n")]
def text(*path): return open(os.path.join(root, "out", *path)).read()
start = open(os.path.join(root, "bench/compat/luau-own.luau")).read()
jobs = [("LuaJIT", l[0], text("luajit-bench/bench", l[0] + ".lua"), l[1]) for l in listed("luajit.sh") if len(l) < 3 and l[0] != "series"]
jobs += [("Luau", l[0].split("/")[-1], text("luau-bench/bench/tests", l[0] + ".lua"), l[1]) for l in listed("luau.sh")]
engines = [[luau, "-O2", "--codegen"], [luau, "-O2"], [opp, "--luau"]]
d = tempfile.mkdtemp(); f, count = d + "/program.luau", d + "/count"; bad, speeds = 0, ([], [])
for source, name, program, arg in jobs:
    if only and name not in only: continue
    lib = "function modules.scimark_lib(...) %s\nend\n" % text("luajit-bench/bench/scimark_lib.lua") if name.startswith("scimark-") else ""
    runs = "function modules.bench_support() return { runCode = function(f, name) for _ = 1, %s do f() end print(name) end } end\n" % arg if source == "Luau" else ""
    open(f, "w").write(start + lib + runs + program + "\nflush()\n")
    times, said = [[], [], []], set()
    for r in range(rounds):
        for k in range(3):
            k = (k + r) % 3
            if k == 1 and times[k]: continue
            cmd = engines[k] + [f] + (["-a"] if k < 2 else []) + ([arg] if source == "LuaJIT" else [])
            if cycles: cmd = ["taskset", "-c", "4", "perf", "stat", "-x,", "-o", count, "-e", "cpu_core/cycles/u"] + cmd
            t = time.perf_counter(); p = subprocess.run(cmd, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=300); t = (time.perf_counter() - t) * 1000
            if cycles: t = int(re.search(r"^(\d+),", open(count).read(), re.M)[1]) / 1e6
            times[k].append(t); said.add(p.stdout)
            if p.returncode: print("FAILED:", name, engines[k], p.stdout[-300:].decode("latin1"))
    if len(said) > 1: print("OUTPUT DIFFERS:", name); bad = 1
    m = [st.median(t) for t in times]
    for k in 0, 1: speeds[k].append(m[k] / m[2])
    print("%s %s %.4f %.4f  %s" % (source, name, m[0] / m[2], m[1] / m[2], " ".join("%.1f" % x for x in m)), flush=True)
for k, n in (0, "--codegen"), (1, "interpreter"): print("O++ against Luau's %s: mean %.3f, median %.3f of %d" % (n, st.geometric_mean(speeds[k]), st.median(speeds[k]), len(speeds[k])))
sys.exit(bad)
