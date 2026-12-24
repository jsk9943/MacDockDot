#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
./build.command --test
./build.command
app=MacDockDots.app
version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist")
name="MacDockDots-$version-$(uname -m)"
stage=$(mktemp -d "$PWD/.build/installer.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
mkdir "$stage/volume"
ditto --norsrc "$app" "$stage/volume/$app"
ln -s /Applications "$stage/volume/Applications"
codesign --verify --strict "$stage/volume/$app"
hdiutil makehybrid -hfs -hfs-volume-name MacDockDots -o "$stage/volume.dmg" "$stage/volume"
hdiutil convert -quiet "$stage/volume.dmg" -format UDZO -o "$stage/$name.dmg"
hdiutil verify "$stage/$name.dmg"
mv "$stage/$name.dmg" "$name.dmg"
echo "설치 이미지  $PWD/$name.dmg"
