import Foundation

/// Read-only checks for the user Aerial contract observed on Golden Gate.
/// Schema recognition and runtime lifecycle validation are separate requirements.
/// This does not create a manifest, materialize topology, or signal a service.
public enum NativeLockAerialCompatibility {
    public struct Snapshot: Equatable, Sendable {
        public let linkedChoiceCount: Int
        public let manifestSHA256: String
        public let wallpaperIndexSHA256: String
    }

    public static func inspect(
        manifest: Data, wallpaperIndex: Data, schemaVersion: Int = 1,
        requiredAssetID: String? = nil, previousSelectionManifest: Data? = nil
    ) throws -> Snapshot {
        let catalog = try NativeLockSafetyInspector.aerialManifest(from: manifest, schemaVersion: schemaVersion)
        guard let assets = catalog["assets"] as? [[String: Any]],
              let index = try PropertyListSerialization.propertyList(
                from: wallpaperIndex, options: [], format: nil
              ) as? [String: Any],
              index["SystemDefault"] is [String: Any],
              index["Displays"] is [String: Any],
              index["Spaces"] is [String: Any] else {
            throw NativeLockTransactionError.invalidWallpaperStore
        }
        var assetIDs = Set(assets.compactMap { $0["id"] as? String })
        if let requiredAssetID, !assetIDs.contains(requiredAssetID) {
            throw NativeLockTransactionError.transactionMismatch
        }
        // A pre-existing 26/third-party selection can be absent from the
        // bundled 27 catalog. Recognize it only from a parsed schema-1 cache,
        // without copying those assets or treating it as the active 27 catalog.
        // Maintenance never supplies this fallback, and requiredAssetID above
        // must always exist in the actual target catalog.
        if let previousSelectionManifest {
            let previous = try NativeLockSafetyInspector.aerialManifest(from: previousSelectionManifest)
            assetIDs.formUnion((previous["assets"] as! [[String: Any]]).compactMap { $0["id"] as? String })
        }
        var count = 0
        try visit(index, assetIDs: assetIDs, count: &count)
        guard count > 0 else { throw NativeLockTransactionError.noWallpaperChoices }
        return Snapshot(
            linkedChoiceCount: count,
            manifestSHA256: NativeLockDigest.sha256(of: manifest),
            wallpaperIndexSHA256: NativeLockDigest.sha256(of: wallpaperIndex)
        )
    }

    /// Restore preserves foreign photo providers and layouts without Linked
    /// choices. It needs a readable index, not Apply's Aerial selection contract.
    public static func validateRestoreIndex(_ data: Data) throws {
        guard (try PropertyListSerialization.propertyList(from: data, options: [], format: nil)) is [String: Any] else {
            throw NativeLockTransactionError.invalidWallpaperStore
        }
    }

    private static func visit(_ value: Any, assetIDs: Set<String>, count: inout Int) throws {
        if let dictionary = value as? [String: Any] {
            if let linked = dictionary["Linked"] {
                guard let container = linked as? [String: Any],
                      let content = container["Content"] as? [String: Any],
                      let choices = content["Choices"] as? [[String: Any]],
                      choices.count == 1,
                      let choice = choices.first,
                      choice["Provider"] as? String == "com.apple.wallpaper.choice.aerials",
                      let configuration = choice["Configuration"] as? Data,
                      let decoded = try PropertyListSerialization.propertyList(
                        from: configuration, options: [], format: nil
                      ) as? [String: Any],
                      let assetID = decoded["assetID"] as? String,
                      UUID(uuidString: assetID) != nil,
                      assetIDs.contains(assetID),
                      let options = content["EncodedOptionValues"] as? Data,
                      let decodedOptions = try PropertyListSerialization.propertyList(
                        from: options, options: [], format: nil
                      ) as? [String: Any],
                      let values = decodedOptions["values"] as? [String: Any] else {
                    throw NativeLockTransactionError.invalidWallpaperStore
                }
                // macOS 27.2.1 also writes a binary {values: {}} for Apple Aerials
                // using the default placement. Keep these bytes intact for Restore.
                let usesDefault = values.isEmpty && decodedOptions.count == 1
                    && options.starts(with: "bplist00".utf8)
                guard usesDefault || hasExplicitPlacement(values) else {
                    throw NativeLockTransactionError.invalidWallpaperStore
                }
                count += 1
            }
            for child in dictionary.values { try visit(child, assetIDs: assetIDs, count: &count) }
        } else if let array = value as? [Any] {
            for child in array { try visit(child, assetIDs: assetIDs, count: &count) }
        }
    }

    private static func hasExplicitPlacement(_ values: [String: Any]) -> Bool {
        guard let placement = values["placement"] as? [String: Any],
              let picker = placement["picker"] as? [String: Any],
              let selected = picker["_0"] as? [String: Any],
              let placementID = selected["id"] as? String else { return false }
        return !placementID.isEmpty
    }
}
