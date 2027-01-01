---
title: Install
description: Download O++ or build it from source.
---

## With a package manager

[Homebrew](https://brew.sh), on Macs and Linux:

```sh
brew install lutvzn/tap/oplusplus
```

[Scoop](https://scoop.sh), on Windows:

```powershell
scoop bucket add oplusplus https://github.com/lutvzn/scoop-bucket
scoop install oplusplus/oplusplus
```

Both install the command `opp`, for x86-64 and ARM64. `brew upgrade oplusplus` or `scoop update oplusplus` gets a new version. Homebrew only takes the full name `lutvzn/tap/oplusplus` at first, as it asks for trust in packages that aren't its own.

## Download

[Releases](https://github.com/oplusplus/oplusplus/releases) have the `opp` command for ARM64 processors, and for x86-64 ones with SSE4.2 and POPCNT, which nearly all since 2011 have.

| System | File | Needs |
|---|---|---|
| **Debian, Ubuntu** | `oplusplus_0.7.1_amd64.deb` | Debian 12, Ubuntu 22.04 or newer |
| **Fedora, AlmaLinux** | `oplusplus-0.7.1-1.x86_64.rpm` | AlmaLinux 9 or newer |
| **Other Linux** | `opp-0.7.1-linux-x86_64.tar.xz` | glibc 2.34 or newer |
| **Linux, ARM64** | `oplusplus_0.7.1_arm64.deb`, `oplusplus-0.7.1-1.aarch64.rpm` or `opp-0.7.1-linux-arm64.tar.xz` | the same |
| **Windows** | `opp-0.7.1-windows-x86_64.zip` | Windows 10 or newer |
| **Windows, ARM64** | `opp-0.7.1-windows-arm64.zip` | Windows 11 |
| **Mac with an Apple processor** | `opp-0.7.1-macos-arm64.tar.xz` | macOS 15 or newer |
| **Intel Mac** | `opp-0.7.1-macos-x86_64.tar.xz` | macOS 15 or newer |

The packages install the command `opp`:

```sh
sudo apt install ./oplusplus_0.7.1_amd64.deb       # Debian, Ubuntu
sudo dnf install ./oplusplus-0.7.1-1.x86_64.rpm    # Fedora, AlmaLinux
```

`sudo apt remove oplusplus` or `sudo dnf remove oplusplus` removes it again. The packages aren't signed, and don't update themselves yet.

An archive only has to be unpacked:

```sh
tar xf opp-0.7.1-linux-x86_64.tar.xz
opp-0.7.1-linux-x86_64/opp script.lua
```

All Linux downloads also have the C library, for [C, Python and other languages](/docs/guides/c-and-python/).

The Windows and Mac programs aren't signed, so the system may refuse to start them after a download with a browser. On a Mac, this allows it:

```sh
xattr -d com.apple.quarantine opp-0.7.1-macos-arm64/opp
```

ARM64 is new. All tests pass on GitHub's machines, but nobody has tried it on an ordinary computer yet. If you do, please [tell us](https://github.com/oplusplus/oplusplus/issues) how it went.

[What differs on Windows, Macs and ARM64](/docs/dev/platforms/)

## Build from source

You need [Blood](https://blood-lang.org/) 0.0.30 and `clang`.

```sh
git clone https://github.com/oplusplus/oplusplus.git
cd oplusplus
mkdir -p out
blood build cli --export-rt -o out/opp
./out/opp -e 'print("Hello, world!")'
```

`--export-rt` is what lets the command load [modules written in C](/docs/guides/c-modules/).

This makes a command for x86-64 processors with AVX2, or ARM64 ones with ARMv8.2. For older ones, set `BLOOD_CPU=x86-64-v2` or `BLOOD_CPU=generic` when you build.

For the fastest command, use `bench/pgo.sh` instead. It works on older processors too. It builds O++, runs the benchmarks to see which parts matter most, and builds it again with that knowledge. It also needs `llvm-profdata`.

The library for C and other languages is a separate build:

```sh
blood build cabi --emit cdylib --emit-header out/opp.h -o out/libopp.so
```

## Other systems

[FreeBSD](/docs/dev/platforms/#freebsd-experimental) support is experimental, and has no download.

Machine code is made for x86-64 and ARM64 processors, on Linux, [Windows and Macs](/docs/dev/platforms/). On other processors, O++ interprets everything.
