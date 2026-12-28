#!/bin/sh
# web/build.sh [FILE]: builds the site's playground module. Needs blood, clang and wasm-ld.
set -e; out=${1:-website/public/opp.wasm}
cd "$(dirname "$0")/.."; mkdir -p out
# Blood links with a stack of 1 MB, too little for Lua's 200 nested C calls. The last size given counts.
printf '#!/bin/sh\nexec wasm-ld "$@" -z stack-size=16777216 --export-table --growable-table\n' > out/wasm-ld-16m
chmod +x out/wasm-ld-16m
BLOOD_WASM_LD=$PWD/out/wasm-ld-16m blood build web --opt 3 --emit cdylib --target wasm32-unknown-unknown -o "$out"
