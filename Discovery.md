# Wi-Fi video preview

Build with `bash preview.sh` using the SDK tools described in the README. Install the preview APK and open the matching Mac preview. These use separate app identifiers from the USB release. The default **Start** button still uses USB. **Wi-Fi** supports landscape video, touch and typing with the Mac lid closed. Use USB for portrait. Update both preview apps together.

## Start wireless video

1. Stop the regular USB display. Open the preview on the tablet and tap **Show on local network for 60 seconds**.
2. Open the Mac preview. Allow Screen Recording. Allow Accessibility for TabView Discovery to use touch and typing on either connection. Click **Find tablets** and wait for the tablet name to match.
3. Click **Wi-Fi** to pair and stream. **Pair** checks identities without starting video. Approve Keychain access if macOS asks. During first pairing, compare all six groups on both devices before approving.
4. Move a window onto the virtual display. The system display name still says TabView USB even when the app reports Wi-Fi.
5. Tap to click. Swipe one finger horizontally or vertically to scroll. Hold for half a second to drag a window by its title bar. Pinch or spread two fingers over a web page or photo to zoom in apps that support Mac magnification gestures.
6. Keep the Mac on power. Close the lid and tap an editable field. The Android keyboard opens when macOS recognises the field. Use Android Back to dismiss it. Opening the lid also hides it. A physical keyboard connected to the Mac or tablet suppresses the pop-up. Disconnect it and tap the field again to use the on-screen keyboard. Some USB receivers report a keyboard even when the keyboard is switched off.
7. Click **Stop** on the Mac to disconnect. After a disconnect, repeat steps 1 to 3. The apps remember both identities. Reconnection is manual.

The preview uses the authenticated TLS session for H.264 video, lid updates and input. Only pair with a tablet you trust. Typing goes to the active Mac window. Ten clock probes estimate the relative clock offset. The sender allows three outstanding writes. When all three are pending, it pauses new video encoding and waits up to six seconds for a send slot. A longer stall ends the session. No USB tunnel or wireless ADB connection is required for video.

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

## Measuring video

Compile the motion fixture with `swiftc tests/motion.swift -o /tmp/tabview-motion`. Keep only one TabView virtual display active. Connect ADB for diagnostics and verify there is no video tunnel with `adb -d reverse --list` before measuring wireless. Run these commands one at a time with the matching stream active.

```sh
python3 tests/video.py local.tabview.preview /tmp/tabview-motion wifi
python3 tests/video.py local.tabview.a9 /tmp/tabview-motion usb
```

The first command briefly enables the TVTiming log tag, then restores its prior value. It matches Android presentation timestamps to scheduled decoder output. The second command measures presentation only on USB 2.8. Each sample covers about 12 seconds after warm-up. Only timing information is recorded.

| Wi-Fi run | Displayed FPS | Distinct capture timestamps/s | Median video delay | 95th percentile delay | Longest frame gap |
| --- | ---: | ---: | ---: | ---: | ---: |
| 1 | 59.74 | 59.57 | 77.9 ms | 86.6 ms | 33.3 ms |
| 2 | 59.42 | 59.42 | 80.7 ms | 89.1 ms | 33.1 ms |
| 3 | 59.66 | 59.58 | 80.5 ms | 88.1 ms | 49.2 ms |

The SM-X115 displayed 2,210 matched frames in three runs on the same Wi-Fi session. Delay starts at the Mac capture callback and ends at Android presentation. Clock alignment uses the shortest round trip (8.6 ms here). Asymmetry and drift add uncertainty. These are short desktop animation tests, not touch latency or a guarantee for other networks. One fresh USB run measured 57.73 displayed FPS. The historic USB sample in Timing.md averaged 59.83 FPS.

After a receiver restart and manual reconnection, another run measured 58.93 displayed FPS, 57.79 distinct capture timestamps per second, 80.7 ms median delay and 88.8 ms at the 95th percentile. The minimum clock round trip was 6.4 ms. The Mac kept sending video over en0 when the USB device disappeared during a separate cable removal check.

## Use the tablet with the Mac lid open

Start USB or Wi-Fi streaming. Click **Turn off Mac display** in TabView Discovery. The built-in keyboard and trackpad stay available. Click **Turn on Mac display** to restore the screen. Stopping the stream or quitting TabView also restores it. If the tablet freezes, use Command-Tab to select TabView Discovery and press Command-Q.

This uses the private macOS SkyLight function `SLSConfigureDisplayEnabled` with an app-only display configuration. It may stop working after a macOS update. The app requests a display disconnect and does not measure panel power.
