"""The benchmarks of LuaJIT and Luau, with several engines that take turns: bench/all.py ROUNDS NAME[:ROUNDS]=COMMAND..., medians in ms and, in brackets, the
middle half of the times as a part of that. Slow engines can have fewer rounds. NAME: `lua...` is Lua 5.5, others are as LuaJIT. bench/luajit.sh and bench/luau.sh have the lists and must
have run once, as they download the programs. Then speeds against the first engine: geometric mean and median. ONLY="name..." chooses some."""
import math, os, re, subprocess, sys, time
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
rounds = int(sys.argv[1]); engines = [a.split("=", 1) for a in sys.argv[2:]]; most = {n.split(":")[0]: int((n + ":%d" % rounds).split(":")[1]) for n, _ in engines}; engines = [(n.split(":")[0], c) for n, c in engines]; only = os.environ.get("ONLY", "").split()
def listed(name): return [l.split() for l in re.search(r"<<'P'\n(.*?)\nP\n", open(os.path.join(root, "bench", name)).read(), re.S)[1].split("\n")]
lj, lu = os.path.join(root, "out/luajit-bench"), os.path.join(root, "out/luau-bench/bench/tests")
jobs = [(l[0], os.path.join(lj, "bench"), l[0] + ".lua", l[1], os.path.join(lj, "results", l[2]) if len(l) > 2 else os.devnull, None) for l in listed("luajit.sh")]
jobs += [("luau." + l[0].split("/")[-1], lu, l[0] + ".lua", l[1], os.devnull, "luau") for l in listed("luau.sh")]
speed, bad = {n: [] for n, _ in engines}, 0
for name, cwd, f, arg, stdin, compat in jobs:
    if only and name not in only: continue
    times, said = {n: [] for n, _ in engines}, {}
    for r in range(rounds):
        for k in range(len(engines)):
            n, cmd = engines[(k + r) % len(engines)]
            if len(times[n]) >= most[n]: continue
            env = dict(os.environ); env.pop("LUA_INIT", None)
            if compat or n.startswith("lua5"): env["LUA_INIT"] = "@%s/bench/compat/%s.lua" % (root, compat or "lua55")
            with open(stdin, "rb") as i:
                t = time.perf_counter()
                try: p = subprocess.run(cmd.split() + [f, arg], cwd=cwd, env=env, stdin=i, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=300); out = (p.returncode, p.stdout)
                except subprocess.TimeoutExpired: out = "too slow"
                times[n].append((time.perf_counter() - t) * 1000)
                if out == "too slow" or out[0]: print("FAILED:", name, n); bad = 1
            if name != "series" and said.setdefault(n.startswith("lua5"), out) != out: print("OUTPUT DIFFERS:", name, n); bad = 1
    line = "%-24s" % name; first = None
    for n, _ in engines:
        t = sorted(times[n]); m = t[len(t) // 2]; first = first or m; speed[n].append(first / m)
        line += "  %s %7.0f (%2.0f%%)" % (n, m, (t[len(t) * 3 // 4] - t[len(t) // 4]) / m * 100)
    print(line, flush=True)
for n, _ in engines:
    s = sorted(speed[n]); print("%-10s mean %.3f  median %.3f of %s, %d programs" % (n, math.exp(sum(map(math.log, s)) / len(s)), s[len(s) // 2], engines[0][0], len(s)))
sys.exit(bad)
