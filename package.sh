#!/bin/bash
set -eu
build=${1:?Supply the build directory}
out="$build/dist"
mkdir -p "$out"
stage=$(mktemp -d "$build/image.XXXXXX")
ditto "$build/TabView.app" "$stage/TabView.app"
ln -s /Applications "$stage/Applications"
cp Install.txt "$stage/Read Me.txt"
hdiutil create -volname "TabView 2.8" -srcfolder "$stage" -format UDZO -fs HFS+ "$out/TabView.dmg"
cp "$build/TabView.apk" "$out/TabView.apk"
hdiutil verify "$out/TabView.dmg"
mount=$(mktemp -d "$build/verify.XXXXXX")
hdiutil attach -readonly -nobrowse -mountpoint "$mount" "$out/TabView.dmg"
trap 'hdiutil detach "$mount"' EXIT
codesign --verify --deep --strict --verbose "$mount/TabView.app"
test "$(readlink "$mount/Applications")" = /Applications
cmp "$mount/TabView.app/Contents/MacOS/TabView" "$build/TabView.app/Contents/MacOS/TabView"
"$mount/TabView.app/Contents/MacOS/adb" version
