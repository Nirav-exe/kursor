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
//   kursor-probe g502 raw 8070 7      send one raw HID++ request and print the reply
//   kursor-probe g502 zones           list the mouse's light zones
//   kursor-probe g502 light FF0000    set mouse lights (also: off, cycle, breathe RRGGBB)
//   kursor-probe keyboard info        read the EvoFox keyboard's current lighting
//   kursor-probe keyboard color FF0000  set one static colour
//   kursor-probe keyboard mode wave   set a built-in effect (see `keyboard modes`)
//   kursor-probe keyboard off         lights off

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
      kursor-probe g502 zones
      kursor-probe g502 buttons [seconds] [quiet]
      kursor-probe g502 raw <feature hex> <function hex> [param bytes hex...]
      kursor-probe g502 light <RRGGBB | off | cycle | breathe RRGGBB>
      kursor-probe keyboard info | modes | off
      kursor-probe keyboard color <RRGGBB> [brightness 0-4]
      kursor-probe keyboard mode <name> [brightness 0-4] [speed 0-4]
      kursor-probe keyboard caps | direct [RRGGBB | walk | rows]   (live per-key colour, RAM only)
      kursor-probe sound [pulse | spectrum | ripple] [seconds]   (mouse lights follow the Mac's audio)
      kursor-probe lamps [RRGGBB | rainbow | release]   (Dynamic Lighting / LampArray devices, RAM only)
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
        let others = d.usagePairs.filter { $0.page != d.primaryUsagePage || $0.usage != d.primaryUsage }
        if !others.isEmpty {
            print("          also: " + others.map { "0x\(hex($0.page))/0x\(hex($0.usage))" }.joined(separator: ", "))
        }
    }
    print("\nTip: usage page 0xFF00 or higher is vendor-specific; that is where lighting commands usually go.")
    print("     Usage page 0x0059 usage 0x0001 is a Dynamic Lighting (LampArray) device: try `kursor-probe lamps`.")
}

func lamps(_ args: [String]) {
    let found = LampArrayDriver.findAll()
    guard !found.isEmpty else { fail("no Dynamic Lighting (LampArray) device is connected") }
    for device in found {
        print("== \(device)")
        do {
            let driver = try LampArrayDriver(device: device)
            let a = driver.attributes
            print("   \(a.lampCount) lamps, kind \(a.kind), \(a.width / 1000) × \(a.height / 1000) mm, "
                  + "fastest update every \(a.minUpdateInterval) µs")
            print("   reports: attributes \(driver.codec.attributesReportID), request \(driver.codec.lampRequestReportID), "
                  + "response \(driver.codec.lampResponseReportID), multi \(driver.codec.multiUpdateReportID) "
                  + "(\(driver.codec.multiUpdateCapacity) lamps), range \(driver.codec.rangeUpdateReportID), "
                  + "control \(driver.codec.controlReportID)")
            for lamp in driver.lamps.prefix(8) {
                print("   lamp \(lamp.id): x \(lamp.x) y \(lamp.y) µm, purposes 0x\(String(lamp.purposes, radix: 16)), "
                      + "levels \(lamp.levels.red)/\(lamp.levels.green)/\(lamp.levels.blue)/\(lamp.levels.intensity)")
            }
            if driver.lamps.count > 8 { print("   …") }
            switch args.first?.lowercased() {
            case nil:
                break
            case "release"?:
                try driver.releaseControl()
                print("   Handed the lights back to the device.")
            case "rainbow"?:
                let columns = driver.columns(count: 6)
                let palette = ["FF0000", "FF8000", "FFFF00", "00FF00", "0080FF", "8000FF"].compactMap(KursorCore.RGBColor.init(hex:))
                try driver.show { palette[columns[$0.id] ?? 0] }
                print("   Rainbow from left to right for 10 s.")
                Thread.sleep(forTimeInterval: 10)
            case let hexColor?:
                guard let color = KursorCore.RGBColor(hex: hexColor) else { usage() }
                try driver.showSolid(color)
                print("   All lamps \(color.hex) for 10 s.")
                Thread.sleep(forTimeInterval: 10)
            }
            driver.close()
        } catch {
            print("   Could not use it: \(error)")
        }
    }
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
        case "raw":
            // kursor-probe g502 raw 8070 8 01  -> feature 0x8070, function 8, params [01]
            guard args.count >= 3, let featureID = UInt16(args[1], radix: 16),
                  let function = UInt8(args[2], radix: 16) else { usage() }
            let params = args.dropFirst(3).compactMap { UInt8($0, radix: 16) }
            guard let featureIndex = try driver.channel.featureIndex(of: featureID) else {
                fail("feature 0x\(args[1]) not supported")
            }
            let reply = try driver.channel.call(featureIndex: featureIndex, function: function, params: params)
            print("Reply: " + reply.map { hex(Int($0), width: 2) }.joined(separator: " "))
        case "buttons":
            // Button spy (HID++ 0x8110): prints which buttons are held, for N seconds.
            // "buttons N quiet" also remaps buttons 3 and up to 0 while listening, to test that
            // spied buttons can be silenced (restored to 1...n afterwards).
            guard let spy = try driver.channel.featureIndex(of: 0x8110) else { fail("no button spy") }
            let seconds = args.count >= 2 ? Double(args[1]) ?? 15 : 15
            let quiet = args.count >= 3 && args[2] == "quiet"
            let count = Int(try driver.channel.call(featureIndex: spy, function: 0x0).first ?? 0)
            print("\(count) buttons. Remapping now: " + (try driver.channel.call(featureIndex: spy, function: 0x3))
                .prefix(count).map { hex(Int($0), width: 2) }.joined(separator: " "))
            driver.channel.onNotification = { message in
                guard message.featureIndex == spy else { return }
                let p = message.params
                let mask = p.count >= 2 ? Int(p[0]) << 8 | Int(p[1]) : 0
                let held = (0..<16).filter { mask & (1 << $0) != 0 }.map { "\($0 + 1)" }
                print("event fn \(message.function): " + p.prefix(4).map { hex(Int($0), width: 2) }.joined(separator: " ")
                      + "  held: " + (held.isEmpty ? "none" : held.joined(separator: ",")))
            }
            try driver.takeHostControl()
            if quiet {
                // Left and right click keep working; the rest are silenced.
                try driver.channel.call(featureIndex: spy, function: 0x4, params: [1, 2] + [UInt8](repeating: 0, count: 14))
                print("Buttons 3 and up remapped to 0 (should do nothing on the Mac).")
            }
            try driver.channel.call(featureIndex: spy, function: 0x1)
            print("Spying for \(Int(seconds)) s. Press each button.")
            Thread.sleep(forTimeInterval: seconds)
            try driver.channel.call(featureIndex: spy, function: 0x2)
            if quiet {
                try driver.channel.call(featureIndex: spy, function: 0x4,
                                        params: (1...16).map { UInt8($0 <= count ? $0 : 0) })
                print("Buttons restored.")
            }
            print("Spy stopped.")
        case "zones":
            for zone in try driver.lightingZones() {
                print("  zone \(zone.index): \(zone.name) (location \(zone.location), \(zone.effectCount) effects)")
                let ids = try driver.lightingEffectIDs(zone: zone.index)
                print("    effect IDs by index: \(ids.map { String(format: "0x%02X", $0) }.joined(separator: ", "))")
            }
        case "light":
            guard args.count >= 2 else { usage() }
            let effect: ColorLEDEffects.Effect
            switch args[1].lowercased() {
            case "off": effect = .off
            case "cycle": effect = .cycle()
            case "breathe":
                guard args.count >= 3, let color = KursorCore.RGBColor(hex: args[2]) else { usage() }
                effect = .breathing(color)
            default:
                guard let color = KursorCore.RGBColor(hex: args[1]) else { usage() }
                effect = .fixed(color)
            }
            try driver.setLighting(effect)
            print("Mouse lights set: \(effect)")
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

func keyboard(_ args: [String]) {
    if args.first == "modes" {
        for mode in EvisionProtocol.Mode.allCases {
            print("  \(String(describing: mode).padding(toLength: 12, withPad: " ", startingAt: 0)) \(mode.displayName)")
        }
        return
    }
    let driver: EvoFoxRoninDriver
    do {
        guard let found = try EvoFoxRoninDriver.connect() else {
            fail("no EvoFox Ronin (320F:5055) lighting interface found. Run `kursor-probe list` and check its IDs.")
        }
        driver = found
    } catch {
        fail("could not open the keyboard: \(error)")
    }
    func level(_ index: Int, _ fallback: Int) -> Int {
        args.count > index ? (Int(args[index]) ?? fallback) : fallback
    }
    do {
        switch args.first {
        case "info":
            guard let lighting = try driver.readLighting() else { fail("could not read the lighting block") }
            print("Mode: \(lighting.mode.displayName)")
            print("Brightness: \(lighting.brightness)/4, speed: \(lighting.speed)/4")
            print("Colour: \(lighting.color?.hex ?? "rainbow")")
        case "color":
            guard args.count >= 2, let color = KursorCore.RGBColor(hex: args[1]) else { usage() }
            try driver.setStaticColor(color, brightness: level(2, 4))
            print("Keyboard set to \(color.hex).")
        case "mode":
            guard args.count >= 2,
                  let mode = EvisionProtocol.Mode.allCases.first(where: { String(describing: $0).lowercased() == args[1].lowercased() })
            else { usage() }
            try driver.setLighting(.init(mode: mode, brightness: level(2, 4), speed: level(3, 2)))
            print("Keyboard effect set to \(mode.displayName).")
        case "caps":
            print("Colour map size: \(try driver.colorMapSize()) LED indexes")
        case "direct":
            // Live colour test: one colour on every key, or "walk" lights one column at a time.
            let size = try driver.colorMapSize()
            let columns = size / EvisionProtocol.rowsPerColumn
            /// Shows `colors` for `seconds`, re-sending so the keyboard stays in live mode.
            func hold(_ colors: [KursorCore.RGBColor], _ seconds: Double) throws {
                let end = Date().addingTimeInterval(seconds)
                while Date() < end {
                    try driver.showDirect(colors, mapSize: size)
                    Thread.sleep(forTimeInterval: 0.15)
                }
            }
            let off = KursorCore.RGBColor(red: 0, green: 0, blue: 0)
            if args.count >= 2, args[1] == "walk" {
                for column in 0..<columns {
                    var colors = [KursorCore.RGBColor](repeating: off, count: size)
                    for row in 0..<EvisionProtocol.keyRows {
                        colors[EvisionProtocol.ledIndex(column: column, row: row)] = .init(red: 0, green: 200, blue: 255)
                    }
                    print("column \(column)")
                    try hold(colors, 1.5)
                }
            } else if args.count >= 2, args[1] == "rows" {
                // Bottom row first, one row at a time, each in its own colour.
                let palette: [KursorCore.RGBColor] = [.init(red: 255, green: 0, blue: 0), .init(red: 255, green: 140, blue: 0),
                                                      .init(red: 255, green: 230, blue: 0), .init(red: 0, green: 220, blue: 0),
                                                      .init(red: 0, green: 120, blue: 255), .init(red: 170, green: 0, blue: 255)]
                for row in (0..<EvisionProtocol.keyRows).reversed() {
                    var colors = [KursorCore.RGBColor](repeating: off, count: size)
                    for column in 0..<columns {
                        colors[EvisionProtocol.ledIndex(column: column, row: row)] = palette[row]
                    }
                    print("row \(row)")
                    try hold(colors, 2)
                }
            } else {
                let color = args.count >= 2 ? KursorCore.RGBColor(hex: args[1]) ?? .red : .red
                let start = Date()
                try driver.showDirect([KursorCore.RGBColor](repeating: color, count: size), mapSize: size)
                print("Sent \(size) LEDs in \(Int(Date().timeIntervalSince(start) * 1000)) ms; holding 3 s")
                for _ in 0..<15 { Thread.sleep(forTimeInterval: 0.2); try driver.keepDirectAlive() }
            }
            try driver.endDirect()
            print("Live mode ended; the keyboard is back on its own effect.")
        case "off":
            try driver.setLighting(.init(mode: .off, brightness: 0))
            print("Keyboard lights off.")
        default:
            usage()
        }
    } catch {
        fail("\(error)")
    }
}

/// Listens to the Mac's sound output, prints a level meter and drives the G502's lights.
func sound(_ args: [String]) {
    let style = args.first.flatMap(SoundStyle.init(rawValue:)) ?? .spectrum
    let seconds = args.count >= 2 ? Double(args[1]) ?? 20 : 20
    let mouse: G502Driver?
    do { mouse = try G502Driver.connect() } catch { mouse = nil; print("Mouse not opened: \(error)") }
    do { try mouse?.prepareLiveLighting() } catch { print("Mouse lights not ready: \(error)") }
    var keyboard: EvoFoxRoninDriver?
    var visualizer: KeyboardVisualizer?
    do {
        keyboard = try EvoFoxRoninDriver.connect()
        if let size = try keyboard?.colorMapSize() { visualizer = KeyboardVisualizer(mapSize: size, style: style) }
    } catch { print("Keyboard live mode not ready: \(error)") }

    final class State: @unchecked Sendable {
        var analyser: SoundAnalyser?
        var engine: SoundLightingEngine
        var visualizer: KeyboardVisualizer?
        var frames = 0, beats = 0, busy = false, keyboardBusy = false
        init(_ style: SoundStyle) { engine = SoundLightingEngine(style: style) }
    }
    let state = State(style)
    state.visualizer = visualizer
    let keyboardQueue = DispatchQueue(label: "probe.keyboard")
    let hardware = DispatchQueue(label: "probe.hardware")
    let tap = SystemAudioTap { samples, rate in
        if state.analyser?.sampleRate != rate { state.analyser = SoundAnalyser(sampleRate: rate) }
        guard let levels = state.analyser?.process(samples) else { return }
        state.frames += 1
        if levels.beat { state.beats += 1 }
        let color = state.engine.color(for: levels)
        if state.frames % 12 == 0 {
            func bar(_ v: Float) -> String { String(repeating: "#", count: Int(v * 10)).padding(toLength: 10, withPad: " ", startingAt: 0) }
            print("bass \(bar(levels.bass)) mid \(bar(levels.mid)) treble \(bar(levels.treble)) beats \(state.beats) \(color.hex)")
        }
        if let keyboard, var v = state.visualizer, !state.keyboardBusy {
            let keys = v.frame(levels)
            state.visualizer = v
            state.keyboardBusy = true
            keyboardQueue.async {
                try? keyboard.showDirect(keys, mapSize: v.mapSize)
                state.keyboardBusy = false
            }
        }
        guard let mouse, !state.busy else { return }
        state.busy = true
        hardware.async {
            try? mouse.showLive(color)
            state.busy = false
        }
    }
    do { try tap.start() } catch { fail("Could not listen to system audio: \(error)") }
    print("Listening for \(Int(seconds)) s in \(style.rawValue) style. Play some music.")
    Thread.sleep(forTimeInterval: seconds)
    tap.stop()
    keyboardQueue.sync {}
    try? keyboard?.endDirect()
    print("Done: \(state.frames) frames, \(state.beats) beats.")
}

var arguments = Array(CommandLine.arguments.dropFirst())
guard let command = arguments.first else { usage() }
arguments.removeFirst()

switch command {
case "list": list()
case "descriptors": descriptors(arguments)
case "g502": g502(arguments)
case "keyboard": keyboard(arguments)
case "sound": sound(arguments)
case "lamps": lamps(arguments)
default: usage()
}
