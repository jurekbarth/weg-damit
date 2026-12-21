#!/bin/zsh
# Produce a verified Universal ZIP, leaving development builds untouched.
set -euo pipefail
cd "${0:A:h}"
profile=${MACOS_NOTARY_PROFILE:-WegDamit}
identity='Developer ID Application: Jurek Barth (35SW4ET5AE)'
mkdir -p build
work=$(mktemp -d "$PWD/build/distribution.XXXXXXXX")
app="$work/WegDamit.app"
echo "Release staging directory: $work"
case "${1:-}" in
  --archive)
    ditto -x -k "${2:?Supply the signed WegDamit ZIP}" "$work"
    ;;
  ""|--prepare)
    ./check.sh
    ./build.sh
    ditto build/WegDamit.app "$app"
    swiftc -swift-version 5 -parse-as-library -target x86_64-apple-macos15.0 \
      -module-cache-path "$XDG_CACHE_HOME/wegdamit" Sources/*.swift -o "$work/intel"
    lipo -create "$work/intel" build/WegDamit.app/Contents/MacOS/WegDamit \
      -output "$app/Contents/MacOS/WegDamit"
    codesign --force --options runtime --timestamp --sign "$identity" "$app"
    ;;
  *) echo "Usage: ./release.sh [--prepare | --archive signed.zip]" >&2; exit 2 ;;
esac
verify() {
  local bundle="$1"
  codesign --verify --all-architectures --deep --strict --verbose=2 \
    -R='anchor apple generic and identifier "local.wegdamit.mac" and certificate leaf[subject.OU] = "35SW4ET5AE" and certificate leaf[field.1.2.840.113635.100.6.1.13] exists' "$bundle"
  local details
  for arch in arm64 x86_64; do
    lipo -archs "$bundle/Contents/MacOS/WegDamit" | grep -qw "$arch"

    details=$(codesign -d --arch "$arch" --verbose=4 "$bundle" 2>&1)
    [[ "$details" == *'(runtime)'* && "$details" == *'Timestamp='* ]] || exit 1
  done
}
verify "$app"
ditto -c -k --keepParent --sequesterRsrc "$app" "$work/submission.zip"
if [[ "${1:-}" == --prepare ]]; then
  echo "Signed only. Run ./release.sh --archive '$work/submission.zip' to notarize."
  exit 0
fi
xcrun notarytool submit "$work/submission.zip" --keychain-profile "$profile" --keychain "$HOME/Library/Keychains/login.keychain-db" \
  --wait --no-progress --output-format json | tee "$work/submission.json"
[[ "$(plutil -extract status raw "$work/submission.json")" == Accepted ]] || {
  id=$(plutil -extract id raw "$work/submission.json")
  xcrun notarytool log "$id" --keychain-profile "$profile" --keychain "$HOME/Library/Keychains/login.keychain-db"
  exit 1
}
xcrun stapler staple "$app"
version=$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")
zip="WegDamit-$version-macOS.zip"
ditto -c -k --keepParent --sequesterRsrc "$app" "$work/$zip"
ditto -x -k "$work/$zip" "$work/verify"
copy="$work/verify/WegDamit.app"
verify "$copy"
xcrun stapler validate "$copy"
spctl --assess --type execute --verbose=2 "$copy"
mkdir -p build/verified
mv "$work/$zip" "build/verified/$zip"
echo "Verified: $PWD/build/verified/$zip"
