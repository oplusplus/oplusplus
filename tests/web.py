"""web.py OPP MODULE [BROWSER...]: the tests that call no C functions or other programs, in the playground's module and in Node, or with a
command that opens a page in a browser, in all modes.
Compiled or not, a test has to print what it prints in OPP."""
import json, os, subprocess, sys, time
from concurrent.futures import ThreadPoolExecutor
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
opp, module = map(os.path.abspath, sys.argv[1:3])
def run(cmd, limit=110):
    t = time.time()
    try: p = subprocess.run(cmd, cwd=root, env=dict(os.environ, OPP_WASM=module, LUA_PATH="./?.lua;./tests/opp/?.lua"), stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=limit)
    except subprocess.TimeoutExpired: return None, "too slow", limit
    return p.returncode, p.stdout.decode("utf-8", "replace").replace(cmd[0] + ": ", ""), time.time() - t
browser = " ".join(sys.argv[3:])
def differ(want, got, may=0):
    a, b = want[1].split("\n"), got[1].split("\n")
    d = [(x[:150], y[:150]) for x, y in zip(a, b) if x != y]
    if want[0] != got[0] or len(a) != len(b) or len(d) > may: return (want[0], got[0], len(a), len(b), len(d), d[:1] or got[1][-150:])
def one(job):
    f, mode = job
    want, full = (run([opp, "-m", "1000"] + mode + off + [f]) for off in (["-joff"], []))
    plain, got = (seen[json.dumps(mode + off + [f])] if browser else run(["node", "web/opp.mjs"] + mode + off + [f]) for off in (["-joff"], []))
    may = MAY.get(f[6:].rsplit(".", 1)[0], 0)
    return job, differ(want, plain, may), differ(full, got, may), "%.1f and %.1f s" % (plain[2], got[2])
# Not here: ffi, callbacks, pointers and cmod (they call C functions), ready, text, lfs and luau/require (files), limit and memory (options
# of opp, /proc), interrupt (a page ends its worker).
MODES = {"": "loops builtins numbers jit calls rounded", "--lua51": "lua51 old51 lists51", "--luajit": "luajit syntax rules nans old2 buffer cdata carray decode ffi2",
         "--lua51 --luajit": "bit late late2 old loops51", " --lua51 --luajit": "returns objects lookups heads order far layouts edges funcs newlist crowded gc area peak restock bytecode ipairs counts types queue hold swapped"}
# Lines that may differ from OPP: C's sin, tan, log and pow round the last bit in another way, and there is no shell and no
# profiler.
MAY = {"loops": 1, "numbers": 4, "lua51": 1, "late": 1, "late2": 1, "rules": 1}
jobs = [("tests/%s.lua" % t, [m] if m else []) for ms, ts in MODES.items() for t in ts.split() for m in (ms.split(" ") if ms else [""])]
jobs += [("tests/luau/" + t, ["--luau"]) for t in sorted(os.listdir(root + "/tests/luau")) if t.endswith(".luau") and t != "require.luau"]
jobs += [("tests/opp/%s.opp" % t, []) for t in ("expressions", "statements", "library")]
if browser:
    todo = [m + o + [f] for f, m in jobs for o in (["-joff"], [])]
    p = subprocess.run(["node", "web/opp.mjs", "--browser", browser], cwd=root, env=dict(os.environ, OPP_WASM=module, LUA_PATH="./?.lua;./tests/opp/?.lua"), input=json.dumps(todo).encode(), stdout=subprocess.PIPE, timeout=1500)
    seen = {json.dumps(t): (c, o, ms / 1000) for t, (c, o, ms) in zip(todo, json.loads(p.stdout))}
bad = 0
def results():
    # These compare times that they measure, so nothing else runs meanwhile.
    timed = [j for j in jobs if j[0] in ("tests/area.lua", "tests/peak.lua", "tests/restock.lua")]
    with ThreadPoolExecutor(3) as pool: yield from pool.map(one, [j for j in jobs if j not in timed])
    yield from map(one, timed)
for (f, m), a, b, t in results():
    if a: print("FAIL interpreted", f, *m, t, a, flush=True)
    if b: print("FAIL compiled", f, *m, t, b, flush=True)
    bad += bool(a or b)
print("%d of %d tests are right in WebAssembly" % (len(jobs) - bad, len(jobs)))
sys.exit(bad != 0)
