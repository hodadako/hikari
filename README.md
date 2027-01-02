# Hikari

A macOS menu bar app that turns your videos into live wallpapers for your desktop and Lock Screen.

**[Download Hikari for macOS](https://github.com/hodadako/hikari/releases/latest)** · [한국어](README.ko.md)

## What you can do

- Loop one video across your displays and Spaces.
- Pause or switch videos from the menu bar. In Settings, choose **Fill** or **Fit**, mute playback, or pause while on battery.
- Find videos with search and favorites, edit their display names, and customize the app and menu bar icons.

## Install and play

1. Download `Hikari-macOS-portable.zip` from the latest release and unzip it.
2. Move `Hikari.app` to Applications and open it.
3. Open Hikari from the menu bar and choose **Change Content → Import Video…**. In the default mode on macOS 26 and 27, choosing a video can also update the Lock Screen.

Hikari includes two offline 16-second silent 4K loops. A new library
starts with **Christmas Window** in December (local time) and **Midnight Window**
the rest of the year. This first selection affects only the desktop. The selection stays the same when the month changes.

Both videos are available year-round. Updates keep your selection and playback
preference, reuse matching copies and add each bundled video once. After setup,
deleting a video keeps it out of the library. An interrupted setup retries on
the next launch.

While Hikari is running, it checks for new releases automatically. Allow Hikari
notifications in macOS to receive one alert per new version. Automatic checks are
at least 24 hours apart. Choose **Settings → About → Check for Updates** to check now.

Release builds are ad-hoc signed and have no Apple notarization. If macOS shows a first-launch warning, see [Apple’s guide to opening downloaded apps](https://support.apple.com/en-us/102445).

<details>
<summary>Check the download or install with an AI assistant</summary>

To check the download, save the ZIP and its `.sha256` file in the same folder. From that folder, run:

```sh
shasum -a 256 -c Hikari-macOS-portable.zip.sha256
```

To use an AI assistant, copy this prompt:

```text
Install Hikari from its latest GitHub release on this Mac. Ask me before selecting a video. On macOS 26 or 27, explain that selecting a video can also apply it to the macOS Lock Screen, and get my approval before proceeding.
```

</details>

## System Wallpaper beta

macOS 15 supports only the default mode. On macOS 26 and 27, you can let macOS play your video as both the wallpaper and screen saver.

1. Choose **Open Wallpaper Settings…** on first launch. If you choose **Keep Desktop Player**, you can enable **System Wallpaper** later in **Settings → General**. If a previous Lock Screen change is still active, choose **Restore Previous Wallpaper** first.
2. In **Wallpaper** in System Settings, select **Hikari → Current Hikari Video**. Starting setup suspends automatic Aerial changes. Hikari closes its desktop player once macOS starts playing your video. If playback is paused, the switch waits for playback to resume.
3. To use the same video as your screen saver, choose **Open Screen Saver Settings…** and select the same item. Selecting only the screen saver keeps Hikari's desktop player active.

**To return to the default mode**, choose a different wallpaper and screen saver in System Settings, then turn off **System Wallpaper** in Hikari. Use the default mode if Hikari is missing from the pickers.

### Playback and limitations

- System Settings shows a still of your selected video. If an old preview persists, reopen settings and reselect Hikari. Playback is silent and macOS may keep showing the last video after Hikari quits.
- The default menu bar icon also shows a sparkle during system wallpaper playback.
- While Hikari is running, changes to the selected video, pause state, battery settings and scaling take effect in the extension.
- The extension reads only the selected video and thumbnail through hard links in a dedicated folder. Displays in the same extension process share one player. Portrait videos with rotation metadata play upright.
- The extension uses private WallpaperExtensionKit interfaces, so behavior may vary by macOS version. Lock Screen transitions, external displays and power use still need testing on physical Macs.

## macOS support

| macOS | Macs | Lock Screen in default mode |
| --- | --- | --- |
| 15 Sequoia | Apple Silicon and Intel | Apply or restore the wallpaper in **Settings → General**. macOS asks for administrator approval. |
| 26 Tahoe | Apple Silicon and Intel | Selecting a video can update the Lock Screen automatically. New conversions require a compatible hardware HEVC encoder. |
| 27 Golden Gate | Apple Silicon | Selecting a video can update the Lock Screen automatically after Hikari checks the wallpaper store. New conversions require a compatible hardware HEVC encoder. |

Native Lock changes macOS-managed wallpaper settings. Back up your Mac before using it and select **Restore Previous Wallpaper** before a major macOS upgrade. On macOS 15, other accounts on the Mac may be able to read the Lock Screen copy while it is active.

Repeated-lock behavior still needs more testing on physical Macs. [Native Lock investigation](docs/NATIVE_LOCK_BLACK_SCREEN.md)

## Development

<details>
<summary>Build and test from source</summary>

Install Xcode 16 or later and [XcodeGen](https://github.com/yonaskolb/XcodeGen). Generate the project, then build or test the **Hikari** scheme in Xcode:

```sh
xcodegen generate
open Hikari.xcodeproj
```

Run `swift test` for the package tests.

</details>

[Release notes](https://github.com/hodadako/hikari/releases) · [Architecture](ARCHITECTURE.md) · [Verification history](docs/VERSION_ISSUES.md) · [Contributing](CONTRIBUTING.md) · [Security](SECURITY.md) · [MIT License](LICENSE)
