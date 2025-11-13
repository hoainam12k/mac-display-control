import Foundation
import CoreGraphics
import IOKit

// Persistent identifier for a display that survives restarts
public struct DisplayIdentifier: Codable, Equatable {
    let vendorID: UInt32
    let modelID: UInt32
    let serialNumber: UInt32
    let isBuiltin: Bool
    let name: String

    public init(vendorID: UInt32, modelID: UInt32, serialNumber: UInt32, isBuiltin: Bool, name: String) {
        self.vendorID = vendorID
        self.modelID = modelID
        self.serialNumber = serialNumber
        self.isBuiltin = isBuiltin
        self.name = name
    }

    var description: String {
        if isBuiltin {
            return "\(name) [Built-in]"
        }
        return "\(name) (Vendor: 0x\(String(vendorID, radix: 16)), Model: 0x\(String(modelID, radix: 16)), S/N: \(serialNumber))"
    }
}

public struct DisplayInfo: Codable {
    let id: UInt32
    let name: String
    let isMain: Bool
    let isOnline: Bool
    let isActive: Bool
    let isBuiltin: Bool
    let identifier: DisplayIdentifier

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
        // Try to get all displays - both active and inactive
        var onlineCount: UInt32 = 0
        var onlineDisplays = [CGDirectDisplayID](repeating: 0, count: 32)

        var activeCount: UInt32 = 0
        var activeDisplays = [CGDirectDisplayID](repeating: 0, count: 32)

        // Get online displays (includes disabled ones)
        _ = CGGetOnlineDisplayList(32, &onlineDisplays, &onlineCount)

        // Get active displays
        _ = CGGetActiveDisplayList(32, &activeDisplays, &activeCount)

        // Combine both lists to ensure we get all displays
        var allDisplayIDs = Set<CGDirectDisplayID>()
        for i in 0..<Int(onlineCount) {
            allDisplayIDs.insert(onlineDisplays[i])
        }
        for i in 0..<Int(activeCount) {
            allDisplayIDs.insert(activeDisplays[i])
        }

        let mainDisplayID = CGMainDisplayID()
        var displayInfos: [DisplayInfo] = []

        for displayID in allDisplayIDs {
            let name = getDisplayName(displayID: displayID)
            let isBuiltin = CGDisplayIsBuiltin(displayID) != 0
            let identifier = getDisplayIdentifier(displayID: displayID)

            let info = DisplayInfo(
                id: displayID,
                name: name,
                isMain: displayID == mainDisplayID,
                isOnline: CGDisplayIsOnline(displayID) != 0,
                isActive: CGDisplayIsActive(displayID) != 0,
                isBuiltin: isBuiltin,
                identifier: identifier
            )
            displayInfos.append(info)
        }

        // Sort by display ID for consistent ordering
        return displayInfos.sorted { $0.id < $1.id }
    }

    // Get persistent identifier for a display
    public static func getDisplayIdentifier(displayID: CGDirectDisplayID) -> DisplayIdentifier {
        let isBuiltin = CGDisplayIsBuiltin(displayID) != 0
        let vendorID = CGDisplayVendorNumber(displayID)
        let modelID = CGDisplayModelNumber(displayID)
        let serialNumber = CGDisplaySerialNumber(displayID)
        let name = getDisplayName(displayID: displayID)

        return DisplayIdentifier(
            vendorID: vendorID,
            modelID: modelID,
            serialNumber: serialNumber,
            isBuiltin: isBuiltin,
            name: name
        )
    }

    // Find a display by its persistent identifier
    public static func findDisplayByIdentifier(_ identifier: DisplayIdentifier) -> CGDirectDisplayID? {
        let displays = getDisplayList()

        // First try exact match (including serial number)
        if let match = displays.first(where: { $0.identifier == identifier }) {
            return match.id
        }

        // If no exact match, try matching without serial number
        // (some displays report serial number as 0 or it may change)
        if let match = displays.first(where: {
            $0.identifier.vendorID == identifier.vendorID &&
            $0.identifier.modelID == identifier.modelID &&
            $0.identifier.isBuiltin == identifier.isBuiltin
        }) {
            return match.id
        }

        return nil
    }

    // Get display name from IOKit
    private static func getDisplayName(displayID: CGDirectDisplayID) -> String {
        // Check if it's a built-in display first
        if CGDisplayIsBuiltin(displayID) != 0 {
            return "Built-in Display"
        }

        // Get vendor and model numbers for this display
        let vendor = CGDisplayVendorNumber(displayID)
        let model = CGDisplayModelNumber(displayID)

        // Map known vendor IDs to manufacturer names
        let vendorNames: [UInt32: String] = [
            0x10ac: "Dell",
            0x4d10: "Sharp",
            0x5a63: "ViewSonic",
            0x04ca: "LiteOn",
            0x472c: "Acer",
            0x4dd9: "Sony",
            0x1e6d: "LG",
            0x22f0: "HP",
            0x2d24: "Lenovo",
            0x38a3: "NEC",
            0x4c2d: "Samsung",
            0x593a: "Philips",
            0x5c23: "Wacom",
            0x04e8: "Samsung",
            0x0419: "Samsung",
            0x04d9: "Holtek",
            0x06cb: "BenQ"
        ]

        // Search through IODisplayConnect services to find matching display
        let matching = IOServiceMatching("IODisplayConnect")
        var iterator: io_iterator_t = 0

        if IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS {
            defer { IOObjectRelease(iterator) }

            var service = IOIteratorNext(iterator)
            while service != 0 {
                defer {
                    IOObjectRelease(service)
                    service = IOIteratorNext(iterator)
                }

                // Get display info dictionary
                guard let info = IODisplayCreateInfoDictionary(service, UInt32(kIODisplayOnlyPreferredName))?.takeRetainedValue() as? [String: Any] else {
                    continue
                }

                // Check if this service matches our display by vendor/model
                if let displayVendor = info["DisplayVendorID"] as? UInt32,
                   let displayModel = info["DisplayProductID"] as? UInt32,
                   displayVendor == vendor && displayModel == model {

                    // Try to get localized display name
                    if let names = info["DisplayProductName"] as? [String: String] {
                        if let name = names["en_US"] ?? names["en"] ?? names.values.first {
                            return name
                        }
                    }

                    // Fallback: try IODisplayEDID for EDID information
                    if let edidData = info["IODisplayEDID"] as? Data, edidData.count >= 128 {
                        // EDID descriptor blocks start at offset 54
                        // Look for monitor name descriptor (type 0xFC)
                        for blockOffset in stride(from: 54, to: 126, by: 18) {
                            if edidData[blockOffset] == 0x00 && edidData[blockOffset + 1] == 0x00 &&
                               edidData[blockOffset + 3] == 0xFC {
                                // Found monitor name descriptor
                                let nameData = edidData[(blockOffset + 5)..<(blockOffset + 18)]
                                if let name = String(data: nameData, encoding: .ascii)?
                                    .trimmingCharacters(in: .controlCharacters)
                                    .trimmingCharacters(in: .whitespaces),
                                   !name.isEmpty {
                                    return name
                                }
                            }
                        }
                    }
                }
            }
        }

        // Fallback to manufacturer name + model if we know the vendor
        if let vendorName = vendorNames[vendor] {
            return "\(vendorName) Display (0x\(String(model, radix: 16)))"
        }

        // Final fallback to generic name with vendor/model
        if vendor != 0 || model != 0 {
            return "Display (0x\(String(vendor, radix: 16))/0x\(String(model, radix: 16)))"
        }

        return "Unknown Display"
    }

    // Enable a display
    public static func enableDisplay(displayID: CGDirectDisplayID) -> Bool {
        // First check if display exists in the system at all
        let result = configureDisplay(displayID: displayID, enabled: true)

        // If it failed, it might be because the display is completely offline
        // Try one more time after a brief moment
        if !result {
            usleep(100000) // Wait 100ms
            return configureDisplay(displayID: displayID, enabled: true)
        }

        return result
    }

    // Disable a display
    public static func disableDisplay(displayID: CGDirectDisplayID, silent: Bool = false) -> Bool {
        // Safety check: don't disable the last active display
        let displays = getDisplayList()
        let activeDisplays = displays.filter { $0.isActive }

        // Only prevent if THIS display is active AND it's the last active one
        let isThisDisplayActive = activeDisplays.contains { $0.id == displayID }

        if isThisDisplayActive && activeDisplays.count <= 1 {
            if !silent {
                print("Error: Cannot disable the last active display")
            }
            return false
        }

        return configureDisplay(displayID: displayID, enabled: false, silent: silent)
    }

    // Core configuration function using private API
    private static func configureDisplay(displayID: CGDirectDisplayID, enabled: Bool, silent: Bool = false) -> Bool {
        var config: CGDisplayConfigRef? = nil

        guard CGBeginDisplayConfiguration(&config) == .success, let configRef = config else {
            if !silent {
                print("Error: Failed to begin display configuration")
            }
            return false
        }

        // Use the private API to enable/disable
        // Note: This requires linking against the private framework or using dlsym
        let result = performDisplayConfiguration(config: configRef, displayID: displayID, enabled: enabled, silent: silent)

        if result {
            let completeResult = CGCompleteDisplayConfiguration(configRef, .permanently)
            if completeResult != .success {
                CGCancelDisplayConfiguration(configRef)
                if !silent {
                    print("Error: Failed to complete display configuration")
                }
                return false
            }
            return true
        } else {
            CGCancelDisplayConfiguration(configRef)
            return false
        }
    }

    // Dynamic loading of private API
    private static func performDisplayConfiguration(config: CGDisplayConfigRef, displayID: CGDirectDisplayID, enabled: Bool, silent: Bool = false) -> Bool {
        // Try to use private API via dynamic loading
        guard let handle = dlopen("/System/Library/Frameworks/CoreGraphics.framework/CoreGraphics", RTLD_NOW) else {
            if !silent {
                print("Error: Could not load CoreGraphics framework")
            }
            return false
        }
        defer { dlclose(handle) }

        guard let symbol = dlsym(handle, "CGSConfigureDisplayEnabled") else {
            if !silent {
                print("Error: Could not find CGSConfigureDisplayEnabled symbol")
            }
            return false
        }

        typealias ConfigureFunction = @convention(c) (CGDisplayConfigRef, CGDirectDisplayID, Bool) -> CGError
        let configure = unsafeBitCast(symbol, to: ConfigureFunction.self)

        let error = configure(config, displayID, enabled)
        if error != .success {
            if !silent {
                print("Error: CGSConfigureDisplayEnabled failed with error code \(error.rawValue)")
            }
            return false
        }

        return true
    }

    // Check if a display exists
    public static func displayExists(displayID: CGDirectDisplayID) -> Bool {
        let displays = getDisplayList()
        return displays.contains { $0.id == displayID }
    }

    // Set a display as the main display
    public static func setMainDisplay(displayID: CGDirectDisplayID) -> Bool {
        // Check if display exists and is active
        guard displayExists(displayID: displayID) else {
            print("Error: Display \(displayID) not found")
            return false
        }

        // Check if it's already the main display
        let currentMainID = CGMainDisplayID()
        if displayID == currentMainID {
            print("Display \(displayID) is already the main display")
            return true
        }

        // Get all displays and save their current positions relative to the main display
        let displays = getDisplayList()
        var displayPositions: [CGDirectDisplayID: CGPoint] = [:]

        let currentMainBounds = CGDisplayBounds(currentMainID)
        for display in displays {
            let bounds = CGDisplayBounds(display.id)
            // Save position relative to current main display
            let relativeX = bounds.origin.x - currentMainBounds.origin.x
            let relativeY = bounds.origin.y - currentMainBounds.origin.y
            displayPositions[display.id] = CGPoint(x: relativeX, y: relativeY)
        }

        // Begin display configuration
        var config: CGDisplayConfigRef? = nil
        guard CGBeginDisplayConfiguration(&config) == .success, let configRef = config else {
            print("Error: Failed to begin display configuration")
            return false
        }

        // Get the new main display's current position offset
        let newMainBounds = CGDisplayBounds(displayID)
        let offsetX = newMainBounds.origin.x
        let offsetY = newMainBounds.origin.y

        // Reposition all displays to maintain their relative positions
        for display in displays {
            if let relativePos = displayPositions[display.id] {
                // Calculate new position: maintain relative position but adjust for new main at (0,0)
                let newX = Int32(relativePos.x - offsetX)
                let newY = Int32(relativePos.y - offsetY)
                _ = CGConfigureDisplayOrigin(configRef, display.id, newX, newY)
            }
        }

        // Complete the configuration
        let completeResult = CGCompleteDisplayConfiguration(configRef, .permanently)
        if completeResult != .success {
            CGCancelDisplayConfiguration(configRef)
            print("Error: Failed to complete display configuration")
            return false
        }

        return true
    }
}
