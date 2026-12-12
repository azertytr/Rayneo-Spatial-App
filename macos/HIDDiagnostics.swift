import Foundation
import IOKit
import IOKit.hid

private let gtVendorID = 0x3941
private let gtProductID = 0xAF50

/// Enumerates matching GT devices and prints properties without opening any device.
/// Returns 0 after a property-only snapshot, including no matches.
func runHIDDiagnostics() -> Int32 {
    let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
    let matching: [[String: Any]] = [[kIOHIDVendorIDKey as String: gtVendorID, kIOHIDProductIDKey as String: gtProductID]]
    IOHIDManagerSetDeviceMatchingMultiple(manager, matching as CFArray)

    let devices = (IOHIDManagerCopyDevices(manager) as? Set<IOHIDDevice>) ?? []
    var count = 0
    for device in devices {
        let vendor = IOHIDDeviceGetProperty(device, kIOHIDVendorIDKey as CFString) as? Int ?? 0
        let product = IOHIDDeviceGetProperty(device, kIOHIDProductIDKey as CFString) as? Int ?? 0
        guard vendor == gtVendorID && product == gtProductID else { continue }
        count += 1
        let name = IOHIDDeviceGetProperty(device, kIOHIDProductKey as CFString) as? String ?? ""
        let manufacturer = IOHIDDeviceGetProperty(device, kIOHIDManufacturerKey as CFString) as? String ?? ""
        let usagePage = IOHIDDeviceGetProperty(device, kIOHIDPrimaryUsagePageKey as CFString) as? Int ?? 0
        let usage = IOHIDDeviceGetProperty(device, kIOHIDPrimaryUsageKey as CFString) as? Int ?? 0
        print(String(format: "GT HID vid=%04x pid=%04x usage_page=%04x usage=%04x manufacturer=\"%@\" product=\"%@\"", vendor, product, usagePage, usage, manufacturer, name))
    }
    print("Enumeration complete: \(count) matching device(s). No devices were opened.")
    if count == 0 { print("No match is not proof of incompatibility: check USB connection and OS visibility. Expected VID 3941 PID af50.") }
    return 0
}
