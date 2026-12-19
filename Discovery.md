# Wi-Fi pairing preview

Build with `bash preview.sh` using the SDK tools described in the README. Install the preview APK and open the matching Mac preview. These use separate app identifiers from the USB release. Pairing ends after verification. Video, gestures and typing still use USB.

## First pairing

1. Use the same trusted Wi-Fi network on both devices. Open the preview setup screen on the tablet and tap **Show on local network for 60 seconds**.
2. Open **TabView Discovery** on the Mac. Choose **Later** for display and touch permissions. Click **Find tablets**. Allow local network access if requested.
3. Check the temporary tablet name. Only one tablet should advertise at a time. Click **Pair**. macOS may request Keychain access for the preview, particularly after a rebuild. Complete signing within 60 seconds.
4. Compare all six groups on both screens. Select **Codes match** on both devices only if every group matches. Otherwise cancel. The discovery name alone cannot identify a trusted device.
5. Repeat steps 1 to 3 after restarting. Expect **Mac verified** on Android and **Tablet verified** on macOS. Keychain approval may still be needed.

To change devices use **Forget tablet** and **Forget paired Mac**. Forgetting removes the saved peer key. It keeps the local identity. If one side has lost its saved peer, compare codes again. A changed key requires explicitly forgetting the previous pairing.

## How verification works

The tablet advertises a random Bonjour name on `_tabview._tcp` and opens a temporary TLS 1.3 listener. The Mac checks the tablet's P-256 public key against the saved key when present. First contact is provisional. The Mac signs a protocol label, both public keys and a fresh tablet challenge. The tablet verifies the signature and checks any saved Mac key. The comparison code contains the first 96 bits of the SHA-256 digest of that message. The apps store full peer public keys after approval. This preview supports one peer and one connection attempt at a time.

The Android TLS identity uses a separate Android Keystore alias because the TLS provider needs to sign precomputed digests. The Mac identity lives in Keychain. Neither private key is advertised. The identity buttons display local fingerprints, which differ between devices.

## Tests

Run `bash tests/interop.sh` for the offline signature suite or add `--device` for Android with ADB and d8 on PATH. Stop other tablet advertisements before running the single-service Mac fixture.

```sh
clang -fobjc-arc -fmodules -framework Cocoa -framework Network -framework Security TestDiscovery.m -o /tmp/tabview-discovery-test
/tmp/tabview-discovery-test
```

Guest Wi-Fi may isolate clients. A failed attempt can require restarting discovery. This prototype has not undergone an independent security review.
