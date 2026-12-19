#!/bin/bash
set -eu
cd "$(dirname "$0")"
preview=$(mktemp -d "$PWD/rebuild.XXXXXX")
cp *.h main.m *.java AndroidManifest.xml Info.plist build.sh "$preview/"
cd "$preview"
sed -i '' 's/local\.tabview\.a9/local.tabview.preview/g' main.m Info.plist AndroidManifest.xml *.java
sed -i '' 's|tabview/a9/|tabview/preview/|g' build.sh
sed -i '' 's/android:label="TabView"/android:label="TabView Discovery"/' AndroidManifest.xml
sed -i '' 's/self.win.title=@"TabView"/self.win.title=@"TabView Discovery"/' main.m
bash build.sh
mv rebuild.*/TabView.app "./TabView Discovery.app"
mv rebuild.*/TabView.apk ./TabView-Discovery.apk
printf 'Preview in %s\n' "$preview"
