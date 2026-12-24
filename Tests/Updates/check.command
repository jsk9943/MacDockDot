#!/bin/zsh
# Only a disposable test key, preferences domain and loopback server are used.
set -euo pipefail
cd "${0:A:h}/../.."
umask 077
sparkle=$(./scripts/sparkle.zsh)
work=$(mktemp -d "$PWD/.build/update-check.XXXXXXXX")
cleanup() {
    if [[ -n "${server:-}" ]]; then kill "$server" 2>/dev/null || true; fi
    rm -rf "$work"
}
trap cleanup EXIT
app="$work/Probe.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Frameworks" "$work/www"
ditto --norsrc "$sparkle/Sparkle.framework" "$app/Contents/Frameworks/Sparkle.framework"
swiftc -swift-version 5 -parse-as-library -module-cache-path .build/cache -target "$(uname -m)-apple-macosx15.2" \
    -F "$sparkle" -framework Sparkle -Xlinker -rpath -Xlinker '@executable_path/../Frameworks' \
    Sources/Updates.swift Tests/Updates/Probe.swift -o "$app/Contents/MacOS/Probe"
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
id="local.macdockdots.test.$(uuidgen)"
info="$app/Contents/Info.plist"
cp Info.plist "$info"
plutil -replace CFBundleExecutable -string Probe "$info"
plutil -replace CFBundleIdentifier -string "$id" "$info"
plutil -replace CFBundleVersion -string 1 "$info"
plutil -replace SUPublicEDKey -string "$(cat "$work/public")" "$info"
plutil -replace SUFeedURL -string "http://127.0.0.1:$port/appcast.xml" "$info"
codesign -f -s - "$app"
"$app/Contents/MacOS/Probe" settings
cat > "$work/www/appcast.xml" <<EOF
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
<channel><title>Test</title><sparkle:bundleIdentifier>$id</sparkle:bundleIdentifier>
<item><title>2</title><sparkle:version>2</sparkle:version>
<enclosure url="https://example.invalid/test.dmg" length="100" type="application/octet-stream" /></item>
</channel></rss>
EOF
"$sparkle/bin/sign_update" --ed-key-file "$work/key" "$work/www/appcast.xml"
"$app/Contents/MacOS/Probe" 2
# Keep valid XML and the original signature, but change the advertised build.
sed -i '' 's/<sparkle:version>2</<sparkle:version>3</' "$work/www/appcast.xml"
"$app/Contents/MacOS/Probe" tampered
