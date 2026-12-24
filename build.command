#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
mkdir -p .build/cache
export CLANG_MODULE_CACHE_PATH="$PWD/.build/cache"
flags=(-swift-version 5 -module-cache-path "$CLANG_MODULE_CACHE_PATH" -target "$(uname -m)-apple-macosx15.2" -O)
axHeader="$(xcrun --show-sdk-path)/System/Library/Frameworks/ApplicationServices.framework/Frameworks/HIServices.framework/Headers/AXUIElement.h"
if grep -qs kAXTrustedCheckOptionTargetBundleIdentifier "$axHeader"; then
    flags+=(-D HAS_AX_TARGET)
fi
if [[ "${1:-}" == "--test" ]]; then
    swiftc "${flags[@]}" Sources/Indicator.swift Sources/Options.swift Sources/DockAccess.swift Sources/PermissionGuide.swift Sources/AppArtwork.swift Sources/AppMaintenance.swift Tests/main.swift -o .build/tests
    .build/tests
    exit
fi
app="$PWD/MacDockDots.app"
identity="${MACDOCKDOTS_SIGN_IDENTITY:--}"
binary="$app/Contents/MacOS/MacDockDots"
inputs() {
    printf '%s\n' "$identity" "${flags[@]}"
    xcrun --show-sdk-version
    swiftc --version
    shasum -a 256 Info.plist build.command Sources/*.swift Resources/AppIcon.icns
}
fingerprint="$(inputs | shasum -a 256)"
# Avoid replacing an unchanged, already verified application when packaging.
if [[ -f "$binary" && -f .build/last-build ]] &&
   [[ "${1:-}" != "--force" ]] &&
   cmp -s Info.plist "$app/Contents/Info.plist" &&
   codesign --verify --strict "$app" 2>/dev/null &&
   [[ "$(cat .build/last-build)" == "$(printf '%s\n' "$fingerprint"; shasum -a 256 "$binary")" ]]; then
    echo "변경 사항 없음 · 기존 앱 사용"
    exit
fi
stage=$(mktemp -d "$PWD/.build/build.XXXXXXXX")
target="$stage/MacDockDots.app"
mkdir -p "$target/Contents/MacOS" "$target/Contents/Resources"
cp Resources/AppIcon.icns "$target/Contents/Resources/"
plutil -lint Info.plist
swiftc "${flags[@]}" -parse-as-library Sources/*.swift -o "$target/Contents/MacOS/MacDockDots"
cp Info.plist "$target/Contents/Info.plist"
signFlags=(--force --sign "$identity" --identifier local.macdockdots.app)
if [[ "$identity" != "-" ]]; then
    signFlags+=(--options runtime)
fi
codesign "${signFlags[@]}" "$target"
codesign --verify --strict "$target"
# Sign the staged app before replacing the local build. Keep the old build
# available if signing fails or moving the new application fails.
if [[ -e "$app" ]]; then
    mv "$app" "$stage/previous.app"
fi
if ! mv "$target" "$app"; then
    if [[ -d "$stage/previous.app" ]]; then mv "$stage/previous.app" "$app"; fi
    exit 1
fi
if [[ -d "$stage/previous.app" ]]; then
    mv "$stage/previous.app" "$stage/previous.bundle-backup"
fi
{ printf '%s\n' "$fingerprint"; shasum -a 256 "$binary"; } > .build/last-build
echo "빌드 완료  $app"
