import SwiftUI

struct DesignSystem {

    struct Colors {
        static let background = Color.black
        static let card = Color.white.opacity(0.05)
        static let accent = Color.blue
        static let secondary = Color.gray
    }

    struct Spacing {
        static let small: CGFloat = 8
        static let medium: CGFloat = 16
        static let large: CGFloat = 24
    }

    struct Radius {
        static let card: CGFloat = 16
    }

    struct Typography {
        static let title = Font.system(size: 28, weight: .bold)
        static let subtitle = Font.system(size: 18, weight: .medium)
        static let body = Font.system(size: 16)
        static let caption = Font.system(size: 12)
    }
}
