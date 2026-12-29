#!/bin/bash
# pack.sh SYSTEM PROGRAM [DIR]: makes a release's archive in out/release. SYSTEM is linux-x86_64, macos-arm64 and so on, PROGRAM has passed all tests,
# and DIR has libopp.so and opp.h. For Linux also a .deb and an .rpm (tests/pkg.sh). Blood's licenses come from the toolchain that is installed, or from BLOOD_DIR.
set -e; cd "$(dirname "$0")/.."; s=${1:?SYSTEM}; p=${2:?PROGRAM}; t=${BLOOD_DIR:-$HOME/.blood/default}
v=$(sed -n 's/^priv const VERSION: str = .*O++ \([^,]*\),.*/\1/p' cli/main.blood); n=opp-$v-$s; mkdir -p out/release; d=out/release/$n; rm -rf "$d" "$d".*
mkdir -p "$d/licenses"; cp LICENSE LICENSE-fpfmt "$d/"; for f in LICENSE THIRD-PARTY-NOTICES.md UNICODE-LICENSE.txt; do cp "$t/$f" "$d/licenses/blood-$f"; done
case $s in
  windows-*) cp "$p" "$d/opp.exe" ;;
  *) cp "$p" "$d/opp"; chmod 755 "$d/opp"; mkdir "$d/include"; cp native/lua/{lua,luaconf,lauxlib,lualib}.h "$d/include/" ;;
esac
[ -z "$3" ] || cp "$3/libopp.so" "$3/opp.h" "$d/"
for f in $(find "$d" -type f); do if strings -a "$f" | grep -niE '/home/|/root/|/Users/|scratchpad' | head -3 | grep .; then echo "FAIL: $f names a private path"; exit 1; fi; done
cd out/release; case $s in windows-*) f=$n.zip; python3 -m zipfile -c "$f" "$n" ;; *)
  # The filter for x86 saves 6% more. The one for ARM64 is too new for the xz of Ubuntu 22.04.
  case $s in *-x86_64) x="--x86 --lzma2=preset=9e" ;; *) x=-9e ;; esac
  f=$n.tar.xz; (set -o pipefail; tar cf - --owner=0 --group=0 --numeric-owner "$n" | xz $x > "$f") ;; esac
case $s in linux-*) f="$f $(../../tests/pkg.sh "$n" "$v" "${s#linux-}")" ;; esac
for f in $f; do sha256sum "$f" | tee "$f.sha256"; done
