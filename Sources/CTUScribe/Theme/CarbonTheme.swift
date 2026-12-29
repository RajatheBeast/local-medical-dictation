import AppKit
import SwiftUI

/// IBM Carbon Design System (v11) color tokens, typography, and sharp-edge controls.
enum Carbon {
    // MARK: - Core Brand & Shell Tokens
    static let shellBackground = Color(hex: 0x161616)     // Gray 100
    static let shellBorder = Color(hex: 0x393939)         // Gray 80
    static let shellHover = Color(hex: 0x262626)          // Gray 90
    static let shellActive = Color(hex: 0x393939)         // Gray 80
    static let shellText = Color(hex: 0xF4F4F4)           // Gray 10
    static let shellTextSecondary = Color(hex: 0xC6C6C6)  // Gray 30

    // MARK: - Interactive Brand Tokens
    static let blue60 = Color(hex: 0x0F62FE)              // Primary Interactive
    static let blue70 = Color(hex: 0x0043CE)              // Primary Active
    static let blue20 = Color(hex: 0xD0E2FF)              // Tag Blue Light
    static let blue80 = Color(hex: 0x002D9C)              // Tag Blue Text

    // MARK: - Status Tokens
    static let red60 = Color(hex: 0xDA1E28)               // Danger / Recording
    static let red70 = Color(hex: 0xA2191F)
    static let green50 = Color(hex: 0x24A148)             // Success / Connected
    static let green20 = Color(hex: 0xA7F0BA)
    static let green80 = Color(hex: 0x0E6027)
    static let yellow30 = Color(hex: 0xF1C21B)            // Warning
    static let teal60 = Color(hex: 0x007D79)              // Clinical accent tag
    static let teal20 = Color(hex: 0x9EF0F0)
    static let teal80 = Color(hex: 0x004144)

    // MARK: - Adaptive Surface Tokens (Carbon White/Gray 10 Light <-> Gray 90/100 Dark)
    static func canvas(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x161616) : Color(hex: 0xF4F4F4)
    }

    static func layer01(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x262626) : Color(hex: 0xFFFFFF)
    }

    static func layer02(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x393939) : Color(hex: 0xF4F4F4)
    }

    static func layerHover(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x333333) : Color(hex: 0xE8E8E8)
    }

    static func layerSelected(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x393939) : Color(hex: 0xE0E0E0)
    }

    static func borderSubtle(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x393939) : Color(hex: 0xE0E0E0)
    }

    static func borderStrong(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x6F6F6F) : Color(hex: 0x8D8D8D)
    }

    static func textPrimary(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0xF4F4F4) : Color(hex: 0x161616)
    }

    static func textSecondary(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0xC6C6C6) : Color(hex: 0x525252)
    }

    static func textPlaceholder(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x8D8D8D) : Color(hex: 0xA8A8A8)
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

// MARK: - Carbon Sharp-Edge Button Styles (0px Corner Radius)

enum CarbonButtonKind {
    case primary
    case secondary
    case tertiary
    case ghost
    case danger
    case success
}

struct CarbonButtonStyle: ButtonStyle {
    let kind: CarbonButtonKind
    let compact: Bool
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isEnabled) private var isEnabled

    init(_ kind: CarbonButtonKind, compact: Bool = false) {
        self.kind = kind
        self.compact = compact
    }

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .font(.system(size: compact ? 12 : 13, weight: .medium))
            .foregroundStyle(foregroundColor)
            .padding(.horizontal, compact ? 12 : 16)
            .frame(height: compact ? 32 : 38)
            .background(backgroundColor(pressed: pressed))
            .overlay(
                Rectangle()
                    .strokeBorder(borderColor, lineWidth: kind == .tertiary ? 1 : 0)
            )
            .opacity(isEnabled ? 1.0 : 0.45)
            .contentShape(Rectangle())
    }

    private var foregroundColor: Color {
        switch kind {
        case .primary, .secondary, .danger, .success:
            return .white
        case .tertiary:
            return Carbon.blue60
        case .ghost:
            return Carbon.textPrimary(colorScheme)
        }
    }

    private func backgroundColor(pressed: Bool) -> Color {
        switch kind {
        case .primary:
            return pressed ? Carbon.blue70 : Carbon.blue60
        case .secondary:
            return pressed ? Color(hex: 0x525252) : Color(hex: 0x393939)
        case .danger:
            return pressed ? Carbon.red70 : Carbon.red60
        case .success:
            return pressed ? Carbon.green80 : Carbon.green50
        case .tertiary:
            return pressed ? Carbon.blue60.opacity(0.14) : Color.clear
        case .ghost:
            return pressed ? Carbon.layerHover(colorScheme) : Color.clear
        }
    }

    private var borderColor: Color {
        kind == .tertiary ? Carbon.blue60 : .clear
    }
}

// MARK: - Carbon Tag Badge

struct CarbonTag: View {
    enum Tone {
        case blue, teal, green, red, gray, dark
    }

    let text: String
    let tone: Tone
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(fg)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(bg)
            .clipShape(Capsule())
    }

    private var bg: Color {
        switch tone {
        case .blue: return colorScheme == .dark ? Carbon.blue60.opacity(0.28) : Carbon.blue20
        case .teal: return colorScheme == .dark ? Carbon.teal60.opacity(0.32) : Carbon.teal20
        case .green: return colorScheme == .dark ? Carbon.green50.opacity(0.28) : Carbon.green20
        case .red: return colorScheme == .dark ? Carbon.red60.opacity(0.32) : Color(hex: 0xFFD7D9)
        case .gray: return colorScheme == .dark ? Color(hex: 0x393939) : Color(hex: 0xE0E0E0)
        case .dark: return Color(hex: 0x393939)
        }
    }

    private var fg: Color {
        switch tone {
        case .blue: return colorScheme == .dark ? Color(hex: 0xA6C8FF) : Carbon.blue80
        case .teal: return colorScheme == .dark ? Color(hex: 0x9EF0F0) : Carbon.teal80
        case .green: return colorScheme == .dark ? Color(hex: 0x6FDC8C) : Carbon.green80
        case .red: return colorScheme == .dark ? Color(hex: 0xFFB3B8) : Color(hex: 0x750E13)
        case .gray: return Carbon.textPrimary(colorScheme)
        case .dark: return Carbon.shellText
        }
    }
}

// MARK: - Carbon Eyebrow Label

struct CarbonEyebrow: View {
    let text: String
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 11, weight: .semibold))
            .tracking(0.8)
            .foregroundStyle(Carbon.textSecondary(colorScheme))
    }
}
