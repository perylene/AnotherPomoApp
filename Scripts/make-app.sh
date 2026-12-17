#!/bin/sh
set -eu

project_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
cd "$project_root"

binary_directory="$(swift build -c release --show-bin-path)"
swift build -c release

app_path="${APA_OUTPUT_DIR:-$project_root/build}/AnotherPomoApp.app"
mkdir -p "$app_path/Contents/MacOS"
mkdir -p "$app_path/Contents/Resources"
cp "$binary_directory/AnotherPomoApp" "$app_path/Contents/MacOS/AnotherPomoApp"
strip -S "$app_path/Contents/MacOS/AnotherPomoApp"
cp "$project_root/Resources/Info.plist" "$app_path/Contents/Info.plist"
cp "$project_root/Resources/AppIconV7.icns" "$app_path/Contents/Resources/AppIconV7.icns"
cp "$project_root/Resources/Credits.rtf" "$app_path/Contents/Resources/Credits.rtf"
cp "$project_root/LICENSE" "$app_path/Contents/Resources/LICENSE"
codesign --force --sign - --timestamp=none "$app_path"
codesign --verify --strict "$app_path"
touch "$app_path"

printf '%s\n' "Created $app_path"
