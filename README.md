# TabView 3.0

Use a Galaxy Tab A9 as a second Mac display over USB or Wi-Fi. Tap, scroll, drag windows and pinch to zoom in supported apps.

The [Adaptive preview](#build-from-source) adds automatic sizing, a new Mac interface and matching icons. It installs separately as **TabView Adaptive**. The downloads below are the stable 3.0 release.

## Download both apps

| Mac | Galaxy Tab A9 |
| --- | --- |
| **[Download TabView.dmg](https://github.com/apoorrvs/TabViewLab/releases/download/v3.0/TabView.dmg)** | **[Download TabView.apk](https://github.com/apoorrvs/TabViewLab/releases/download/v3.0/TabView.apk)** |
| macOS 14 or later | Android 10 or later · SM-X110 or SM-X115 |

[Release notes](https://github.com/apoorrvs/TabViewLab/releases/tag/v3.0) · [SHA-256 checksums](https://github.com/apoorrvs/TabViewLab/releases/download/v3.0/SHA256SUMS.txt) · [Previous USB release](https://github.com/apoorrvs/TabViewLab/releases/tag/v2.8)

**Upgrading from 2.8?** Update both apps together. The TabView Discovery preview has separate permissions and pairing. If you used the preview, pair again in TabView 3.0.

## TabView Adaptive preview

<p align="center">
  <a href="docs/screenshots/mac.png"><img src="docs/screenshots/mac.png" width="45%" alt="Mac USB display controls for orientation, automatic resolution and the built-in screen"></a>
  <a href="docs/screenshots/android.png"><img src="docs/screenshots/android.png" width="53.5%" alt="Android Wi-Fi setup on a Galaxy Tab A9 with instructions for pairing with a Mac"></a>
</p>

## Quick start

1. **Mac.** Open the DMG, drag TabView into Applications, eject the image and open the app. The Mac build is ad hoc signed and has no Apple notarisation. Check the download source before opening.
2. **Permissions.** Enable Screen Recording for video. Enable Accessibility for touch and typing only if you trust the tablet to control the Mac. Reopen TabView if requested.
3. **Tablet.** Install the APK and open TabView. Choose either connection below.

### Wi-Fi · landscape

Join the same trusted local network. On the tablet, tap **Show on local network for 60 seconds**. On the Mac, click **Find tablets**, check the tablet name and click **Wi-Fi**. Allow local network and Keychain access if prompted. Compare all six groups of the pairing code on both screens before accepting. USB debugging is unnecessary. [Detailed Wi-Fi guide](Discovery.md)

### USB · landscape or portrait

Enable Developer options by tapping **Build number** seven times in Settings > About tablet > Software information. Enable **USB debugging**, connect a data cable and click **Start** on the Mac. Approve the prompt only for your Mac. Click **Start** again if needed. Turn USB debugging off after use.

Drag a window onto the tablet. Change the display arrangement in System Settings > Displays. Click **Stop** before changing orientation or connection.

## Controls

- Tap to click. Swipe horizontally or vertically to scroll. Hold a title bar for half a second to drag a window.
- Pinch to zoom in apps that support Mac magnification gestures.
- USB portrait supports upright and upside-down positions.
- With the lid open, **Turn off Mac display** keeps the Mac keyboard and trackpad available. Stop streaming to restore the display.
- For closed-lid use, connect Mac power first. Tap an editable field to open the tablet keyboard. The view shifts if the field would be covered. An external keyboard suppresses the pop-up. Reopen the lid if the Mac sleeps.

## If setup stalls

- The Mac app is ad hoc signed and has no Apple notarisation. macOS may block it. Verify the source before running it or build it locally.
- If the tablet stays blank, check the cable, USB debugging and the authorisation prompt. Connect only one tablet and click **Stop**, then **Start**.
- If video works but touch does not, enable TabView in the Mac's Privacy & Security settings under Accessibility or System & App Protection Override. Android needs no Accessibility service.
- If Wi-Fi disconnects, show the tablet on the network again, then click **Find tablets** and **Wi-Fi**.

## Performance and compatibility

Landscape targets 60 FPS at 1340 × 800. Portrait uses 640 × 1072. The earlier SM-X115 setup averaged 59.83 displayed FPS including repeated frames in [three short tests](Timing.md). These results do not guarantee 60 FPS. The 3.0 DMG and APK passed package checks. Live feature tests used the preview on an Apple silicon Mac and SM-X115. A complete connection on a second Mac and SM-X110 remains untested.

The Mac app uses private virtual display APIs. Compatibility can change with macOS. The stream carries video without audio.

## Build from source

**Adaptive preview.** Run `bash preview.sh adaptive` with the tools below. Install the matching TabView Adaptive app and APK together. They use separate app IDs, Mac permissions and Wi-Fi pairing. The 3.0 downloads above still use fixed sizes.

- In the Mac sidebar, choose **Permissions** (⌘,) to enable Screen Recording. Accessibility is optional for touch and typing. Use **USB cable** (⌘1) and **Start Display**, or **Wi-Fi** (⌘2), **Find Devices** and **Connect**. **Pair Only** saves the device without starting a stream. **Pairing** (⌘3) shows trust settings. **Quick guide** explains gestures and closed-lid use.
- Each connection reads the active Android display size and checks H.264 decoder support. The preview favours the largest hardware mode that reports 60 fps support. It falls back to other hardware modes and then software decoding. Each side must be even and between 240 and 4096 pixels, with a total limit of 4096 × 2160 pixels.
- USB supports landscape and portrait. Wi-Fi supports landscape. Reconnect after changing the Android resolution. The video stays centred without stretching if the window changes size.
- USB test charts and centre taps passed on a Galaxy Tab A9 (1340 × 800) and Pixel 6a (2400 × 1080) in both orientations. Other devices may have different decoder limits. Mac display creation and encoding must also support the chosen size.

- USB is selected at launch. Tap **Back to setup** during a USB connection attempt to stop retries and choose another connection.
- Select **Wi-Fi**, then tap **Show device for 60 seconds**. The button shows the tablet name and time left. Tap it again to stop, or select **USB cable**. The countdown applies only while waiting for a Mac.

Install Xcode command line tools, JDK 21, Android SDK Platform 35, Build Tools 35.0.0 and Platform Tools. Set `ANDROID_HOME` if the SDK is outside `~/Library/Android/sdk`.

1. Run `bash build.sh` from the repository root.
2. Copy the build directory printed by the script. Run `bash package.sh ./rebuild.XXXXXX` with that directory in place of the example.
3. Find the DMG and APK in the build directory's `dist` folder.

The first build creates a signing key and password in `~/.tabview`. Keep them private. To reuse a signing identity, set `TABVIEW_KEY` and `TABVIEW_PASS_FILE` to absolute paths. Updating an installed APK requires its original key.
