import Foundation
import CoreGraphics
import IOKit

public struct DisplayInfo: Codable {
    let id: UInt32
    let name: String
    let isMain: Bool
    let isOnline: Bool
    let isActive: Bool
    let isBuiltin: Bool

    var description: String {
        var flags: [String] = []
        if isMain { flags.append("main") }
        if isBuiltin { flags.append("built-in") }
        if !isActive { flags.append("disabled") }

        let flagsStr = flags.isEmpty ? "" : " [\(flags.joined(separator: ", "))]"
        return "Display \(id): \(name)\(flagsStr)"
    }
}

public class DisplayManager {

    // Get all connected displays
    public static func getDisplayList() -> [DisplayInfo] {
        var displayCount: UInt32 = 0
        var displays = [CGDirectDisplayID](repeating: 0, count: 32)

        guard CGGetActiveDisplayList(32, &displays, &displayCount) == .success else {
            return []
        }

        let mainDisplayID = CGMainDisplayID()
        var displayInfos: [DisplayInfo] = []

        for i in 0..<Int(displayCount) {
            let displayID = displays[i]
            let name = getDisplayName(displayID: displayID)
            let isBuiltin = CGDisplayIsBuiltin(displayID) != 0

            let info = DisplayInfo(
                id: displayID,
                name: name,
                isMain: displayID == mainDisplayID,
                isOnline: CGDisplayIsOnline(displayID) != 0,
                isActive: CGDisplayIsActive(displayID) != 0,
                isBuiltin: isBuiltin
            )
            displayInfos.append(info)
        }

        return displayInfos
    }

    // Get display name from IOKit
    private static func getDisplayName(displayID: CGDirectDisplayID) -> String {
        var serviceName = "Unknown Display"

        // Get IOService for the display
        _ = CGDisplayVendorNumber(displayID)
        _ = CGDisplayModelNumber(displayID)
        _ = CGDisplaySerialNumber(displayID)

        let matching = IOServiceMatching("IODisplayConnect")
        var iterator: io_iterator_t = 0

        if IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS {
            var service = IOIteratorNext(iterator)

            while service != 0 {
                let info = IODisplayCreateInfoDictionary(service, UInt32(kIODisplayOnlyPreferredName)).takeRetainedValue() as NSDictionary

                if let names = info["DisplayProductName"] as? [String: String],
                   let name = names["en_US"] ?? names.values.first {
                    serviceName = name
                    IOObjectRelease(service)
                    break
                }

                IOObjectRelease(service)
                service = IOIteratorNext(iterator)
            }
            IOObjectRelease(iterator)
        }

        return serviceName
    }

    // Enable a display
    public static func enableDisplay(displayID: CGDirectDisplayID) -> Bool {
        return configureDisplay(displayID: displayID, enabled: true)
    }

    // Disable a display
    public static func disableDisplay(displayID: CGDirectDisplayID) -> Bool {
        // Safety check: don't disable the last active display
        let displays = getDisplayList()
        let activeDisplays = displays.filter { $0.isActive }

        if activeDisplays.count <= 1 {
            print("Error: Cannot disable the last active display")
            return false
        }

        return configureDisplay(displayID: displayID, enabled: false)
    }

    // Core configuration function using private API
    private static func configureDisplay(displayID: CGDirectDisplayID, enabled: Bool) -> Bool {
        var config: CGDisplayConfigRef? = nil

        guard CGBeginDisplayConfiguration(&config) == .success, let configRef = config else {
            print("Error: Failed to begin display configuration")
            return false
        }

        // Use the private API to enable/disable
        // Note: This requires linking against the private framework or using dlsym
        let result = performDisplayConfiguration(config: configRef, displayID: displayID, enabled: enabled)

        if result {
            let completeResult = CGCompleteDisplayConfiguration(configRef, .permanently)
            if completeResult != .success {
                CGCancelDisplayConfiguration(configRef)
                print("Error: Failed to complete display configuration")
                return false
            }
            return true
        } else {
            CGCancelDisplayConfiguration(configRef)
            return false
        }
    }

    // Dynamic loading of private API
    private static func performDisplayConfiguration(config: CGDisplayConfigRef, displayID: CGDirectDisplayID, enabled: Bool) -> Bool {
        // Try to use private API via dynamic loading
        guard let handle = dlopen("/System/Library/Frameworks/CoreGraphics.framework/CoreGraphics", RTLD_NOW) else {
            print("Error: Could not load CoreGraphics framework")
            return false
        }
        defer { dlclose(handle) }

        guard let symbol = dlsym(handle, "CGSConfigureDisplayEnabled") else {
            print("Error: Could not find CGSConfigureDisplayEnabled symbol")
            return false
        }

        typealias ConfigureFunction = @convention(c) (CGDisplayConfigRef, CGDirectDisplayID, Bool) -> CGError
        let configure = unsafeBitCast(symbol, to: ConfigureFunction.self)

        let error = configure(config, displayID, enabled)
        if error != .success {
            print("Error: CGSConfigureDisplayEnabled failed with error code \(error.rawValue)")
            return false
        }

        return true
    }

    // Check if a display exists
    public static func displayExists(displayID: CGDirectDisplayID) -> Bool {
        let displays = getDisplayList()
        return displays.contains { $0.id == displayID }
    }
}
