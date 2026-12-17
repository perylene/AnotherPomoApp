#!/bin/sh
set -eu

project_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
cd "$project_root"
version="$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)"
image="AnotherPomoApp-$version-arm64.dmg"
cd "${1:-build}"
shasum -a 256 "$image" | diff - SHA256SUMS.txt
cat SHA256SUMS.txt
hdiutil verify "$image"
mount="$(mktemp -d)"
trap 'hdiutil detach -quiet "$mount" && rmdir "$mount"' EXIT
hdiutil attach -quiet -readonly -nobrowse -mountpoint "$mount" "$image"
app="$mount/AnotherPomoApp.app"
codesign --verify --strict "$app"
test "$(lipo -archs "$app/Contents/MacOS/AnotherPomoApp")" = arm64
cmp "$project_root/Resources/Info.plist" "$app/Contents/Info.plist"
cmp "$project_root/Resources/Credits.rtf" "$app/Contents/Resources/Credits.rtf"
cmp "$project_root/Resources/AppIconV7.icns" "$app/Contents/Resources/AppIconV7.icns"
cmp "$project_root/LICENSE" "$app/Contents/Resources/LICENSE"
