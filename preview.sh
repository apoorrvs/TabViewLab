#!/bin/bash
set -eu
cd "$(dirname "$0")"
case "${1:-preview}" in
 preview) id=preview; name=Discovery ;;
 adaptive) id=adaptive; name=Adaptive ;;
 *) echo "Usage: bash preview.sh [preview|adaptive]" >&2; exit 2 ;;
esac
preview=$(mktemp -d "$PWD/rebuild.XXXXXX")
cp *.h main.m Icon.m *.java AndroidManifest.xml Info.plist build.sh "$preview/"
cp -R res "$preview/"
cd "$preview"
sed -i '' "s/local\.tabview\.a9/local.tabview.$id/g" main.m Info.plist AndroidManifest.xml *.java
sed -i '' "s|tabview/a9/|tabview/$id/|g" build.sh
sed -i '' "s/android:label=\"TabView\"/android:label=\"TabView $name\"/" AndroidManifest.xml
sed -i '' "s/self.win.title=@\"TabView\"/self.win.title=@\"TabView $name\"/" main.m
plutil -replace CFBundleName -string "TabView $name" Info.plist
bash build.sh
mv rebuild.*/TabView.app "./TabView $name.app"
mv rebuild.*/TabView.apk "./TabView-$name.apk"
printf 'Preview in %s\n' "$preview"
