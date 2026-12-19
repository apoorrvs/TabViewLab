#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
out=$(mktemp -d "$PWD/rebuild.XXXXXX")
clang -I. -fobjc-arc -framework Foundation -framework Security tests/Interop.m -o "$out/check"
javac --release 11 -d "$out" tests/Interop.java PeerProof.java
cd "$out"
./check
if [[ ${1:-} == --device ]]; then
  adb_usb(){ adb -d "$@"; }
  d8 --min-api 29 --output fixture.jar local/tabview/a9/*.class
  remote=$(adb_usb shell mktemp -d /data/local/tmp/tabview.XXXXXX)
  [[ "$remote" =~ ^/data/local/tmp/tabview\.[a-zA-Z0-9]+$ ]] || exit 1
  trap 'adb_usb shell "rm -rf $remote"' EXIT
  adb_usb push fixture.jar mac.pub nonce mac.sig "$remote/" >/dev/null
  adb_usb shell "cd $remote && chmod 400 fixture.jar && CLASSPATH=$remote/fixture.jar app_process /system/bin local.tabview.a9.Interop"
  adb_usb pull "$remote/java.pub" "$remote/java.sig" . >/dev/null
else
  java -cp . local.tabview.a9.Interop
fi
./check verify
echo "Both directions passed, including wrong keys and changed challenges."
