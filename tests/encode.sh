#!/bin/bash
# encode.sh: are the instructions of lua/arm.blood what clang makes of the text next to them in tests/encode? Runs on any processor.
# encode.sh FILE: also writes the modules for tests/encode.mjs there.
cd "$(dirname "$0")/.." || exit 1; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
blood build tests/encode -o "$W/encode" > "$W/log" 2>&1 || { cat "$W/log"; exit 1; }
"$W/encode" > "$W/both" || exit 1
grep -v '^wasm' "$W/both" > "$W/all"; [ $# = 0 ] || grep '^wasm' "$W/both" > "$1"
python3 - "$W" <<'P'
import re, struct, subprocess, sys
W = sys.argv[1]
lines = [l.rstrip("\n").split("\t") for l in open(W + "/all")]
bad = [t for h, t in lines if not h and t]
lines = [l for l in lines if l[0] or not l[1]]
def text(i, t):
    t = re.sub(r"\b([ab])\b(?=:|$|;)", lambda m: "L%d%s" % (i, m[1]), t)
    return "K%d:\n%s\n" % (i, "\n".join(x.strip() for x in t.split(";")))
open(W + "/x.s", "w").write("".join(text(i, t) for i, (h, t) in enumerate(lines)) + "Kend:\n")
subprocess.run(["clang", "--target=aarch64-linux-gnu", "-c", W + "/x.s", "-o", W + "/x.o"], check=True)
d = open(W + "/x.o", "rb").read()
# The section with the code: its header has the name's place, type, flags, address, place and size.
at, = struct.unpack_from("<Q", d, 40); n, names = struct.unpack_from("<HH", d, 60)
head = [struct.unpack_from("<IIQQQQ", d, at + 64 * i) for i in range(n)]
code = next(d[h[4]:h[4] + h[5]] for h in head if d[head[names][4] + h[0]:].startswith(b".text\0"))
i = 0
for h, t in lines:
    want = code[i:i + len(h) // 2].hex()
    # From the first difference on nothing fits any more, unless the lengths agree.
    if h != want: bad.append("%s is %s and not %s" % (t, want, h))
    i += len(h) // 2
if i != len(code): bad.append("%d bytes and not %d" % (len(code), i))
print("\n".join("FAIL " + b for b in bad[:20]) if bad else "%d instructions for ARM64 are as clang makes them" % len(lines))
sys.exit(1 if bad else 0)
P
