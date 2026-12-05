import Foundation
import KursorCore

// kursor-probe: discover and test devices on real hardware.
//
//   kursor-probe list                 every HID interface on this Mac
//   kursor-probe descriptors VID PID  report descriptors of one device (hex IDs)
//   kursor-probe g502 info            HID++ version, name and feature list
//   kursor-probe g502 dpi             current DPI and supported range
//   kursor-probe g502 dpi 1600        set DPI (switches the mouse to host mode)
//   kursor-probe g502 onboard         give control back to the mouse's stored profiles

func hex(_ value: Int, width: Int = 4) -> String {
    let s = String(value, radix: 16, uppercase: true)
    return String(repeating: "0", count: max(0, width - s.count)) + s
}

func hexBytes(_ bytes: [UInt8]) -> String {
    bytes.map { hex(Int($0), width: 2) }.joined(separator: " ")
}

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("error: \(message)\n".utf8))
    exit(1)
}

func usage() -> Never {
    print("""
    usage:
      kursor-probe list
      kursor-probe descriptors <vendorID hex> <productID hex>
      kursor-probe g502 info
      kursor-probe g502 dpi [value]
      kursor-probe g502 onboard
    """)
    exit(2)
}

func list() {
    let devices = HIDEnumerator.devices()
    print("Found \(devices.count) HID interfaces.\n")
    print("VID  PID  UsagePg Usage In  Out Feat Transport  Manufacturer / Product")
    for d in devices {
        print("\(hex(d.vendorID)) \(hex(d.productID)) 0x\(hex(d.primaryUsagePage)) 0x\(hex(d.primaryUsage)) "
              + "\(String(d.maxInputReportSize).padding(toLength: 3, withPad: " ", startingAt: 0)) "
              + "\(String(d.maxOutputReportSize).padding(toLength: 3, withPad: " ", startingAt: 0)) "
              + "\(String(d.maxFeatureReportSize).padding(toLength: 4, withPad: " ", startingAt: 0)) "
              + "\(d.transport.padding(toLength: 10, withPad: " ", startingAt: 0)) \(d.manufacturer) / \(d.product)")
    }
    print("\nTip: usage page 0xFF00 or higher is vendor-specific; that is where lighting commands usually go.")
}

func descriptors(_ args: [String]) {
    guard args.count == 2, let vid = Int(args[0], radix: 16), let pid = Int(args[1], radix: 16) else { usage() }
    let devices = HIDEnumerator.devices(vendorID: vid, productID: pid)
    guard !devices.isEmpty else { fail("no device \(hex(vid)):\(hex(pid))") }
    for d in devices {
        print("== \(d)")
        print("   usage pairs: " + d.usagePairs.map { "0x\(hex($0.page))/0x\(hex($0.usage))" }.joined(separator: ", "))
        print("   report sizes: in \(d.maxInputReportSize), out \(d.maxOutputReportSize), feature \(d.maxFeatureReportSize)")
        let bytes = d.reportDescriptor
        stride(from: 0, to: bytes.count, by: 16).forEach {
            print("   " + hexBytes(Array(bytes[$0..<min($0 + 16, bytes.count)])))
        }
        print()
    }
}

func g502(_ args: [String]) {
    let driver: G502Driver
    do {
        guard let found = try G502Driver.connect() else {
            fail("no G502 HID++ interface found. Plug the mouse in and run `kursor-probe list`.")
        }
        driver = found
    } catch {
        fail("could not open the G502: \(error)")
    }

    do {
        switch args.first {
        case "info":
            let version = try driver.channel.protocolVersion()
            print("Model: \(driver.displayName)")
            print("HID++ version: \(version.major).\(version.minor)")
            if let name = try? driver.channel.deviceName() { print("Device name: \(name)") }
            print("\nFeatures:")
            for feature in try driver.channel.allFeatures() {
                let name = HIDPPFeature(rawValue: feature.id)?.name ?? "unknown"
                print("  [\(hex(Int(feature.index), width: 2))] 0x\(hex(Int(feature.id)))  \(name)")
            }
        case "dpi":
            if args.count >= 2 {
                guard let requested = Int(args[1]) else { usage() }
                let set = try driver.setDPI(requested)
                print("DPI set to \(set).")
            }
            let capability = try driver.dpiCapability()
            print("Current DPI: \(try driver.currentDPI())")
            switch capability {
            case .list(let values): print("Supported: \(values.map(String.init).joined(separator: ", "))")
            case .range(let min, let max, let step): print("Supported: \(min) to \(max) in steps of \(step)")
            }
        case "onboard":
            try driver.releaseHostControl()
            print("The mouse is back on its stored (onboard) profile.")
        default:
            usage()
        }
    } catch {
        fail("\(error)")
    }
}

var arguments = Array(CommandLine.arguments.dropFirst())
guard let command = arguments.first else { usage() }
arguments.removeFirst()

switch command {
case "list": list()
case "descriptors": descriptors(arguments)
case "g502": g502(arguments)
default: usage()
}
