#!/bin/zsh
# Print the pinned Sparkle distribution directory. Only the first build downloads it.
set -euo pipefail
cd "${0:A:h}/.."
version=2.11.1
digest=d1ab0b72bb04127d1bc3c530a65521a69399149c772d18937e4b5a18a73ade98
cache="$PWD/.build/updater"
mkdir -p "$cache"
archive="$cache/Sparkle-$version.tar.xz"
destination="$cache/Sparkle-$version-$digest"
if [[ ! -d "$destination" ]]; then
    stage=$(mktemp -d "$cache/unpack.XXXXXXXX")
    trap 'rm -rf "$stage"' EXIT
    if [[ ! -f "$archive" ]]; then
        curl --fail --silent --show-error --location --proto '=https' --retry 2 --max-time 120 \
            "https://github.com/sparkle-project/Sparkle/releases/download/$version/Sparkle-$version.tar.xz" \
            -o "$stage/download"
        archive="$stage/download"
    fi
    if [[ "$(shasum -a 256 "$archive" | cut -d' ' -f1)" != "$digest" ]]; then
        echo "Sparkle 다운로드 체크섬이 일치하지 않습니다." >&2
        exit 1
    fi
    mkdir "$stage/dist"
    tar -xf "$archive" -C "$stage/dist"
    codesign --verify --deep --strict "$stage/dist/Sparkle.framework"
    mv "$stage/dist" "$destination"
fi
echo "$destination"
