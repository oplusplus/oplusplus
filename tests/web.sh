#!/bin/bash
# tests/web.sh [BROWSER...]: the playground's module in Node, and with a command that opens a page also in that browser. Needs out/opp and what
# web/build.sh needs. The eager build compiles all it can at once and collects garbage all the time. COUNT random programs of each kind, 20 if not given.
# PARTS are the only ones to run: node, browser, random (programs) and eager (those, with the eager build).
cd "$(dirname "$0")/.."; root=$PWD; bad=0; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
export BLOOD_CPU=$([ "$(uname -m)" = x86_64 ] && echo x86-64-v2 || echo generic)
has() { [[ " ${PARTS:-node browser random eager} " = *" $1 "* ]]; }
web/build.sh out/web.wasm || exit 1
if has node || has eager; then tests/eager.sh "$W/eager" && (cd "$W/eager" && web/build.sh "$root/out/web-eager.wasm") || exit 1; fi
if has node; then tests/encode.sh "$W/modules" && node tests/encode.mjs "$W/modules" || bad=1; fi
has node && for m in web web-eager; do python3 tests/web.py out/opp out/$m.wasm || bad=1; done
[ $# = 0 ] || ! has browser || python3 tests/web.py out/opp out/web.wasm "$@" || bad=1
export JOBS=${JOBS:-4}
for m in web web-eager; do has $([ $m = web ] && echo random || echo eager) || continue; OPP_WASM=$root/out/$m.wasm python3 tests/alone.py web/opp.mjs "${COUNT:-20}" || bad=1; done
[ $bad = 0 ] && echo "all passed in WebAssembly"; exit $bad
