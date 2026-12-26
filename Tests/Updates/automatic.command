#!/bin/zsh
# Real Sparkle replacement and relaunch, with a throwaway bundle ID and EdDSA key.
set -euo pipefail
cd "${0:A:h}/../.."
umask 077
case "${1:-}" in
    ""|--permissions|--from-adhoc) ;;
    *) echo "Usage: $0 [--permissions|--from-adhoc]" >&2; exit 2 ;;
esac
source scripts/signing.zsh
requireReleaseIdentity
sparkle=$(./scripts/sparkle.zsh)
work=$(mktemp -d "$PWD/.build/automatic.XXXXXXXX")
echo "Test directory: $work"
app="$work/MacDockDotsTest.app"
id="local.macdockdots.test.$(uuidgen)"
echo "Test identifier: $id"
cleanup() {
    if [[ -n "${server:-}" ]]; then kill "$server" 2>/dev/null || true; fi
    if [[ -f "$work/key" ]]; then unlink "$work/key"; fi
}
trap cleanup EXIT
mkdir -p "$app/Contents/MacOS" "$app/Contents/Frameworks" "$work/www" "$work/volume"
touch "$work/events"
ditto --norsrc "$sparkle/Sparkle.framework" "$app/Contents/Frameworks/Sparkle.framework"
flags=(-swift-version 5 -parse-as-library -module-cache-path .build/cache -target "$(uname -m)-apple-macosx15.2")
header="$(xcrun --show-sdk-path)/System/Library/Frameworks/ApplicationServices.framework/Frameworks/HIServices.framework/Headers/AXUIElement.h"
if grep -qs kAXTrustedCheckOptionTargetBundleIdentifier "$header"; then
    flags+=(-D HAS_AX_TARGET)
fi
swiftc "${flags[@]}" -F "$sparkle" -framework Sparkle -Xlinker -rpath -Xlinker '@executable_path/../Frameworks' \
    Sources/{Localization,Options,Indicator,DockAccess}.swift Tests/Updates/AutoUpdate.swift -o "$app/Contents/MacOS/MacDockDotsTest"
swift -module-cache-path .build/cache -e '
    import CryptoKit
    import Foundation
    let key = Curve25519.Signing.PrivateKey()
    try key.rawRepresentation.base64EncodedData().write(to:URL(fileURLWithPath:CommandLine.arguments[1]))
    print(key.publicKey.rawRepresentation.base64EncodedString())
' "$work/key" > "$work/public"
python3 -u -c '
import http.server,os,sys
os.chdir(sys.argv[1])
httpd=http.server.HTTPServer(("127.0.0.1",0),http.server.SimpleHTTPRequestHandler)
print(httpd.server_port)
httpd.serve_forever()
' "$work/www" > "$work/port" &
server=$!
for i in {1..100}; do [[ -s "$work/port" ]] && break; sleep 0.05; done
port=$(cat "$work/port")
[[ -n "$port" ]]
info="$app/Contents/Info.plist"
cp Info.plist "$info"
for field in CFBundleName CFBundleDisplayName CFBundleExecutable; do
    plutil -replace "$field" -string MacDockDotsTest "$info"
done
plutil -replace CFBundleIdentifier -string "$id" "$info"
plutil -replace CFBundleVersion -string 1 "$info"
plutil -replace SUPublicEDKey -string "$(cat "$work/public")" "$info"
plutil -replace SUFeedURL -string "http://127.0.0.1:$port/appcast.xml" "$info"
if [[ "${1:-}" == --permissions ]]; then
    plutil -insert TestPermissions -bool YES "$info"
fi
target="$work/volume/MacDockDotsTest.app"
ditto --norsrc "$app" "$target"
plutil -replace CFBundleVersion -string 2 "$target/Contents/Info.plist"
signApplication "$target" "$releaseIdentity" "$id"
verifyReleaseIdentity "$target" "$id"
if [[ "${1:-}" == --from-adhoc ]]; then
    # Existing users start with a non-portable identity. Check installation
    # separately, without claiming that their old permissions carry over.
    signApplication "$app" - "$id"
    if verifyReleaseIdentity "$app" "$id" 2>"$work/expected-rejection"; then
        echo "Unexpectedly accepted an ad-hoc release" >&2
        exit 1
    fi
else
    signApplication "$app" "$releaseIdentity" "$id"
    verifyReleaseIdentity "$app" "$id"
    before=$(codesign -dr- "$app" 2>&1 | sed -n 's/^designated => //p')
    codesign --verify -R "=$before" "$target"
fi
hdiutil create -quiet -fs HFS+ -format UDZO -volname MacDockDotsTest -srcfolder "$work/volume" "$work/www/test.dmg"
"$sparkle/bin/generate_appcast" --ed-key-file "$work/key" --maximum-deltas 0 \
    --download-url-prefix "http://127.0.0.1:$port/" -o "$work/www/appcast.xml" "$work/www"
unlink "$work/key"
# Interactive system authorization can take several minutes. Do not start
# the installation deadline while the user is still granting access.
open -n "$app"
deadline=$(( SECONDS + 90 ))
if [[ "${1:-}" == --permissions ]]; then
    deadline=$(( SECONDS + 900 ))
    echo 'Waiting for Dock and screen recording approval for MacDockDotsTest'
fi
while (( SECONDS < deadline )); do
    if grep -Eq ' PASS$| FAIL ' "$work/events"; then break; fi
    sleep 0.5
done
cat "$work/events"
if ! grep -Eq ' PASS$| FAIL ' "$work/events"; then
    echo "Timed out. Check $work/events and close MacDockDotsTest." >&2
    exit 1
fi
if [[ "${1:-}" == --permissions ]]; then
    grep -q 'build=1 .*dock=ready screen=true' "$work/events"
    grep -q 'build=2 .*dock=ready screen=true' "$work/events"
fi
grep -q 'build=1 .*downloaded, installing and relaunching' "$work/events"
grep -q 'build=2 .* PASS$' "$work/events"
verifyReleaseIdentity "$app" "$id"
cmp "$info" "$target/Contents/Info.plist"
cmp "$app/Contents/MacOS/MacDockDotsTest" "$target/Contents/MacOS/MacDockDotsTest"
echo 'Passed automatic installation and relaunch'
