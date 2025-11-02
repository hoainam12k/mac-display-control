import Foundation
import CoreGraphics

@main
struct CLI {
    static func main() {
        run()
    }
}

// Simple CLI without ArgumentParser for testing
func printHelp() {
    print("""
    mac-monitors-control - Control macOS displays

    Usage:
      list              List all connected displays
      enable <id>       Enable a display
      disable <id>      Disable a display (add --save to persist)
      status            Show current configuration
      restore           Apply saved configuration
      install           Install LaunchAgent
      uninstall         Uninstall LaunchAgent
      help              Show this help
    """)
}

func run() {
    let args = CommandLine.arguments

    guard args.count >= 2 else {
        list()
        return
    }

    let command = args[1]

    switch command {
    case "list":
        list()
    case "enable":
        guard args.count >= 3, let displayID = UInt32(args[2]) else {
            print("Error: Display ID required")
            exit(1)
        }
        enable(displayID: displayID)
    case "disable":
        guard args.count >= 3, let displayID = UInt32(args[2]) else {
            print("Error: Display ID required")
            exit(1)
        }
        let save = args.contains("--save") || args.contains("-s")
        disable(displayID: displayID, save: save)
    case "status":
        status()
    case "restore":
        restore()
    case "install":
        install()
    case "uninstall":
        uninstall()
    case "help", "-h", "--help":
        printHelp()
    default:
        print("Unknown command: \(command)")
        printHelp()
        exit(1)
    }
}

func list() {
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

func enable(displayID: UInt32) {
    guard DisplayManager.displayExists(displayID: displayID) else {
        print("Error: Display \(displayID) not found")
        exit(1)
    }

    print("Enabling display \(displayID)...")

    if DisplayManager.enableDisplay(displayID: displayID) {
        print("✓ Display \(displayID) enabled successfully")

        do {
            try ConfigManager.removeDisabledDisplay(displayID: displayID)
        } catch {
            print("Warning: Failed to update config: \(error)")
        }
    } else {
        print("✗ Failed to enable display \(displayID)")
        exit(1)
    }
}

func disable(displayID: UInt32, save: Bool) {
    guard DisplayManager.displayExists(displayID: displayID) else {
        print("Error: Display \(displayID) not found")
        exit(1)
    }

    print("Disabling display \(displayID)...")

    if DisplayManager.disableDisplay(displayID: displayID) {
        print("✓ Display \(displayID) disabled successfully")

        if save {
            do {
                try ConfigManager.addDisabledDisplay(displayID: displayID)
                print("✓ Configuration saved (will be applied at startup)")
            } catch {
                print("Error: Failed to save config: \(error)")
                exit(1)
            }
        }
    } else {
        print("✗ Failed to disable display \(displayID)")
        exit(1)
    }
}

func status() {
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

func restore() {
    ConfigManager.applyConfig()
}

func install() {
    let launchAgentDir = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library")
        .appendingPathComponent("LaunchAgents")

    let plistPath = launchAgentDir.appendingPathComponent("com.mac-monitors-control.plist")

    // Get the path to the current executable
    let executablePath: String
    let path = CommandLine.arguments[0]
    if path.hasPrefix("/") {
        executablePath = path
    } else {
        let currentDir = FileManager.default.currentDirectoryPath
        executablePath = "\(currentDir)/\(path)"
    }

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

    do {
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
    } catch {
        print("Error: \(error)")
        exit(1)
    }
}

func uninstall() {
    let launchAgentDir = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library")
        .appendingPathComponent("LaunchAgents")

    let plistPath = launchAgentDir.appendingPathComponent("com.mac-monitors-control.plist")

    do {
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
    } catch {
        print("Error: \(error)")
        exit(1)
    }
}
