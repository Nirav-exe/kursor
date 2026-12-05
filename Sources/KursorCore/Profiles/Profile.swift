import Foundation

public struct RGBColor: Codable, Hashable, Sendable {
    public var red: UInt8
    public var green: UInt8
    public var blue: UInt8

    public init(red: UInt8, green: UInt8, blue: UInt8) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    /// Accepts "#RRGGBB" or "RRGGBB".
    public init?(hex: String) {
        let digits = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard digits.count == 6, let value = UInt32(digits, radix: 16) else { return nil }
        self.init(red: UInt8(value >> 16 & 0xFF), green: UInt8(value >> 8 & 0xFF), blue: UInt8(value & 0xFF))
    }

    public var hex: String { String(format: "#%02X%02X%02X", red, green, blue) }

    public static let white = RGBColor(red: 255, green: 255, blue: 255)
    public static let cyan = RGBColor(red: 0, green: 200, blue: 255)
    public static let red = RGBColor(red: 255, green: 30, blue: 30)
}

public enum KeyboardLighting: Codable, Hashable, Sendable {
    case off
    case staticColor(RGBColor)
    /// The keyboard's own wave effect. Speed 1 (slow) to 5 (fast).
    case wave(speed: Int)
    /// Kursor listens to the Mac's audio and drives the colours live.
    case soundReactive(SoundStyle)
    /// One of the keyboard's built-in effects, by index.
    case onboardEffect(index: Int)
}

public enum SoundStyle: String, Codable, CaseIterable, Sendable {
    case pulse      // whole keyboard brightens with loudness
    case spectrum   // bass on the left, treble on the right
    case ripple     // beats send waves across the keys
}

public struct KeyboardSettings: Codable, Hashable, Sendable {
    public var lighting: KeyboardLighting
    /// 0.0 to 1.0
    public var brightness: Double

    public init(lighting: KeyboardLighting = .staticColor(.white), brightness: Double = 0.8) {
        self.lighting = lighting
        self.brightness = brightness
    }
}

public enum MouseLighting: Codable, Hashable, Sendable {
    case off
    case staticColor(RGBColor)
    case breathing(RGBColor)
    case colorCycle
    /// Follow the keyboard's lighting.
    case matchKeyboard
}

public enum ButtonAction: Codable, Hashable, Sendable {
    case `default`
    case disabled
    case keystroke(keyCode: UInt16, modifiers: UInt64)
    case macro(id: UUID)
    case dpiCycle
    case dpiShift(dpi: Int)
}

public struct ButtonBinding: Codable, Hashable, Sendable {
    /// Logitech control ID (from HID++ 0x1B04) or a mouse button number.
    public var button: Int
    public var action: ButtonAction

    public init(button: Int, action: ButtonAction) {
        self.button = button
        self.action = action
    }
}

public struct MacroStep: Codable, Hashable, Sendable {
    public enum Kind: String, Codable, Sendable { case keyDown, keyUp, mouseDown, mouseUp, delay }
    public var kind: Kind
    /// Key code or mouse button number; delay in milliseconds for `.delay`.
    public var value: Int

    public init(kind: Kind, value: Int) {
        self.kind = kind
        self.value = value
    }
}

public struct Macro: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var steps: [MacroStep]

    public init(id: UUID = UUID(), name: String, steps: [MacroStep] = []) {
        self.id = id
        self.name = name
        self.steps = steps
    }
}

public struct MouseSettings: Codable, Hashable, Sendable {
    public var dpiLevels: [Int]
    public var activeDPIIndex: Int
    public var lighting: MouseLighting
    public var buttons: [ButtonBinding]

    public init(dpiLevels: [Int] = [800, 1600, 3200], activeDPIIndex: Int = 1,
                lighting: MouseLighting = .matchKeyboard, buttons: [ButtonBinding] = []) {
        self.dpiLevels = dpiLevels
        self.activeDPIIndex = activeDPIIndex
        self.lighting = lighting
        self.buttons = buttons
    }

    public var activeDPI: Int? {
        dpiLevels.indices.contains(activeDPIIndex) ? dpiLevels[activeDPIIndex] : nil
    }
}

/// One profile switches both devices at once.
public struct Profile: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    /// SF Symbol name shown in the menu bar.
    public var symbol: String
    public var keyboard: KeyboardSettings
    public var mouse: MouseSettings
    public var macros: [Macro]
    /// Switch to this profile when one of these apps comes to the front.
    public var autoActivateBundleIDs: [String]

    public init(id: UUID = UUID(), name: String, symbol: String = "circle",
                keyboard: KeyboardSettings = KeyboardSettings(), mouse: MouseSettings = MouseSettings(),
                macros: [Macro] = [], autoActivateBundleIDs: [String] = []) {
        self.id = id
        self.name = name
        self.symbol = symbol
        self.keyboard = keyboard
        self.mouse = mouse
        self.macros = macros
        self.autoActivateBundleIDs = autoActivateBundleIDs
    }

    public static let defaults: [Profile] = [
        Profile(name: "Coding", symbol: "chevron.left.forwardslash.chevron.right",
                keyboard: KeyboardSettings(lighting: .staticColor(.cyan), brightness: 0.6),
                mouse: MouseSettings(dpiLevels: [800, 1200, 1600], activeDPIIndex: 1),
                autoActivateBundleIDs: ["com.apple.dt.Xcode", "com.microsoft.VSCode"]),
        Profile(name: "Gaming", symbol: "gamecontroller",
                keyboard: KeyboardSettings(lighting: .wave(speed: 3), brightness: 1.0),
                mouse: MouseSettings(dpiLevels: [400, 800, 1600, 3200], activeDPIIndex: 1)),
        Profile(name: "Music", symbol: "music.note",
                keyboard: KeyboardSettings(lighting: .soundReactive(.spectrum), brightness: 1.0),
                mouse: MouseSettings(dpiLevels: [1600], activeDPIIndex: 0)),
    ]
}
