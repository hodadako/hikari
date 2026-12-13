import Foundation

@main
enum SettingsModelSmoke {
    static func main() throws {
        guard CommandLine.arguments.count == 2,
              let bundle = Bundle(path: CommandLine.arguments[1]),
              let identifier = bundle.bundleIdentifier,
              WallpaperRuntime.framework != nil else {
            throw PreviewError.incompatibleHost
        }
        guard let wallpaper = PreviewWallpaper(bundle: bundle) else {
            throw PreviewError.missingMovie
        }
        let model = try wallpaper.settingsModel(provider: identifier)
        guard NSStringFromClass(type(of: model)) == "WallpaperSettingsViewModelsXPC" else {
            throw PreviewError.incompatibleHost
        }
        print("The installed WallpaperExtensionKit decoded the Hikari settings model.")
    }
}
