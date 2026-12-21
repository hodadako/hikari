# Hikari Wallpaper Extension preview

This macOS 26–27 experiment registers `Midnight Window` under **Hikari** in the system Wallpaper and Screen Saver pickers. It uses a separate bundle identifier and a bundled movie to verify the system integration before adding access to the Hikari library. The main Hikari project and its macOS 15 Native Lock path are outside this project.

## Build and verify

Generate the project with `xcodegen generate` from this directory. Build the `HikariWallpaperPreview` scheme with Xcode 26 or later. The host app contains `HikariWallpaperPreviewExtension.appex` under `Contents/Extensions`.

For an unsigned local build, sign the extension with `Config/Extension.entitlements` before signing the app. Verify the full bundle with `codesign --verify --deep --strict`. The extension needs only App Sandbox and reads its bundled movie and thumbnail.

Run the settings-model check against the built extension on the Mac you intend to test:

```sh
swiftc -parse-as-library -target "$(uname -m)-apple-macos26.0" \
  Extension/WallpaperRuntime.swift Extension/WallpaperChoice.swift \
  Checks/SettingsModelSmoke.swift -o /tmp/hikari-wallpaper-settings-smoke
/tmp/hikari-wallpaper-settings-smoke /path/to/HikariWallpaperPreviewExtension.appex
```

Register the signed preview extension with `pluginkit -a` and reopen System Settings → Wallpaper. Select **Hikari → Midnight Window** to test the desktop. For a Lock Screen test, select it as the screen saver if needed, then lock and unlock the signed-in Mac. Re-select the original wallpaper and screen saver before using `pluginkit -r` to unregister the preview.

## API compatibility

The preview checks the host major version, the Apple signature of XPC callers, and the layouts of the private context and snapshot response types. The bundle builds for both arm64 and x86_64. Runtime verification on a Mac is required for each supported major version.

The WallpaperExtensionKit protocol and archive format were adapted from [Phosphene](https://github.com/muqiralabs/phosphene-livewallpaper/tree/1816e6e) under the included [MIT license](LICENSE-Phosphene.md). The required `sortID` field was confirmed against [Aerial's settings model](https://github.com/AerialScreensaver/Aerial/blob/dceaceb/WallpaperExtension/XPC/CodableShims.swift).

## Check playback without changing the system wallpaper

Run from the repository root on macOS 26 or 27. The check uses a temporary export directory
and the bundled movie. It never registers the extension. Omit `--play` to check composition
geometry, preview updates and selection withdrawal without running the decoder.

```sh
base=Experiments/WallpaperExtension
out="$(mktemp -d)"
swiftc -parse-as-library -D HIKARI_SYSTEM_WALLPAPER -target "$(uname -m)-apple-macos26.0" \
  Sources/HikariCore/WallpaperSelection.swift Sources/HikariWallpaperExtension/SelectionReader.swift \
  "$base/Extension/WallpaperRuntime.swift" "$base/Extension/WallpaperPlayback.swift" \
  "$base/Checks/PlaybackSmoke.swift" -o "$out/playback-smoke"
"$out/playback-smoke" --play
```

## Verification on macOS 27.2.1

- The ad-hoc signed Universal bundle registered as `com.apple.wallpaper`. System Settings listed **Hikari → Midnight Window** while Sequoia was selected.
- Selecting Midnight Window switched the system wallpaper directly. The extension logged 30 presented decoded frames, and the user confirmed motion on the signed-in Lock Screen.
- Selecting Sequoia again restored the original wallpaper and screen saver choices and options. Unregistering removed the preview from PluginKit.
- The main project's Swift package suite passed 152 tests with Xcode 26.6 and access to the Mac's media services.
- macOS 26 has a compiled deployment target. Runtime checks, library handoff, resource comparisons, and migration of existing Hikari wallpaper transactions are still required before shipping this path.
