#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
destination="${1:-$PWD}"
temporary=$(mktemp -d "$PWD/artwork.XXXXXX")
trap 'rm -rf "$temporary"' EXIT
app="$destination/Codey Dance.app"
contents="$app/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources" "$temporary/CodeyDance.iconset"
flags=(-target arm64-apple-macos15.0 -swift-version 5)
common=(Sources/{Conductor,Dashboard,Music,PetProbe,Rhythm,Codey,Choreography,Stage}.swift)
xcrun swiftc "${flags[@]}" "${common[@]}" Checks/Tests.swift -o "$temporary/checks"
"$temporary/checks"
xcrun swiftc "${flags[@]}" "${common[@]}" Checks/Artwork.swift -o "$temporary/artwork"
"$temporary/artwork" "$temporary"
iconutil -c icns "$temporary/CodeyDance.iconset" -o "$contents/Resources/CodeyDance.icns"
cp Codey.webp "$contents/Resources/"
cp Info.plist "$contents/Info.plist"
plutil -lint "$contents/Info.plist"
xcrun swiftc "${flags[@]}" -O -whole-module-optimization Sources/*.swift -o "$contents/MacOS/CodeyDance"
codesign --force --sign - --timestamp=none "$app"
codesign --verify --strict "$app"
if [[ "${2:-}" == "--preview" ]]; then
    cp "$temporary/preview.png" ../preview.png
    cp "$temporary/CodeyDance.iconset/icon_128x128@2x.png" ../icon.png
fi
printf 'Built and verified %s\n' "$app"
