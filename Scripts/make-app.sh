#!/bin/sh
set -eu

project_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
cd "$project_root"

binary_directory="$(swift build -c release --show-bin-path)"
swift build -c release

app_path="$project_root/build/Pomo.app"
mkdir -p "$app_path/Contents/MacOS"
mkdir -p "$app_path/Contents/Resources"
cp "$binary_directory/PomoMenuBar" "$app_path/Contents/MacOS/PomoMenuBar"
cp "$project_root/Resources/Info.plist" "$app_path/Contents/Info.plist"
codesign --force --sign - --timestamp=none "$app_path"

printf '%s\n' "Created $app_path"
