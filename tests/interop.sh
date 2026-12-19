#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
out=$(mktemp -d "$PWD/rebuild.XXXXXX")
clang -I. -fobjc-arc -framework Foundation -framework Security tests/Interop.m -o "$out/check"
javac --release 11 -d "$out" tests/Interop.java PeerProof.java
cd "$out"
./check
java -cp . local.tabview.a9.Interop
./check verify
echo "Both directions passed, including wrong keys and changed challenges."
