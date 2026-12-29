#!/bin/bash
# taps.sh VERSION DIR: writes oplusplus.rb for Homebrew and oplusplus.json for Scoop into DIR, which has the .sha256 files of that release.
# They point at the published files, so they only work once those exist. .github/workflows/taps.yml tries them.
set -e; v=${1:?VERSION}; cd "${2:?DIR}"; site=https://oplusplus.org; base=https://github.com/lutvzn/oplusplus/releases/download
about="Lua 5.5, 5.1 and LuaJIT compatible interpreter with a JIT compiler"
sum() { cut -d' ' -f1 "$1.sha256"; }
of() { f=$(ls "opp-$v-$1".*.sha256); echo "${f%.sha256}"; }
brew() { f=$(of "$1"); printf '      url "%s"\n      sha256 "%s"\n' "$base/v$v/$f" "$(sum "$f")"; }
cat > oplusplus.rb <<E
class Oplusplus < Formula
  desc "$about"
  homepage "$site"
  license "MIT"

  on_macos do
    depends_on macos: :sequoia

    on_arm do
$(brew macos-arm64)
    end
    on_intel do
$(brew macos-x86_64)
    end
  end

  on_linux do
    on_arm do
$(brew linux-arm64)
    end
    on_intel do
$(brew linux-x86_64)
    end
  end

  def install
    bin.install "opp"
    # In a folder of its own, as Homebrew's Lua has a lua.h too.
    (include/"opp").install Dir["include/*.h"]
    prefix.install "licenses", "LICENSE-fpfmt"
    return unless OS.linux?

    lib.install "libopp.so"
    (include/"opp").install "opp.h"
  end

  test do
    assert_match "O++ #{version},", shell_output("#{bin}/opp -v")
    assert_equal "499999500000", shell_output("#{bin}/opp -e 'local s = 0 for i = 1, 999999 do s = s + i end io.write(s)'")
  end
end
E
scoop() { f=$(of "$1"); printf '{ "url": "%s", "hash": "%s", "extract_dir": "%s" }' "$base/v$v/$f" "$(sum "$f")" "${f%.zip}"; }
next() { printf '{ "url": "%s", "extract_dir": "%s" }' "$base/v\$version/opp-\$version-$1.zip" "opp-\$version-$1"; }
cat > oplusplus.json <<E
{
    "version": "$v",
    "description": "$about",
    "homepage": "$site",
    "license": "MIT",
    "architecture": {
        "64bit": $(scoop windows-x86_64),
        "arm64": $(scoop windows-arm64)
    },
    "bin": "opp.exe",
    "checkver": { "github": "https://github.com/lutvzn/oplusplus" },
    "autoupdate": {
        "architecture": {
            "64bit": $(next windows-x86_64),
            "arm64": $(next windows-arm64)
        },
        "hash": { "url": "\$url.sha256" }
    }
}
E
