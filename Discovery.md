# Wi-Fi discovery preview

Build with the same SDK tools as the main app using `bash preview.sh`. The preview has separate Mac and Android identifiers. Leave the USB release installed.

1. Connect both devices to the same trusted Wi-Fi network. Keep the tablet setup screen open.
2. Tap **Show on local network for 60 seconds** on Android.
3. Open **TabView Discovery** on the Mac. Choose **Later** for screen and touch permissions. Select **Find tablets** and allow local network access if requested.
4. Match the temporary TabView name. Stop discovery on Android and check that the result disappears. Both sides expire after 60 seconds.

The Android app advertises a temporary DNS-SD name using NsdManager. The Mac browses with Network.framework. The UDP port is reserved only for the advertisement. No application data is processed. Other devices can imitate the name. Never use it to authorise access. Guest networks may block multicast or isolate clients.

For a Mac-only check, compile and run the local Bonjour fixture.

```sh
clang -fobjc-arc -fmodules -framework Cocoa -framework Network TestDiscovery.m -o /tmp/tabview-discovery-test
/tmp/tabview-discovery-test
```
