#!/bin/bash
# tools.sh OPP...: `opp --check`, `--test` and `--fmt` do with the files in tests/opp/tools what tools.txt says. `tests/tools.sh OPP show` prints that.
all=(); for b; do [ "$b" = show ] || all+=("$(cd "$(dirname "$b")" && pwd)/$(basename "$b")"); done; cd "$(dirname "$0")/opp"; top=$PWD; bad=0
dir=$(mktemp -d); trap 'rm -rf "$dir"' EXIT; unset LUA_INIT LUA_INIT_5_5 LUA_PATH LUA_PATH_5_5 LUA_CPATH LUA_CPATH_5_5
# The command, all that it prints, and its exit code. Messages without a traceback, as that has lines of the tools.
t() { echo "\$ opp $*"; "$b" "$@" > "$dir/out" 2> "$dir/err"; local c=$?; cat "$dir/out" "$dir/err" | tr -d '\r' | sed -e '/^ *stack traceback:/,/in function .xpcall/d' -e 's/\\nstack traceback:[^"]*//' -e 's/table: 0x[0-9a-f]*/table: 0x/' -e 's/^opp:/stderr: opp:/'; echo "= $c"; }
script() {
  rm -rf "$dir/w"; cp -r tools "$dir/w"; cd "$dir/w"
  cd check; t --check --globals from_option main.opp; t --check; t --check --json broken.opp plain.lua; t --check --strict ../check/lib/round.opp; [ ! -e ran.txt ] || echo "FAIL: the program ran"; cd ..
  t --check other/old.lua; t --check --opp other/old.lua; t --check none.opp; t --check --bad; t --check --only x; t --check --globals; t --check --test
  cd fmt; cp before.opp again.opp; printf 'x=1\r\n\r\n\r\ny=  2' > crlf.opp; printf '\xef\xbb\xbfx=1\n' > mark.opp; : > empty.opp; printf 'x =\n' > bad.opp; cp bad.opp kept.opp
  t --fmt --check before.opp; cmp before.opp again.opp; t --fmt .; cat before.opp; t --fmt before.opp crlf.opp mark.opp empty.opp; tr '\r\n' RN < crlf.opp; echo; LC_ALL=C tr '\357\273\277' abc < mark.opp; cmp bad.opp kept.opp; t --fmt; t --fmt --json .; cd ..
  t --test test; t --test --json test/good_test.opp test/bad_test.opp --only fine; t --test test --only 'equal tables'; t --test test --only none; t --test --time 0.3 other; t --test check; t --test -joff test/plain_test.lua; t --test --time x
  cd "$top"
}
for b in "${all[@]}"; do
  script > "$dir/got" 2>&1
  case " $* " in *" show "*) cat "$dir/got"; exit ;; esac
  diff tools.txt "$dir/got" > "$dir/diff" || { echo "FAIL tools with $b"; head -30 "$dir/diff"; bad=1; }
  # What has been formatted stays so, and does the same; a file called `check` still runs.
  rm -rf "$dir/w"; mkdir "$dir/w"; cp -r ./*.opp ./examples "$dir/w"; (cd "$dir/w" && "$b" --fmt .; [ $? = 0 ] && [ -z "$("$b" --fmt --check .)" ]) > "$dir/got" 2>&1 || { echo "FAIL --fmt with $b"; grep -v '^[^ ]*$' "$dir/got" | head; bad=1; }
  for e in examples/*s.opp examples/config.opp; do "$b" "$e" > "$dir/got"; "$b" "$dir/w/$e" | cmp - "$dir/got" || { echo "FAIL $e, formatted, with $b"; bad=1; }; done
  echo 'print("a file")' > "$dir/w/check"; (cd "$dir/w"; [ "$("$b" check | tr -d '\r')" = "a file" ]) || { echo "FAIL a file called check with $b"; bad=1; }
  "$b" --test examples > "$dir/got" 2>&1 || { echo "FAIL --test with $b"; cat "$dir/got"; bad=1; }
  "$b" ../../website/library.opp || { echo "FAIL library.opp with $b"; bad=1; }
done
[ $bad = 0 ] && echo "--check, --test and --fmt work"; exit $bad
