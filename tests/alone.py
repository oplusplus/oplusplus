"""alone.py OPP [COUNT [SEED]]: random programs of tests/fuzz, COUNT of each kind, whose output with OPP has to be as with its interpreter alone.
For systems that have no other Lua to compare with. What differs stays in out/fuzz. OPP can be web/opp.mjs. In the environment, KINDS
are the only ones to run, JOBS is how many run at once, and OPTS are more options for OPP."""
import glob, os, random, re, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
opp, count = os.path.abspath(sys.argv[1]), int(sys.argv[2]) if len(sys.argv) > 2 else 20
seed = int(sys.argv[3]) if len(sys.argv) > 3 else random.randrange(10**8)
here = os.path.dirname(os.path.abspath(__file__))
work = tempfile.mkdtemp()
OLD = "ffi carray big mixed made sums".split()
BOTH = "joins keys patterns clears objects constructors closures copies descend stacks nested order ccalls".split()
def run(args, limit):
    try: p = subprocess.run([opp, "-m", "1500"] + os.environ.get("OPTS", "").split() + args, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=limit, cwd=work)
    except subprocess.TimeoutExpired: return None
    return p.returncode, re.sub(rb"skipping \d{6,} levels", b"skipping levels", p.stdout)
def one(job):
    kind, n = job
    name = os.path.join(work, "%s-%d.lua" % job)
    p = subprocess.run([sys.executable, os.path.join(here, "fuzz", kind + ".py"), str(n)], stdout=subprocess.PIPE)
    if p.returncode or not p.stdout: return "broken"
    open(name, "wb").write(p.stdout)
    mode = ["--luau"] if kind.startswith("luau") else ["--luajit"] if kind in OLD or kind in BOTH and n % 2 else []
    want = run(mode + ["-joff", name], 20)
    if want is None or b"not enough memory" in want[1]: return "slow"
    got = run(mode + [name], 60)
    if got == want: return "same"
    os.makedirs(os.path.join(here, "..", "out", "fuzz"), exist_ok=True)
    open(os.path.join(here, "..", "out", "fuzz", "%s-%d.lua" % job), "wb").write(p.stdout)
    a, b = want[1].split(b"\n"), got[1].split(b"\n") if got else [b"too slow"]
    print("DIFFERENT out/fuzz/%s-%d.lua" % job, got and got[0], next(((x, y) for x, y in zip(a, b) if x != y), "ends sooner"), flush=True)
    return "different"
kinds = os.environ.get("KINDS", "").split() or sorted(os.path.basename(f)[:-3] for f in glob.glob(os.path.join(here, "fuzz", "*.py")))
print("random programs from seed %d" % seed, flush=True)
with ThreadPoolExecutor(int(os.environ.get("JOBS", os.cpu_count()))) as pool: all = list(pool.map(one, [(k, seed + i) for k in kinds for i in range(count)]))
print(", ".join("%d %s" % (all.count(x), x) for x in sorted(set(all))))
sys.exit("different" in all or "broken" in all)
