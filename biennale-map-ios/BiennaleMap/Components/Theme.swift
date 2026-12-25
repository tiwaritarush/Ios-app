import SwiftUI
import UIKit

// Warm paper, ink, and one ember accent, shared with Dayloop. Glass is only
// for controls that float over the map; content sits on paper.

extension Color {
    /// Page and card background. Light #FAF6EE, dark #171410.
    static let paper = Color.dynamic(light: (0.980, 0.965, 0.933), dark: (0.090, 0.078, 0.063))
    /// Primary text. Light #211D16, dark #F2EBDD.
    static let ink = Color.dynamic(light: (0.129, 0.114, 0.086), dark: (0.949, 0.922, 0.867))
    /// Secondary text, clears 4.5:1 on paper in both modes.
    static let inkSecondary = Color.dynamic(light: (0.431, 0.392, 0.333), dark: (0.663, 0.620, 0.541))
    /// Hairlines and quiet borders.
    static let hairline = Color.dynamic(light: (0.890, 0.851, 0.784), dark: (0.200, 0.173, 0.133))
    /// Raised surface for the detail card.
    static let surface = Color.dynamic(light: (1.000, 0.992, 0.973), dark: (0.125, 0.106, 0.082))
    /// The one accent: selection, primary action, the venue pin. #D94F26.
    static let ember = Color(red: 0.851, green: 0.310, blue: 0.149)
    /// Patina teal, for category pins that need a second hue.
    static let patina = Color(red: 0.180, green: 0.478, blue: 0.451)
    /// Old gold, used sparingly on pins.
    static let oldGold = Color(red: 0.659, green: 0.486, blue: 0.122)

    private static func dynamic(
        light: (red: Double, green: Double, blue: Double),
        dark: (red: Double, green: Double, blue: Double)
    ) -> Color {
        Color(uiColor: UIColor { traitCollection in
            let value = traitCollection.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: value.red, green: value.green, blue: value.blue, alpha: 1)
        })
    }
}

extension Font {
    /// Serif display type for place names; UI text stays in the default sans.
    static func serif(_ style: Font.TextStyle, weight: Font.Weight = .semibold) -> Font {
        Font.system(style, design: .serif).weight(weight)
    }
}

/// Symbol and colour for a place category. Colours match the official
/// venue map exactly (see RESEARCH.md); Institution has no colour there
/// and renders in the same fallback grey. Unknown categories also use it.
enum CategoryStyle {
    static func symbol(for category: String) -> String {
        switch category {
        case "Gallery": return "paintpalette.fill"
        case "Site": return "mappin"
        case "Pavilion": return "flag.fill"
        case "Event": return "star.fill"
        case "Partner": return "diamond.fill"
        case "Entry": return "figure.walk"
        case "Embassy": return "building.columns.fill"
        case "Hospitality": return "fork.knife"
        case "Amenities": return "info.circle.fill"
        case "Museum": return "building.2.fill"
        case "Institution": return "book.fill"
        default:
            let key = category.lowercased()
            if key.contains("entrance") || key.contains("gate") { return "door.left.hand.open" }
            if key.contains("garden") || key.contains("park") { return "leaf.fill" }
            if key.contains("food") || key.contains("cafe") { return "cup.and.saucer.fill" }
            if key.contains("music") || key.contains("stage") { return "music.note" }
            return "mappin"
        }
    }

    static func color(for category: String) -> Color {
        switch category {
        case "Embassy": return Color(red: Double(0x1d) / 255, green: Double(0x4e) / 255, blue: Double(0xd8) / 255)
        case "Partner", "Monument": return Color(red: Double(0xa1) / 255, green: Double(0x62) / 255, blue: Double(0x07) / 255)
        case "Event": return Color(red: Double(0xdc) / 255, green: Double(0x26) / 255, blue: Double(0x26) / 255)
        case "Pavilion": return Color(red: Double(0x7c) / 255, green: Double(0x3a) / 255, blue: Double(0xed) / 255)
        case "Gallery": return Color(red: Double(0x93) / 255, green: Double(0x33) / 255, blue: Double(0xea) / 255)
        case "Hospitality": return Color(red: Double(0xea) / 255, green: Double(0x58) / 255, blue: Double(0x0c) / 255)
        case "Amenities": return Color(red: Double(0x0f) / 255, green: Double(0x76) / 255, blue: Double(0x6e) / 255)
        case "Entry": return Color(red: Double(0x02) / 255, green: Double(0x84) / 255, blue: Double(0xc7) / 255)
        case "Museum": return Color(red: Double(0xb4) / 255, green: Double(0x53) / 255, blue: Double(0x09) / 255)
        case "Site": return Color(red: Double(0x47) / 255, green: Double(0x55) / 255, blue: Double(0x69) / 255)
        default: return Color(red: Double(0x64) / 255, green: Double(0x74) / 255, blue: Double(0x8b) / 255)
        }
    }
}
