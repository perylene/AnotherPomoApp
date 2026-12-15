#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
mkdir -p build
stage="$(mktemp -d "$PWD/build/dmg.XXXXXX")"
trap 'rm -rf "$stage"' EXIT
mkdir "$stage/image"
APA_OUTPUT_DIR="$stage/image" sh Scripts/make-app.sh
app="$stage/image/AnotherPomoApp.app"
arch="$(lipo -archs "$app/Contents/MacOS/AnotherPomoApp")"
version="$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")"
name="AnotherPomoApp-$version-$arch.dmg"
ln -s /Applications "$stage/image/Applications"
hdiutil create -quiet -volname AnotherPomoApp -fs HFS+ -format UDZO \
    -srcfolder "$stage/image" "$stage/$name"
hdiutil verify "$stage/$name"
mv "$stage/$name" "build/$name"
cd build
shasum -a 256 "$name" > SHA256SUMS.txt
shasum -a 256 -c SHA256SUMS.txt
