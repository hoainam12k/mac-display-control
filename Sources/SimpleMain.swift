import Foundation
import CoreGraphics
import IOKit.pwr_mgt

// IOKit message constants
private let kIOMessageSystemWillPowerOn: UInt32 = 0xe0000320
private let kIOMessageSystemHasPoweredOn: UInt32 = 0xe0000300

@main
struct CLI {
    static func main() {
        run()
    }
}

// Simple CLI without ArgumentParser for testing
func printHelp() {
    print("""
    mac-display-control - Control macOS displays

    Usage:
      list              List all connected displays with status
      enable <id>       Enable a display (reconnect cable if it fails)
      disable <id>      Disable a display (add --save to persist)
      main <id>         Set display as the main display
      forget <id>       Remove display from disabled list (without enabling)
      restore           Apply saved configuration
      monitor           Run continuous monitoring daemon (auto-restore on changes)
      install           Install LaunchAgent for monitoring at login
                        Add --restore-only to only run restore at login (no monitoring)
      uninstall         Uninstall LaunchAgent
      help              Show this help

    Note: Once disabled, displays may need to be physically reconnected
          or macOS restarted to enable them again.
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
    case "main":
        guard args.count >= 3, let displayID = UInt32(args[2]) else {
            print("Error: Display ID required")
            exit(1)
        }
        setMain(displayID: displayID)
    case "forget":
        guard args.count >= 3, let displayID = UInt32(args[2]) else {
            print("Error: Display ID required")
            exit(1)
        }
        forget(displayID: displayID)
    case "restore":
        restore()
    case "monitor":
        monitor()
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
    let config = ConfigManager.loadConfig()

    if displays.isEmpty && config.disabledDisplayIDs.isEmpty {
        print("No displays found")
        return
    }

    print("\nConnected Displays:")
    print("==================")

    // Show visible displays
    for display in displays {
        let willBeDisabled = config.disabledDisplayIDs.contains(display.id)
        let status = display.isActive ? "enabled" : "disabled"
        let persistNote = willBeDisabled ? " → will be disabled at startup" : ""

        print("\(display.description)")
        print("  Status: \(status)\(persistNote)")
    }

    // Show disabled displays that are not currently visible
    let visibleIDs = Set(displays.map { $0.id })
    let hiddenDisabledIDs = config.disabledDisplayIDs.filter { !visibleIDs.contains($0) }

    if !hiddenDisabledIDs.isEmpty {
        print("\nHidden/Disabled Displays:")
        print("-------------------------")
        for displayID in hiddenDisabledIDs {
            print("Display \(displayID): [currently disabled/hidden]")
            print("  Status: disabled (not visible to macOS)")
            print("  To enable: ./mac-monitors-control enable \(displayID)")
        }
    }

    // Show configuration summary if there are saved settings
    if !config.disabledDisplayIDs.isEmpty {
        print("\nSaved Configuration:")
        print("-------------------")
        print("Displays to disable at startup: \(config.disabledDisplayIDs.map(String.init).joined(separator: ", "))")
        print("Config file: \(ConfigManager.getConfigPath())")
    }

    print()
}

func enable(displayID: UInt32) {
    // Try to enable even if not currently visible (it might be disabled)
    print("Enabling display \(displayID)...")

    if DisplayManager.enableDisplay(displayID: displayID) {
        print("✓ Display \(displayID) enabled successfully")

        do {
            try ConfigManager.removeDisabledDisplay(displayID: displayID)
        } catch {
            print("Warning: Failed to update config: \(error)")
        }
    } else {
        // Check if it's in the disabled list
        if ConfigManager.isDisplayDisabled(displayID: displayID) {
            print("⚠ Display \(displayID) is in the disabled list but could not be enabled")
            print("  This display may need to be physically reconnected or require a restart")
        } else {
            print("✗ Display \(displayID) not found or could not be enabled")
        }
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

func setMain(displayID: UInt32) {
    guard DisplayManager.displayExists(displayID: displayID) else {
        print("Error: Display \(displayID) not found")
        exit(1)
    }

    print("Setting display \(displayID) as main display...")

    if DisplayManager.setMainDisplay(displayID: displayID) {
        print("✓ Display \(displayID) is now the main display")
    } else {
        print("✗ Failed to set display \(displayID) as main display")
        exit(1)
    }
}

func forget(displayID: UInt32) {
    if ConfigManager.isDisplayDisabled(displayID: displayID) {
        do {
            try ConfigManager.removeDisabledDisplay(displayID: displayID)
            print("✓ Display \(displayID) removed from disabled list")
            print("  Note: The display is still offline. Reconnect the cable or restart to see it again.")
        } catch {
            print("Error: Failed to update config: \(error)")
            exit(1)
        }
    } else {
        print("Display \(displayID) is not in the disabled list")
    }
}

func restore() {
    ConfigManager.applyConfig()
}

func monitor() {
    print("Starting display monitor daemon...")
    print("Monitoring for screen wake/unlock events to restore display configuration.")
    print("Press Ctrl+C to stop.\n")

    let config = ConfigManager.loadConfig()

    if config.disabledDisplayIDs.isEmpty {
        print("⚠ Warning: No displays configured to be disabled.")
        print("Use 'disable <id> --save' to save display preferences first.")
        return
    }

    print("Monitoring displays: \(config.disabledDisplayIDs.map(String.init).joined(separator: ", "))")
    print("Configuration will be restored after screen wake/unlock events.\n")

    // Set up wake notification
    var notificationPort: IONotificationPortRef?
    var notifier: io_object_t = 0

    let runLoop = CFRunLoopGetCurrent()

    // Create a notification port and add it to the run loop
    notificationPort = IONotificationPortCreate(kIOMainPortDefault)
    guard let port = notificationPort else {
        print("Error: Failed to create notification port")
        return
    }

    CFRunLoopAddSource(runLoop, IONotificationPortGetRunLoopSource(port).takeUnretainedValue(), .defaultMode)

    // Callback for wake events
    let callback: IOServiceInterestCallback = { (refcon, service, messageType, messageArgument) in
        if messageType == kIOMessageSystemWillPowerOn || messageType == kIOMessageSystemHasPoweredOn {
            let timestamp = getTimestamp()
            print("[\(timestamp)] Screen wake detected, restoring display configuration...")

            // Wait a moment for displays to initialize
            sleep(2)

            // Apply the saved configuration
            ConfigManager.applyConfig()

            print("[\(timestamp)] Configuration restored")
        }
    }

    // Register for sleep/wake notifications
    let service = IOServiceGetMatchingService(kIOMainPortDefault,
                                              IOServiceMatching("IODisplayWrangler"))

    if service == 0 {
        print("Error: Failed to get IODisplayWrangler service")
        IONotificationPortDestroy(port)
        return
    }

    let result = IOServiceAddInterestNotification(port, service,
                                                  kIOGeneralInterest,
                                                  callback, nil, &notifier)

    IOObjectRelease(service)

    if result != KERN_SUCCESS {
        print("Error: Failed to register for wake notifications")
        IONotificationPortDestroy(port)
        return
    }

    print("[\(timestamp())] Monitor daemon started")
    print("[\(timestamp())] Monitoring displays: \(config.disabledDisplayIDs.map(String.init).joined(separator: ", "))")
    print("[\(timestamp())] Check interval: 2 seconds")
    print("[\(timestamp())] Logs will show when displays are disabled\n")
    fflush(stdout)

    // Simple approach: just run aggressive restore periodically with logging
    DispatchQueue.global(qos: .background).async {
        var restoreCount = 0
        while true {
            sleep(2)
            restoreCount += 1

            // Run aggressive restore with logging enabled
            // Enable debug mode on first check and every 5 minutes to verify config
            let shouldDebug = (restoreCount == 1) || (restoreCount % 150 == 0)
            ConfigManager.applyConfigAggressive(enableLogging: true, debugMode: shouldDebug)
            fflush(stdout)

            // Log status every 5 minutes (150 attempts at 2-second intervals)
            if restoreCount % 150 == 0 {
                let timestamp = getTimestamp()
                print("[\(timestamp)] Monitor active - checked \(restoreCount) times (\(restoreCount * 2 / 60) minutes uptime)")
                fflush(stdout)
            }
        }
    }

    // Run the run loop
    CFRunLoopRun()
}

func getTimestamp() -> String {
    let formatter = DateFormatter()
    formatter.dateFormat = "HH:mm:ss"
    return formatter.string(from: Date())
}

func timestamp() -> String {
    let formatter = DateFormatter()
    formatter.dateFormat = "HH:mm:ss"
    return formatter.string(from: Date())
}

func install() {
    let launchAgentDir = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library")
        .appendingPathComponent("LaunchAgents")

    let plistPath = launchAgentDir.appendingPathComponent("com.mac-display-control.plist")

    // Check for --restore-only flag
    let args = CommandLine.arguments
    let restoreOnly = args.contains("--restore-only")

    // Get the path to the current executable
    let executablePath: String
    let path = CommandLine.arguments[0]
    if path.hasPrefix("/") {
        executablePath = path
    } else {
        let currentDir = FileManager.default.currentDirectoryPath
        executablePath = "\(currentDir)/\(path)"
    }

    // Choose command based on mode
    let command = restoreOnly ? "restore" : "monitor"
    let keepAlive = restoreOnly ? "false" : "true"

    let plistContent = """
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
    <plist version="1.0">
    <dict>
        <key>Label</key>
        <string>com.mac-display-control</string>
        <key>ProgramArguments</key>
        <array>
            <string>\(executablePath)</string>
            <string>\(command)</string>
        </array>
        <key>RunAtLoad</key>
        <true/>
        <key>KeepAlive</key>
        <\(keepAlive)/>
        <key>StandardOutPath</key>
        <string>/tmp/mac-display-control.log</string>
        <key>StandardErrorPath</key>
        <string>/tmp/mac-display-control.error.log</string>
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

            if restoreOnly {
                print("\nRestore-only mode enabled.")
                print("Your display configuration will be restored once at login.")
                print("\nNote: macOS may re-enable displays after unlock/wake.")
                print("To enable continuous monitoring, reinstall without --restore-only flag.")
            } else {
                print("\nMonitoring mode enabled.")
                print("The monitoring daemon will run continuously in the background.")
                print("It will automatically re-disable displays if macOS re-enables them (e.g., after unlock).")
                print("\nView logs: tail -f /tmp/mac-display-control.log")
            }
        } else {
            print("⚠ Warning: Failed to load LaunchAgent (may already be loaded)")
            print("Try uninstalling first with: mac-display-control uninstall")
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

    let plistPath = launchAgentDir.appendingPathComponent("com.mac-display-control.plist")

    do {
        // Unload the LaunchAgent
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        task.arguments = ["bootout", "gui/\(getuid())/com.mac-display-control"]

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
