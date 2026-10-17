import SwiftUI

enum MIQSpacing {
    // MARK: - Base scale

    /// 4pt — tightest inline spacing
    static let xxs: CGFloat = 4
    /// 8pt — compact spacing
    static let xs:  CGFloat = 8
    /// 12pt — small spacing
    static let sm:  CGFloat = 12
    /// 16pt — standard padding
    static let md:  CGFloat = 16
    /// 24pt — section spacing
    static let lg:  CGFloat = 24
    /// 32pt — large gaps
    static let xl:  CGFloat = 32
    /// 48pt — hero spacing
    static let xxl: CGFloat = 48
    /// 64pt — page-level spacing
    static let xxxl: CGFloat = 64

    // MARK: - Layout tokens

    /// Standard card inner padding — 20pt
    static let cardPadding: CGFloat = 20
    /// Standard horizontal screen margins — 20pt
    static let screenMargin: CGFloat = 20

    // MARK: - Corner radii

    static let radiusSm:   CGFloat = 8
    static let radiusMd:   CGFloat = 12
    static let radiusLg:   CGFloat = 16
    static let radiusXl:   CGFloat = 24
    static let radiusFull: CGFloat = 999

    // MARK: - Sizes

    static let iconSize:      CGFloat = 22
    static let iconSizeLarge: CGFloat = 44
    static let buttonHeight:  CGFloat = 52
    static let rowMinHeight:  CGFloat = 44

    // MARK: - Legacy aliases — keep so existing views compile

    static let cornerRadiusSmall:  CGFloat = 8
    static let cornerRadiusMedium: CGFloat = 12
    static let cornerRadiusCard:   CGFloat = 16
    static let cornerRadiusLarge:  CGFloat = 20
}
