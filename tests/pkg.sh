#!/bin/bash
# pkg.sh DIR VERSION x86_64|arm64: makes a .deb and an .rpm of the unpacked archive DIR in the current folder and prints their names. For tests/pack.sh.
# Needs dpkg-deb and rpmbuild (Ubuntu's package `rpm`). The programs are copied as they are, since those were tested. xz, as all systems with glibc 2.34 read it.
set -e; n=${1:?DIR}; v=${2:?VERSION}; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
case $3 in arm64) deb=arm64 rpm=aarch64 lib=aarch64-linux-gnu ;; *) deb=amd64 rpm=x86_64 lib=x86_64-linux-gnu ;; esac
about="Lua 5.5, 5.1 and LuaJIT compatible interpreter with a JIT compiler"; site=https://oplusplus.org
root() { # root DIR LIBRARIES LICENSES. lua.h goes into a folder of its own, as Lua's own packages have one too.
  install -Dm755 "$n/opp" "$1/usr/bin/opp"; install -Dm644 -t "$1/usr/include/opp" "$n"/include/*.h "$n/opp.h"
  install -Dm644 "$n/libopp.so" "$1$2/libopp.so"; install -Dm644 -t "$1$3" "$n"/LICENSE* "$n"/licenses/*
}
root "$W/deb" /usr/lib/$lib /usr/share/doc/oplusplus; mv "$W/deb/usr/share/doc/oplusplus/"{LICENSE,copyright}; mkdir "$W/deb/DEBIAN"
cat > "$W/deb/DEBIAN/control" <<E
Package: oplusplus
Version: $v
Architecture: $deb
Maintainer: lutvzn <lutvzn@users.noreply.github.com>
Installed-Size: $(du -sk "$W/deb/usr" | cut -f1)
Depends: libc6 (>= 2.34)
Section: interpreters
Priority: optional
Homepage: $site
Description: $about
E
echo "activate-noawait ldconfig" > "$W/deb/DEBIAN/triggers"
f=oplusplus_${v}_$deb.deb; dpkg-deb --root-owner-group -Zxz -z9 -Sextreme --build "$W/deb" "$f" >&2; echo "$f"

root "$W/rpm" /usr/lib64 /usr/share/licenses/oplusplus
cat > "$W/spec" <<E
Name: oplusplus
Version: $v
Release: 1
Summary: $about
License: MIT
URL: $site
%description
$about.
%install
mkdir -p %{buildroot}
cp -a $W/rpm/. %{buildroot}/
%files
%license /usr/share/licenses/oplusplus
/usr/bin/opp
/usr/include/opp
/usr/lib64/libopp.so
E
rpmbuild -bb --quiet --target $rpm --define "_topdir $W/top" --define "_binary_payload w9.xzdio" --define "debug_package %{nil}" --define "__os_install_post %{nil}" "$W/spec" >&2
f=oplusplus-$v-1.$rpm.rpm; cp "$W/top/RPMS/$rpm/$f" .; echo "$f"
