import Foundation

public struct DisplayConfig: Codable {
    var disabledDisplayIDs: [UInt32]

    public init(disabledDisplayIDs: [UInt32] = []) {
        self.disabledDisplayIDs = disabledDisplayIDs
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
            let config = try JSONDecoder().decode(DisplayConfig.self, from: data)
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

    // Add display to disabled list
    public static func addDisabledDisplay(displayID: UInt32) throws {
        var config = loadConfig()
        if !config.disabledDisplayIDs.contains(displayID) {
            config.disabledDisplayIDs.append(displayID)
            try saveConfig(config)
        }
    }

    // Remove display from disabled list
    public static func removeDisabledDisplay(displayID: UInt32) throws {
        var config = loadConfig()
        config.disabledDisplayIDs.removeAll { $0 == displayID }
        try saveConfig(config)
    }

    // Check if display should be disabled
    public static func isDisplayDisabled(displayID: UInt32) -> Bool {
        let config = loadConfig()
        return config.disabledDisplayIDs.contains(displayID)
    }

    // Apply saved configuration
    public static func applyConfig() {
        let config = loadConfig()

        guard !config.disabledDisplayIDs.isEmpty else {
            print("No saved display configurations to apply")
            return
        }

        print("Applying saved display configuration...")

        for displayID in config.disabledDisplayIDs {
            if DisplayManager.displayExists(displayID: displayID) {
                if DisplayManager.disableDisplay(displayID: displayID) {
                    print("✓ Disabled display \(displayID)")
                } else {
                    print("✗ Failed to disable display \(displayID)")
                }
            } else {
                print("⊗ Display \(displayID) not found (may be disconnected)")
            }
        }
    }

    // Apply configuration aggressively - try to disable even if display isn't visible
    public static func applyConfigAggressive() {
        let config = loadConfig()

        guard !config.disabledDisplayIDs.isEmpty else {
            return
        }

        for displayID in config.disabledDisplayIDs {
            // Try to disable without checking if it exists first
            // Failures are silently ignored (display truly doesn't exist)
            _ = DisplayManager.disableDisplay(displayID: displayID, silent: true)
        }
    }
}
