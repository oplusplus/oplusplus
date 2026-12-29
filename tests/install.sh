#!/bin/bash
# install.sh IMAGE PACKAGE: installs a .deb or .rpm in a new container of that system without a network, tries it, and removes it again. Needs docker or podman.
set -e; p=$(realpath "$2"); cd "$(dirname "$0")/.."; d=$(command -v podman || command -v docker)
"$d" run --rm --network none --security-opt label=disable -v "$PWD/tests:/t:ro" -v "$p:/${p##*/}:ro" "$1" sh -ec '
  . /etc/os-release; f=/$1
  case $f in *.deb) apt-get install -y "$f" >/dev/null 2>/tmp/e || { grep -v "^debconf\|^dpkg-pre" /tmp/e; exit 1; }; rm="apt-get remove -y" ;;
    *) dnf install -y --disablerepo="*" "$f" >/tmp/e 2>&1 || { cat /tmp/e; exit 1; }; rm="dnf remove -y --disablerepo=*" ;; esac
  cd /tmp; opp -v; opp /t/bytecode.lua; [ "$(opp --luajit /t/luajit.lua 2>&1)" = "$(cat "/t/luajit$([ "$(uname -m)" = aarch64 ] && [ -f /t/luajit.arm64.txt ] && echo .arm64).txt")" ]
  ldconfig -p | grep -q libopp.so; for h in lua.h lauxlib.h opp.h; do [ -s /usr/include/opp/$h ]; done
  $rm oplusplus >/dev/null 2>&1; [ ! -e /usr/bin/opp ] && [ ! -e /usr/include/opp ] && ! ldconfig -p | grep -q libopp.so
  echo "installed and removed on $PRETTY_NAME"' - "${p##*/}"
