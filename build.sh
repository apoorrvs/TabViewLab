#!/bin/bash
set -eu
cd "$(dirname "$0")"
root="$PWD"
export JAVA_HOME="${JAVA_HOME:-$(/usr/libexec/java_home -v 21)}"
sdk="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
export PATH="${BUILD_TOOLS:-$sdk/build-tools/35.0.0}:$JAVA_HOME/bin:$PATH"
out=$(mktemp -d "$root/rebuild.XXXXXX")
echo "Building in $out"
app="$out/TabView.app"
mkdir -p "$app/Contents/MacOS" "$out/classes" "$out/dex"
tools="${PLATFORM_TOOLS:-$sdk/platform-tools}"
mkdir -p "$app/Contents/Resources"
cp "$tools/adb" "$app/Contents/MacOS/adb"
cp "$tools/NOTICE.txt" "$app/Contents/Resources/Platform-Tools-NOTICE.txt"
cp Info.plist "$app/Contents/"
mkdir "$out/TabView.iconset"
clang -fobjc-arc -framework Cocoa Icon.m -o "$out/draw-icon"
"$out/draw-icon" "$out/TabView.iconset"
iconutil -c icns "$out/TabView.iconset" -o "$app/Contents/Resources/TabView.icns"
clang -arch arm64 -arch x86_64 -mmacosx-version-min=14.0 -I "$root" -O2 -fobjc-arc -fmodules -framework Security -framework Network -framework IOKit -framework VideoToolbox -framework Cocoa -framework ScreenCaptureKit -framework CoreMedia -framework CoreVideo -framework CoreGraphics main.m -o "$app/Contents/MacOS/TabView"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
cd "$out"
jar="${ANDROID_JAR:-$sdk/platforms/android-35/android.jar}"
javac --release 11 -cp "$jar" -d classes "$root/Pairing.java" "$root/PeerProof.java" "$root/TabletIdentity.java" "$root/Discovery.java" "$root/Adaptive.java" "$root/Resolution.java" "$root/Setup.java" "$root/Display.java" "$root/Keyboard.java"
d8 --min-api 29 --lib "$jar" --output dex classes/local/tabview/a9/*.class
aapt2 compile --dir "$root/res" -o resources.zip
aapt2 link -I "$jar" --manifest "$root/AndroidManifest.xml" -o raw.apk resources.zip
(cd dex && zip -q ../raw.apk classes.dex)
zipalign -f 4 raw.apk aligned.apk
key="${TABVIEW_KEY:-$HOME/.tabview/usb.p12}"
pass="${TABVIEW_PASS_FILE:-$HOME/.tabview/pass}"
if [[ ! -f "$key" && ! -f "$pass" && -z "${TABVIEW_KEY:-}" && -z "${TABVIEW_PASS_FILE:-}" ]]; then
 (
  umask 077
  set -C
  mkdir -p "$HOME/.tabview"
  openssl rand -hex 24 > "$pass"
  keytool -genkeypair -alias tabview -keyalg RSA -keysize 2048 -validity 7000 -keystore "$key" -storepass:file "$pass" -dname CN=TabView
 )
fi
apksigner sign --ks "$key" --ks-pass "file:$pass" --out TabView.apk aligned.apk
apksigner verify TabView.apk
