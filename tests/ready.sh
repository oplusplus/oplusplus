#!/bin/bash
# Prints lua/ready.blood as it should be: tests/ready.sh. After a change of the library code in lua/mode.blood, lua/ffi_lua.blood or of
# the instructions, `tests/ready.sh make` makes it again, with a build that compiles that code when it starts.
cd "$(dirname "$0")/.."; b=out/opp
make() {
  echo '/// The library code of lua/mode.blood and lua/ffi_lua.blood, compiled so that these modes start faster. Made by `tests/ready.sh make`.'
  echo 'namespace opp'; echo
  "$b" --lua51 tests/ready.lua && "$b" --luajit tests/ready.lua && "$b" --opp tests/ready.lua
}
[ "$1" = make ] || { make; exit; }
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT; b=$t/opp
sed -i 's/^\(priv const .*: \[u8; \)[0-9]*\] = b".*"$/\10] = b""/' lua/ready.blood
blood build cli --export-rt -o "$b" && make > "$t/new" && cp "$t/new" lua/ready.blood
