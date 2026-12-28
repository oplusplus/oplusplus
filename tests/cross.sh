#!/bin/bash
# cross.sh [arm64]: compiles O++ for Windows and Macs, with Intel processors or ARM64 ones, into out/cross; port.sh links and tests it there. Needs blood, clang and llvm.
cd "$(dirname "$0")/.."; out=$PWD/out/cross; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; mkdir -p "$out"
arch=${1:-x64}; [ $arch = x64 ] && export BLOOD_CPU=x86-64-v2 || export BLOOD_CPU=generic
# What port.sh gives clang besides: Windows' may be made for another processor than the one it runs on.
[ $arch = x64 ] && echo "-march=x86-64-v2" | tee "$out/windows.flags" > "$out/macos.flags" || { echo "--target=aarch64-pc-windows-msvc" > "$out/windows.flags"; echo "-arch arm64" > "$out/macos.flags"; }
tests/eager.sh "$W/eager" || exit 1
one() { # system, name, source
  cd "$3" && blood build cli --emit ir --target $1-$arch -o "$W/$1-$2" || return 1
  # As one piece: what Blood 0.0.23 makes for Intel Macs has references between pieces that clang refuses.
  "$(clang -print-prog-name=llvm-link)" "$W/$1-$2"/*.ll -o "$W/$1-$2.bc" 2> "$W/$1-$2.log" || { cat "$W/$1-$2.log"; return 1; }
  clang -c $(sed -n 's/^cflags: //p' "$W/$1-$2/MANIFEST.txt") "$W/$1-$2.bc" -o "$out/$1-$2.o"
}
for t in windows macos; do for v in opp opp-eager; do
  src=$PWD; [ $v = opp ] || src=$W/eager
  (one $t $v "$src") & jobs+=($!)
done; done
for j in "${jobs[@]}"; do wait $j || exit 1; done
ls -l "$out"
