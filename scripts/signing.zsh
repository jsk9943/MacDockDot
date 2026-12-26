# Public certificate fingerprints only. codesign identifies a key by SHA-1.
typeset -r releaseIdentity=E1CAF254C18181418A11283A7BF4CEFC7C37ED91
typeset -r releaseCertificate=9701f5402b2b1dcaf9ce3937f3341641cb9559dc5e76ff09348c23644b205595

requireReleaseIdentity() {
    if ! security find-identity -p codesigning | grep -F " $releaseIdentity " >/dev/null; then
        echo "MacDockDots Release Signing 인증서와 개인키를 키체인에 복원하세요." >&2
        return 1
    fi
}

signApplication() {
    local bundle="$1" signer="$2" identifier="$3"
    local framework="$bundle/Contents/Frameworks/Sparkle.framework"
    local root="$framework/Versions/Current" component
    local -a flags=(--force --sign "$signer")
    if [[ "$signer" == "$releaseIdentity" ]]; then
        # Self-signed code has no Apple Team ID for hardened library validation.
        flags+=(--timestamp=none)
    elif [[ "$signer" != "-" ]]; then
        flags+=(--options runtime)
        if [[ "$signer" == "Developer ID Application:"* ]]; then
            flags+=(--timestamp)
        fi
    fi
    if [[ "$signer" != "-" ]]; then
        for component in "$root"/XPCServices/*.xpc "$root/Autoupdate" "$root/Updater.app" "$framework"; do
            codesign "${flags[@]}" "$component"
        done
    fi
    codesign "${flags[@]}" --identifier "$identifier" "$bundle"
    codesign --verify --deep --strict "$bundle"
}

verifyReleaseIdentity() (
    set -euo pipefail
    local bundle="$1" identifier="${2:-local.macdockdots.app}" temp requirement expected
    temp=$(mktemp -d)
    trap 'rm -f "$temp"/leaf*(N); rmdir "$temp"' EXIT
    codesign --verify --strict --deep "$bundle"
    codesign --display --extract-certificates="$temp/leaf" "$bundle"
    expected="identifier \"$identifier\" and certificate leaf = H\"${releaseIdentity:l}\""
    requirement=$(codesign -dr- "$bundle" 2>&1 | sed -n 's/^designated => //p')
    if [[ "$(plutil -extract CFBundleIdentifier raw "$bundle/Contents/Info.plist")" != "$identifier" ||
          ! -f "$temp/leaf0" || "$(shasum -a 256 "$temp/leaf0" | cut -d' ' -f1)" != "$releaseCertificate" ||
          "$requirement" != "$expected" ]]; then
        echo "배포 서명 또는 앱 식별 조건이 일치하지 않습니다. 배포를 중단합니다." >&2
        exit 1
    fi
    openssl x509 -in "$temp/leaf0" -inform DER -noout -checkend 0
)
