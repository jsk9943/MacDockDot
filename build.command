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
    swiftc "${flags[@]}" Sources/Localization.swift Sources/Indicator.swift Sources/Options.swift Sources/Tracking.swift Sources/DockAccess.swift Sources/PermissionGuide.swift Sources/AppArtwork.swift Sources/AppMaintenance.swift Tests/main.swift -o .build/tests
    .build/tests
    python3 Tests/localization.py
    exit
fi
sparkle=$(./scripts/sparkle.zsh)
flags+=(-F "$sparkle" -framework Sparkle -Xlinker -rpath -Xlinker '@executable_path/../Frameworks')
app="$PWD/MacDockDots.app"
identity="${MACDOCKDOTS_SIGN_IDENTITY:--}"
binary="$app/Contents/MacOS/MacDockDots"
inputs() {
    printf '%s\n' "$identity" "${flags[@]}"
    xcrun --show-sdk-version
    swiftc --version
    shasum -a 256 Info.plist build.command scripts/sparkle.zsh Sources/*.swift Resources/AppIcon.icns Resources/*.lproj/*.strings Resources/ReleaseNotes.json LICENSE PRIVACY*.md
}
fingerprint="$(inputs | shasum -a 256)"
# Avoid replacing an unchanged, already verified application when packaging.
if [[ -f "$binary" && -f .build/last-build ]] &&
   [[ "${1:-}" != "--force" ]] &&
   cmp -s Info.plist "$app/Contents/Info.plist" &&
   codesign --verify --deep --strict "$app" 2>/dev/null &&
   [[ "$(cat .build/last-build)" == "$(printf '%s\n' "$fingerprint"; shasum -a 256 "$binary")" ]]; then
    echo "변경 사항 없음 · 기존 앱 사용"
    exit
fi
stage=$(mktemp -d "$PWD/.build/build.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
target="$stage/MacDockDots.app"
mkdir -p "$target/Contents/MacOS" "$target/Contents/Resources"
plutil -lint Resources/*.lproj/*.strings
cp -R Resources/*.lproj Resources/ReleaseNotes.json Resources/AppIcon.icns LICENSE PRIVACY*.md "$target/Contents/Resources/"
cp "$sparkle/LICENSE" "$target/Contents/Resources/Sparkle-LICENSE"
framework="$target/Contents/Frameworks/Sparkle.framework"
mkdir -p "$target/Contents/Frameworks"
ditto --norsrc "$sparkle/Sparkle.framework" "$framework"
plutil -lint Info.plist
swiftc "${flags[@]}" -parse-as-library Sources/*.swift -o "$target/Contents/MacOS/MacDockDots"
cp Info.plist "$target/Contents/Info.plist"
signFlags=(--force --sign "$identity" --identifier local.macdockdots.app)
if [[ "$identity" != "-" ]]; then
    signFlags+=(--options runtime)
    nested=(--force --sign "$identity" --options runtime)
    if [[ "$identity" == "Developer ID Application:"* ]]; then
        nested+=(--timestamp)
        signFlags+=(--timestamp)
    fi
    root="$framework/Versions/Current"
    for component in "$root"/XPCServices/*.xpc "$root/Autoupdate" "$root/Updater.app" "$framework"; do
        codesign "${nested[@]}" "$component"
    done
fi
codesign "${signFlags[@]}" "$target"
codesign --verify --deep --strict "$target"
# Login item bookmarks can follow a moved .app into the staging directory.
# Atomically swap only Contents, keeping the registered directory in place.
if [[ -e "$app" || -L "$app" ]]; then
    if [[ -L "$app" || -L "$app/Contents" || ! -d "$app/Contents" ]] ||
       [[ "$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")" != local.macdockdots.app ]]; then
        echo "기존 앱의 식별자 또는 위치를 확인할 수 없어 교체하지 않았습니다." >&2
        exit 1
    fi
    swift -module-cache-path "$CLANG_MODULE_CACHE_PATH" -e '
        import Darwin
        let paths = CommandLine.arguments
        if renamex_np(paths[1], paths[2], UInt32(RENAME_SWAP)) != 0 {
            perror("MacDockDots Contents swap")
            exit(1)
        }
    ' "$app/Contents" "$target/Contents"
else
    mv "$target" "$app"
fi
{ printf '%s\n' "$fingerprint"; shasum -a 256 "$binary"; } > .build/last-build
echo "빌드 완료  $app"
