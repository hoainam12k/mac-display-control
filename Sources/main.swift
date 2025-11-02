import Foundation
import ArgumentParser
import CoreGraphics

@main
struct MonitorControl: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "mac-monitors-control",
        abstract: "Control macOS displays - enable, disable, and persist display configurations",
        version: "1.0.0",
        subcommands: [List.self, Enable.self, Disable.self, Status.self, Restore.self, Install.self, Uninstall.self],
        defaultSubcommand: List.self
    )
}

// MARK: - List Command
extension MonitorControl {
    struct List: ParsableCommand {
        static let configuration = CommandConfiguration(
            abstract: "List all connected displays"
        )

        func run() {
            let displays = DisplayManager.getDisplayList()

            if displays.isEmpty {
                print("No displays found")
                return
            }

            print("\nConnected Displays:")
            print("==================")
            for display in displays {
                print(display.description)
            }
            print()
        }
    }
}

// MARK: - Enable Command
extension MonitorControl {
    struct Enable: ParsableCommand {
        static let configuration = CommandConfiguration(
            abstract: "Enable a display"
        )

        @Argument(help: "Display ID to enable")
        var displayID: UInt32

        func run() throws {
            guard DisplayManager.displayExists(displayID: displayID) else {
                print("Error: Display \(displayID) not found")
                throw ExitCode.failure
            }

            print("Enabling display \(displayID)...")

            if DisplayManager.enableDisplay(displayID: displayID) {
                print("✓ Display \(displayID) enabled successfully")

                // Remove from disabled list in config
                try ConfigManager.removeDisabledDisplay(displayID: displayID)
            } else {
                print("✗ Failed to enable display \(displayID)")
                throw ExitCode.failure
            }
        }
    }
}

// MARK: - Disable Command
extension MonitorControl {
    struct Disable: ParsableCommand {
        static let configuration = CommandConfiguration(
            abstract: "Disable a display"
        )

        @Argument(help: "Display ID to disable")
        var displayID: UInt32

        @Flag(name: .shortAndLong, help: "Save this configuration to be applied at startup")
        var save: Bool = false

        func run() throws {
            guard DisplayManager.displayExists(displayID: displayID) else {
                print("Error: Display \(displayID) not found")
                throw ExitCode.failure
            }

            print("Disabling display \(displayID)...")

            if DisplayManager.disableDisplay(displayID: displayID) {
                print("✓ Display \(displayID) disabled successfully")

                if save {
                    try ConfigManager.addDisabledDisplay(displayID: displayID)
                    print("✓ Configuration saved (will be applied at startup)")
                }
            } else {
                print("✗ Failed to disable display \(displayID)")
                throw ExitCode.failure
            }
        }
    }
}

// MARK: - Status Command
extension MonitorControl {
    struct Status: ParsableCommand {
        static let configuration = CommandConfiguration(
            abstract: "Show current configuration and status"
        )

        func run() {
            let displays = DisplayManager.getDisplayList()
            let config = ConfigManager.loadConfig()

            print("\nCurrent Display Status:")
            print("======================")
            for display in displays {
                let willBeDisabled = config.disabledDisplayIDs.contains(display.id)
                let status = display.isActive ? "enabled" : "disabled"
                let persistNote = willBeDisabled ? " [will be disabled at startup]" : ""
                print("Display \(display.id): \(display.name) - \(status)\(persistNote)")
            }

            if !config.disabledDisplayIDs.isEmpty {
                print("\nSaved Configuration:")
                print("===================")
                print("Displays to disable at startup: \(config.disabledDisplayIDs.map(String.init).joined(separator: ", "))")
                print("Config file: \(ConfigManager.getConfigPath())")
            }
            print()
        }
    }
}

// MARK: - Restore Command
extension MonitorControl {
    struct Restore: ParsableCommand {
        static let configuration = CommandConfiguration(
            abstract: "Apply saved display configuration"
        )

        func run() {
            ConfigManager.applyConfig()
        }
    }
}

// MARK: - Install Command
extension MonitorControl {
    struct Install: ParsableCommand {
        static let configuration = CommandConfiguration(
            abstract: "Install LaunchAgent for automatic startup"
        )

        func run() throws {
            let launchAgentDir = FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Library")
                .appendingPathComponent("LaunchAgents")

            let plistPath = launchAgentDir.appendingPathComponent("com.mac-monitors-control.plist")

            // Get the path to the current executable
            guard let executablePath = getExecutablePath() else {
                print("Error: Could not determine executable path")
                throw ExitCode.failure
            }

            // Create plist content
            let plistContent = """
            <?xml version="1.0" encoding="UTF-8"?>
            <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
            <plist version="1.0">
            <dict>
                <key>Label</key>
                <string>com.mac-monitors-control</string>
                <key>ProgramArguments</key>
                <array>
                    <string>\(executablePath)</string>
                    <string>restore</string>
                </array>
                <key>RunAtLoad</key>
                <true/>
                <key>KeepAlive</key>
                <false/>
                <key>StandardOutPath</key>
                <string>/tmp/mac-monitors-control.log</string>
                <key>StandardErrorPath</key>
                <string>/tmp/mac-monitors-control.error.log</string>
            </dict>
            </plist>
            """

            // Ensure LaunchAgents directory exists
            if !FileManager.default.fileExists(atPath: launchAgentDir.path) {
                try FileManager.default.createDirectory(
                    at: launchAgentDir,
                    withIntermediateDirectories: true,
                    attributes: nil
                )
            }

            // Write plist file
            try plistContent.write(to: plistPath, atomically: true, encoding: .utf8)
            print("✓ LaunchAgent plist created at: \(plistPath.path)")

            // Load the LaunchAgent
            let task = Process()
            task.executableURL = URL(fileURLWithPath: "/bin/launchctl")
            task.arguments = ["bootstrap", "gui/\(getuid())", plistPath.path]

            try task.run()
            task.waitUntilExit()

            if task.terminationStatus == 0 {
                print("✓ LaunchAgent loaded successfully")
                print("\nThe tool will now run automatically at login to restore your display configuration.")
            } else {
                print("⚠ Warning: Failed to load LaunchAgent (may already be loaded)")
                print("Try uninstalling first with: mac-monitors-control uninstall")
            }
        }

        private func getExecutablePath() -> String? {
            // Try to get the path of the current executable
            let path = CommandLine.arguments[0]

            // If it's a relative path, make it absolute
            if path.hasPrefix("/") {
                return path
            } else {
                let currentDir = FileManager.default.currentDirectoryPath
                return "\(currentDir)/\(path)"
            }
        }
    }
}

// MARK: - Uninstall Command
extension MonitorControl {
    struct Uninstall: ParsableCommand {
        static let configuration = CommandConfiguration(
            abstract: "Uninstall LaunchAgent"
        )

        func run() throws {
            let launchAgentDir = FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Library")
                .appendingPathComponent("LaunchAgents")

            let plistPath = launchAgentDir.appendingPathComponent("com.mac-monitors-control.plist")

            // Unload the LaunchAgent
            let task = Process()
            task.executableURL = URL(fileURLWithPath: "/bin/launchctl")
            task.arguments = ["bootout", "gui/\(getuid())/com.mac-monitors-control"]

            try task.run()
            task.waitUntilExit()

            if task.terminationStatus == 0 {
                print("✓ LaunchAgent unloaded successfully")
            } else {
                print("⚠ Warning: LaunchAgent may not be loaded")
            }

            // Remove plist file
            if FileManager.default.fileExists(atPath: plistPath.path) {
                try FileManager.default.removeItem(at: plistPath)
                print("✓ LaunchAgent plist removed")
            } else {
                print("⚠ LaunchAgent plist not found")
            }

            print("\nThe tool will no longer run automatically at login.")
        }
    }
}
