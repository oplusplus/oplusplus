#!/bin/bash
# tests/web.sh [BROWSER...]: the playground's module in Node, and with a command that opens a page also in that browser. Needs out/opp and what
# web/build.sh needs. The eager build compiles all it can at once and collects garbage all the time. COUNT random programs of each kind, 20 if not given.
cd "$(dirname "$0")/.."; root=$PWD; bad=0; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
export BLOOD_CPU=$([ "$(uname -m)" = x86_64 ] && echo x86-64-v2 || echo generic)
web/build.sh out/web.wasm && tests/eager.sh "$W/eager" && (cd "$W/eager" && web/build.sh "$root/out/web-eager.wasm") || exit 1
for m in web web-eager; do python3 tests/web.py out/opp out/$m.wasm || bad=1; done
[ $# = 0 ] || python3 tests/web.py out/opp out/web.wasm "$@" || bad=1
export KINDS=$(ls tests/fuzz/*.py | sed 's|.*/||; s/\.py$//' | grep -vxE 'ffi|carray|ccalls') JOBS=${JOBS:-4}
for m in web web-eager; do OPP_WASM=$root/out/$m.wasm python3 tests/alone.py web/opp.mjs "${COUNT:-20}" || bad=1; done
[ $bad = 0 ] && echo "all passed in WebAssembly"; exit $bad
