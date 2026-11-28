import SwiftUI
import UIKit

/// FoodAR design tokens (CLAUDE.md §4). Owned by worker B.
///
/// The cream card and detail surfaces are intentionally light in both appearances; text on them
/// uses explicit charcoal/secondary colours, never adaptive system colours. Camera overlays use
/// white content on a dark translucent backing (see `cameraOverlayBacking` in Components.swift).
enum FoodARTheme {
    // MARK: Colours

    /// #344B38: primary action, selection, small brand accent.
    static let forest = Color(foodARHex: 0x344B38)
    /// #F6F4EC: dish card and detail surfaces.
    static let cream = Color(foodARHex: 0xF6F4EC)
    /// #C6A786: subtle accent only. Never use it for body text (contrast on cream is about 2:1).
    static let oat = Color(foodARHex: 0xC6A786)
    /// #242824: primary copy on cream.
    static let charcoal = Color(foodARHex: 0x242824)
    /// #62685E: secondary copy on cream (about 5.2:1 on cream).
    static let secondary = Color(foodARHex: 0x62685E)
    /// Overlay icons and text, only on a sufficiently dark backing.
    static let white = Color.white

    /// Dark translucent tint used behind white overlay content on top of the camera feed.
    static let overlayTint = Color.black.opacity(0.5)
    /// Stronger tint used when Reduce Transparency or Increase Contrast is on.
    static let overlayTintOpaque = Color.black.opacity(0.82)

    // MARK: Liquid Glass (iOS 26+)

    /// Liquid Glass styling for the floating control layer over the camera. iOS 18–25 keep the
    /// cream card + dark translucent overlays. Glass is reserved for controls and the floating
    /// dish card; content surfaces (details sheet, menu preview page) stay cream.
    static var usesGlass: Bool {
        if #available(iOS 26, *) { return true }
        return false
    }

    /// Subtle dark tint for overlay glass so white symbols and text stay legible on any table.
    static let overlayGlassTint = Color.black.opacity(0.28)

    /// Brand accent that stays legible in both appearances: Forest on light surfaces,
    /// a light sage derived from Forest on dark glass.
    static let accent = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0xB2 / 255, green: 0xCF / 255, blue: 0xAA / 255, alpha: 1)
            : UIColor(red: 0x34 / 255, green: 0x4B / 255, blue: 0x38 / 255, alpha: 1)
    })

    /// Rating stars: deep amber on light surfaces (≥3:1 on cream), warm gold on dark glass.
    static let ratingGold = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0xF2 / 255, green: 0xC4 / 255, blue: 0x6D / 255, alpha: 1)
            : UIColor(red: 0x9A / 255, green: 0x64 / 255, blue: 0x12 / 255, alpha: 1)
    })

    /// Dish-card text: explicit charcoal/secondary on cream; adaptive system colours on glass.
    static var cardPrimaryText: Color { usesGlass ? .primary : charcoal }
    static var cardSecondaryText: Color { usesGlass ? .secondary : secondary }

    // MARK: Spacing (8 / 12 / 16 / 24)

    enum Spacing {
        static let small: CGFloat = 8
        static let medium: CGFloat = 12
        static let large: CGFloat = 16
        static let extraLarge: CGFloat = 24
    }

    // MARK: Shape and size

    enum Radius {
        /// Dish card and large surfaces.
        static let card: CGFloat = 26
        /// Notices, thumbnails inside surfaces, banners.
        static let inset: CGFloat = 16
    }

    /// Minimum touch target (HIG): 44 × 44 pt.
    static let minTouchTarget: CGFloat = 44
    /// Suggested side margin between the screen edge and the floating dish card (lead applies it).
    static let cardSideMargin: CGFloat = 14

    // MARK: Motion

    /// Standard UI transition (~200 ms). Callers pass `nil` instead when Reduce Motion is on.
    static let transition: Animation = .easeInOut(duration: 0.2)

    /// Returns the standard transition, or `nil` when Reduce Motion is enabled.
    static func transition(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : transition
    }
}

// MARK: - Typography

/// Text roles. Every role scales with Dynamic Type (via `@ScaledMetric` relative to a system text style),
/// so names and prices grow instead of truncating.
enum FoodARTextStyle {
    /// Dish name: 25 pt semibold at the default size (relative to `.title`).
    case title
    /// Price: 22 pt semibold, monospaced digits (relative to `.title2`).
    case price
    /// Description: 15 pt regular (relative to `.subheadline`).
    case body
    /// Category / position metadata: 12 pt semibold, slightly tracked (relative to `.caption`).
    /// Callers apply `.textCase(.uppercase)` where uppercase is wanted.
    case metadata
    /// Small supporting copy such as size wording and hints: 13 pt medium (relative to `.footnote`).
    case caption
    /// Text on camera overlays (restaurant name, status): 15 pt semibold (relative to `.subheadline`).
    case overlay
    /// Button labels: 17 pt semibold (relative to `.headline`).
    case button
    /// Section headings inside sheets: 17 pt semibold (relative to `.headline`).
    case sectionHeading

    fileprivate var baseSize: CGFloat {
        switch self {
        case .title: return 25
        case .price: return 22
        case .body: return 15
        case .metadata: return 12
        case .caption: return 13
        case .overlay: return 15
        case .button: return 17
        case .sectionHeading: return 17
        }
    }

    fileprivate var relativeTo: Font.TextStyle {
        switch self {
        case .title: return .title
        case .price: return .title2
        case .body: return .subheadline
        case .metadata: return .caption
        case .caption: return .footnote
        case .overlay: return .subheadline
        case .button: return .headline
        case .sectionHeading: return .headline
        }
    }

    fileprivate var weight: Font.Weight {
        switch self {
        case .title, .price, .metadata, .overlay, .button, .sectionHeading: return .semibold
        case .caption: return .medium
        case .body: return .regular
        }
    }

    fileprivate var usesMonospacedDigits: Bool {
        switch self {
        case .price, .metadata: return true
        default: return false
        }
    }

    fileprivate var tracking: CGFloat {
        self == .metadata ? 0.6 : 0
    }
}

extension View {
    /// Applies a FoodAR text role that scales with Dynamic Type.
    func foodARFont(_ style: FoodARTextStyle) -> some View {
        modifier(FoodARFontModifier(style: style))
    }
}

private struct FoodARFontModifier: ViewModifier {
    let style: FoodARTextStyle
    @ScaledMetric private var size: CGFloat

    init(style: FoodARTextStyle) {
        self.style = style
        _size = ScaledMetric(wrappedValue: style.baseSize, relativeTo: style.relativeTo)
    }

    func body(content: Content) -> some View {
        let font = Font.system(size: size, weight: style.weight, design: .default)
        return content
            .font(style.usesMonospacedDigits ? font.monospacedDigit() : font)
            .tracking(style.tracking)
    }
}

// MARK: - Colour helper

extension Color {
    /// sRGB colour from a 0xRRGGBB literal. Named to avoid clashing with other helpers.
    init(foodARHex hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}
