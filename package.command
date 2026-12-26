#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
source scripts/signing.zsh
if [[ "${1:-}" == "--release" ]]; then
    requireReleaseIdentity
    export MACDOCKDOTS_SIGN_IDENTITY="$releaseIdentity"
fi
./build.command --test
./build.command
app=MacDockDots.app
version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist")
name="MacDockDots-$version-$(uname -m)"
stage=$(mktemp -d "$PWD/.build/installer.XXXXXXXX")
cleanup() {
    if [[ -d "$stage/mount/$app" ]]; then
        hdiutil detach -quiet "$stage/mount" || return 1
    fi
    rm -rf "$stage"
}
trap cleanup EXIT
mkdir "$stage/volume"
ditto --norsrc "$app" "$stage/volume/$app"
ln -s /Applications "$stage/volume/Applications"
codesign --verify --deep --strict "$stage/volume/$app"
# makehybrid can add FinderInfo to the icon and invalidate the signed bundle.
hdiutil create -quiet -fs HFS+ -format UDZO -volname MacDockDots -srcfolder "$stage/volume" "$stage/$name.dmg"
hdiutil verify "$stage/$name.dmg"
mkdir "$stage/mount"
hdiutil attach -quiet -readonly -nobrowse -noautoopen -mountpoint "$stage/mount" "$stage/$name.dmg"
codesign --verify --deep --strict "$stage/mount/$app"
if [[ "${1:-}" == "--release" ]]; then
    verifyReleaseIdentity "$stage/mount/$app"
fi
cmp "$app/Contents/Info.plist" "$stage/mount/$app/Contents/Info.plist"
cmp "$app/Contents/MacOS/MacDockDots" "$stage/mount/$app/Contents/MacOS/MacDockDots"
hdiutil detach -quiet "$stage/mount"
if [[ "${1:-}" == "--release" ]]; then
    tools="$(./scripts/sparkle.zsh)/bin"
    account=$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")
    key=$(plutil -extract SUPublicEDKey raw "$app/Contents/Info.plist")
    if [[ "$("$tools/generate_keys" --account "$account" -p)" != "$key" ]]; then
        echo "키체인에 이 앱의 업데이트 서명 키가 없습니다. 원래 키를 복원하세요." >&2
        exit 1
    fi
    if [[ "$(uname -m)" != arm64 ]]; then
        echo "현재 GitHub 업데이트 채널은 Apple Silicon 빌드 전용입니다." >&2
        exit 1
    fi
    # Generate one signed feed per GitHub release. The feed URL follows Latest
    # while each enclosure points to a specific version, even during rollouts.
    feed=$(plutil -extract SUFeedURL raw "$app/Contents/Info.plist")
    prefix="${feed%/latest/download/appcast.xml}/download/v$version/"
    release="$stage/release"
    mkdir "$release"
    mv "$stage/$name.dmg" "$release/"
    "$tools/generate_appcast" --account "$account" --maximum-deltas 0 \
        --download-url-prefix "$prefix" -o "$release/appcast.xml" "$release"
    "$tools/sign_update" --account "$account" --verify "$release/appcast.xml"
    swift -module-cache-path .build/cache scripts/verify-update.swift "$app/Contents/Info.plist" \
        "$release/appcast.xml" "$release/$name.dmg"
    # Keep the signed pair separate so a local test build won't replace its DMG.
    build=$(plutil -extract CFBundleVersion raw "$app/Contents/Info.plist")
    out="$PWD/dist/v$version/build-$build"
    mkdir -p "$out"
    mv "$release/$name.dmg" "$out/$name.dmg"
    mv "$release/appcast.xml" "$out/appcast.xml"
    echo "GitHub 정식 릴리스 v$version 에 다음 두 파일을 함께 첨부하세요."
    echo "$out/$name.dmg"
    echo "$out/appcast.xml"
else
    mv "$stage/$name.dmg" "$name.dmg"
    echo "설치 이미지  $PWD/$name.dmg"
fi
