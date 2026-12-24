#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
mkdir -p .build/cache
export CLANG_MODULE_CACHE_PATH="$PWD/.build/cache"
flags=(-swift-version 5 -module-cache-path "$CLANG_MODULE_CACHE_PATH" -target "$(uname -m)-apple-macosx15.2" -O)
if [[ "${1:-}" == "--test" ]]; then
    swiftc "${flags[@]}" Sources/Indicator.swift Sources/Options.swift Tests/main.swift -o .build/tests
    .build/tests
    exit
fi
app="$PWD/MacDockDots.app"
mkdir -p "$app/Contents/MacOS"
plutil -lint Info.plist
swiftc "${flags[@]}" -parse-as-library Sources/*.swift -o .build/MacDockDots
cp Info.plist "$app/Contents/Info.plist"
cp .build/MacDockDots .build/MacDockDots.new
mv -f .build/MacDockDots.new "$app/Contents/MacOS/MacDockDots"
codesign --force --sign - --identifier local.macdockdots.app "$app"
codesign --verify --strict "$app"
echo "빌드 완료  $app"
