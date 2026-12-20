# TabView

Use a Galaxy Tab A9 as a second Mac display over USB or Wi-Fi.

**[TabView Discovery setup and controls](Discovery.md)** · The latest source build adds paired Wi-Fi streaming, horizontal scrolling, pinch-to-zoom and a switch for the Mac display. With the lid closed, tap a text field to open the tablet keyboard. A connected physical keyboard suppresses the pop-up.

Run `bash preview.sh` with the [build tools](#build-from-source) installed. Use the matching Mac and Android apps from the folder it prints. Wi-Fi supports landscape. USB also supports portrait.

## Download TabView 2.8 for USB

| On your Mac | On your Galaxy Tab A9 |
| :--- | :--- |
| **[Download TabView.dmg](https://github.com/apoorrvs/TabViewLab/releases/download/v2.8/TabView.dmg)** | **[Download TabView.apk](https://github.com/apoorrvs/TabViewLab/releases/download/v2.8/TabView.apk)** |
| macOS 14 or later · Apple silicon or Intel | Android 10 or later · SM-X110 or SM-X115 |

[All 2.8 downloads and checksums](https://github.com/apoorrvs/TabViewLab/releases/tag/v2.8) · Both installers are public. No GitHub account is required. The older TabViewLab ZIP and APK in the source tree belong to a different build.

## Quick start for the 2.8 downloads

1. **Install on the Mac.** Open the DMG, drag TabView to Applications, eject the disk image and open TabView from Applications. The USB tool is included.
2. **Allow video.** Click **Allow Screen Recording** and enable TabView in System Settings. Reopen it if prompted. For touch and typing, also select **Allow Accessibility**. This gives TabView broad control of your Mac. You can skip it for display-only use.
3. **Install on the tablet.** Open the APK and then open TabView. Tap **Open Developer options** and turn on **USB debugging**. If Developer options is missing, go to Settings > About tablet > Software information and tap **Build number** seven times. Return to Settings > Developer options.
4. **Connect with a USB data cable.** Click **Start** on the Mac. Approve USB debugging on the tablet only for a Mac you trust. Click **Start** again if prompted.
5. **Move a window across.** Drag it past the edge of the Mac display. To change which edge, open System Settings > Displays > Arrange.

**Next time**, connect the cable, open TabView on the Mac and click **Start**. Click **Stop** before unplugging or changing orientation. Turn off USB debugging when you finish. Enable it again for the next session.

## Controls

- **Tap** to click. **Swipe vertically** to scroll.
- **Drag** by holding a title bar for half a second, then moving your finger.
- **Portrait** supports both upright and upside-down positions.
- **Closed lid** requires the Mac to stay awake. Connect power and start the stream before closing the lid. Tap a text field, then **Keyboard**. Reopen the lid if the Mac sleeps.

## If setup stalls

- The Mac app is ad hoc signed and has no Apple notarisation. macOS may block it. Verify the source before running it or build it locally.
- If the tablet stays blank, check the cable, USB debugging and the authorisation prompt. Connect only one tablet and click **Stop**, then **Start**.
- If video works but touch does not, enable TabView in the Mac's Privacy & Security settings under Accessibility or System & App Protection Override. Android needs no Accessibility service.
- Use the matching 2.8 apps on both devices. They install separately from TabViewLab.

## Performance and compatibility

Landscape targets 60 FPS at 1340 × 800. Portrait uses 640 × 1072. The earlier SM-X115 setup averaged 59.83 displayed FPS including repeated frames in [three short tests](Timing.md). These results do not guarantee 60 FPS. The 2.8 installers passed package checks. A complete connection on a second Mac and SM-X110 remains untested.

The Mac app uses private virtual display APIs. Compatibility can change with macOS. The stream carries video without audio.

## Build from source

Install Xcode command line tools, JDK 21, Android SDK Platform 35, Build Tools 35.0.0 and Platform Tools. Set `ANDROID_HOME` if the SDK is outside `~/Library/Android/sdk`.

1. Run `bash build.sh` from the repository root.
2. Copy the build directory printed by the script. Run `bash package.sh ./rebuild.XXXXXX` with that directory in place of the example.
3. Find the DMG and APK in the build directory's `dist` folder.

The first build creates a signing key and password in `~/.tabview`. Keep them private. To reuse a signing identity, set `TABVIEW_KEY` and `TABVIEW_PASS_FILE` to absolute paths. Updating an installed APK requires its original key.
