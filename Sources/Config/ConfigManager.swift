import Foundation

public struct DisplayConfig: Codable {
    // New format: store persistent display identifiers
    var disabledDisplays: [DisplayIdentifier]

    // Legacy format: keep for backward compatibility
    var disabledDisplayIDs: [UInt32]?

    public init(disabledDisplays: [DisplayIdentifier] = []) {
        self.disabledDisplays = disabledDisplays
        self.disabledDisplayIDs = nil
    }

    // Legacy initializer for backward compatibility
    public init(disabledDisplayIDs: [UInt32]) {
        self.disabledDisplayIDs = disabledDisplayIDs
        self.disabledDisplays = []
    }
}

public class ConfigManager {
    private static let configDirectory = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".config")
        .appendingPathComponent("mac-display-control")

    private static let configFilePath = configDirectory.appendingPathComponent("config.json")

    // Ensure config directory exists
    private static func ensureConfigDirectory() throws {
        if !FileManager.default.fileExists(atPath: configDirectory.path) {
            try FileManager.default.createDirectory(
                at: configDirectory,
                withIntermediateDirectories: true,
                attributes: nil
            )
        }
    }

    // Load configuration
    public static func loadConfig() -> DisplayConfig {
        guard FileManager.default.fileExists(atPath: configFilePath.path) else {
            return DisplayConfig()
        }

        do {
            let data = try Data(contentsOf: configFilePath)
            var config = try JSONDecoder().decode(DisplayConfig.self, from: data)

            // Migrate legacy format to new format
            if let legacyIDs = config.disabledDisplayIDs, !legacyIDs.isEmpty {
                print("Migrating legacy display configuration to new format...")

                // Try to map legacy display IDs to current display identifiers
                let currentDisplays = DisplayManager.getDisplayList()
                var migratedIdentifiers: [DisplayIdentifier] = []

                for legacyID in legacyIDs {
                    if let display = currentDisplays.first(where: { $0.id == legacyID }) {
                        migratedIdentifiers.append(display.identifier)
                        print("  Migrated display \(legacyID) -> \(display.identifier.description)")
                    } else {
                        print("  Warning: Display \(legacyID) not found, skipping")
                    }
                }

                config.disabledDisplays = migratedIdentifiers
                config.disabledDisplayIDs = nil

                // Save the migrated config
                try? saveConfig(config)
                print("Migration complete!")
            }

            return config
        } catch {
            print("Warning: Failed to load config: \(error.localizedDescription)")
            return DisplayConfig()
        }
    }

    // Save configuration
    public static func saveConfig(_ config: DisplayConfig) throws {
        try ensureConfigDirectory()

        let encoder = JSONEncoder()
        encoder.outputFormatting = .prettyPrinted
        let data = try encoder.encode(config)
        try data.write(to: configFilePath, options: .atomic)
    }

    // Get config file path for display
    public static func getConfigPath() -> String {
        return configFilePath.path
    }

    // Add display to disabled list (new identifier-based method)
    public static func addDisabledDisplay(identifier: DisplayIdentifier) throws {
        var config = loadConfig()
        if !config.disabledDisplays.contains(where: { $0 == identifier }) {
            config.disabledDisplays.append(identifier)
            try saveConfig(config)
        }
    }

    // Add display to disabled list (legacy ID-based method for compatibility)
    public static func addDisabledDisplay(displayID: UInt32) throws {
        let identifier = DisplayManager.getDisplayIdentifier(displayID: displayID)
        try addDisabledDisplay(identifier: identifier)
    }

    // Remove display from disabled list (new identifier-based method)
    public static func removeDisabledDisplay(identifier: DisplayIdentifier) throws {
        var config = loadConfig()
        config.disabledDisplays.removeAll { $0 == identifier }
        try saveConfig(config)
    }

    // Remove display from disabled list (legacy ID-based method for compatibility)
    public static func removeDisabledDisplay(displayID: UInt32) throws {
        let identifier = DisplayManager.getDisplayIdentifier(displayID: displayID)
        try removeDisabledDisplay(identifier: identifier)
    }

    // Check if display should be disabled (new identifier-based method)
    public static func isDisplayDisabled(identifier: DisplayIdentifier) -> Bool {
        let config = loadConfig()
        return config.disabledDisplays.contains(where: { $0 == identifier })
    }

    // Check if display should be disabled (legacy ID-based method for compatibility)
    public static func isDisplayDisabled(displayID: UInt32) -> Bool {
        let identifier = DisplayManager.getDisplayIdentifier(displayID: displayID)
        return isDisplayDisabled(identifier: identifier)
    }

    // Apply saved configuration
    public static func applyConfig() {
        let config = loadConfig()

        guard !config.disabledDisplays.isEmpty else {
            print("No saved display configurations to apply")
            return
        }

        print("Applying saved display configuration...")

        for identifier in config.disabledDisplays {
            print("Looking for display: \(identifier.description)")

            if let currentID = DisplayManager.findDisplayByIdentifier(identifier) {
                if DisplayManager.disableDisplay(displayID: currentID) {
                    print("✓ Disabled display \(currentID): \(identifier.name)")
                } else {
                    print("✗ Failed to disable display \(currentID): \(identifier.name)")
                }
            } else {
                print("⊗ Display '\(identifier.name)' not found (may be disconnected)")
            }
        }
    }

    // Apply configuration aggressively - try to disable even if display isn't visible
    public static func applyConfigAggressive() {
        let config = loadConfig()

        guard !config.disabledDisplays.isEmpty else {
            return
        }

        for identifier in config.disabledDisplays {
            // Find the current display ID for this identifier
            if let currentID = DisplayManager.findDisplayByIdentifier(identifier) {
                // Try to disable without verbose output
                _ = DisplayManager.disableDisplay(displayID: currentID, silent: true)
            }
        }
    }
}
