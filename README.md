# TabViewLab

Use a Samsung Galaxy Tab A9 (SM-X115) as a wired second display for an Apple silicon Mac. The app streams H.264 video over USB and sends tablet gestures back to macOS. It does not stream audio.

Landscape uses 1340 × 800 and targets 60 FPS. Portrait uses 640 × 1072 and supports rotation through 180 degrees. The original setup averaged 59.83 displayed FPS across three short landscape tests, including repeated frames. See [timing results](Timing.md). Other devices and macOS versions may behave differently. The Mac app uses private virtual display APIs.

## Start

1. Install Android SDK Platform Tools in `~/Library/Android/sdk/platform-tools`. The Mac app also checks `/opt/homebrew/bin/adb` and `/usr/local/bin/adb`.
2. Connect one tablet with a USB data cable. Enable USB debugging and authorise your Mac. Install the included receiver once with `~/Library/Android/sdk/platform-tools/adb -d install -r TabViewLab.apk`. The receiver has no launcher icon.
3. Extract `TabViewLab-macOS-arm64.zip`, or build the app locally. The archive is ad hoc signed and has no Apple notarisation. If macOS blocks it, build from source.
4. Open TabViewLab. Select an orientation and click Start. Allow screen recording for video. Mac Accessibility control is optional for touch and gives the app broad control over other apps. Grant it only if you trust this build.
5. Click Stop before disconnecting or changing orientation. Use Stop and Start to reconnect.

The archive uses standard ADB locations in place of the original development path. The Android APK is the tested version. The portable Mac build passed compilation and signature checks. The timing tests used the original Mac build.

## Controls

Tap to click. Swipe vertically to scroll. Hold a window title bar for half a second, drag and release. Adjust screen placement in System Settings under Displays.

For closed-lid use, connect Mac power before starting. Tap a text field, then tap Keyboard. Opening the lid hides the keyboard. If the Mac sleeps, reopen the lid.

The optional `zsh restore-animations.command` restores the tablet's three animation scales to 1×. Streaming does not require it.

## Build

Install Xcode command line tools, JDK 21, Android SDK Platform 35 and Build Tools 35.0.0. Run `bash build.sh`. Each build goes to a separate `rebuild.*` folder. Set `ANDROID_HOME`, `BUILD_TOOLS`, `ANDROID_JAR` or `JAVA_HOME` to override the defaults.

The first build creates a private signing key and password under `~/.tabview`. Back these up securely. To use an existing signing identity, set `TABVIEW_KEY` and `TABVIEW_PASS_FILE` to absolute paths. Android requires the original key to update an installed APK. A new key cannot update the included APK in place.
