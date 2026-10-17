import SwiftUI

// MARK: - New `miq*` Font Scale

extension Font {

    // MARK: Display — hero numbers, large stats

    static let miqDisplay   = Font.system(size: 48, weight: .black,    design: .default)
    static let miqDisplaySm = Font.system(size: 34, weight: .bold,     design: .default)

    // MARK: Flow screens — one big question per screen, set in rounded type

    static let miqHero    = Font.system(size: 40, weight: .heavy, design: .rounded)
    static let miqTitle   = Font.system(size: 30, weight: .bold,  design: .rounded)
    static let miqEyebrow = Font.system(size: 12, weight: .bold,  design: .default)

    // MARK: Headlines

    static let miqH1 = Font.system(size: 28, weight: .bold,     design: .default)
    static let miqH2 = Font.system(size: 22, weight: .semibold, design: .default)
    static let miqH3 = Font.system(size: 18, weight: .semibold, design: .default)
    static let miqH4 = Font.system(size: 16, weight: .semibold, design: .default)

    // MARK: Body

    static let miqBody       = Font.system(size: 16, weight: .regular, design: .default)
    static let miqBodyMed    = Font.system(size: 16, weight: .medium,  design: .default)
    static let miqBodySm     = Font.system(size: 14, weight: .regular, design: .default)
    static let miqBodySmMed  = Font.system(size: 14, weight: .medium,  design: .default)

    // MARK: Label / Caption

    static let miqLabel   = Font.system(size: 12, weight: .medium,  design: .default)
    static let miqCaption = Font.system(size: 11, weight: .regular, design: .default)

    // MARK: Monospaced — weights, reps, numbers

    static let miqMono   = Font.system(size: 16, weight: .semibold, design: .monospaced)
    static let miqMonoLg = Font.system(size: 24, weight: .bold,     design: .monospaced)
    static let miqMonoSm = Font.system(size: 13, weight: .medium,   design: .monospaced)
}

// MARK: - Legacy MIQTypography namespace (kept so existing views compile)

enum MIQTypography {
    // Tier 1: Title
    static let largeTitle  = Font.miqDisplaySm
    static let title       = Font.miqH1

    // Tier 2: Section
    static let headline    = Font.miqH4
    static let title3      = Font.miqH3
    static let subheadline = Font.miqBodySmMed

    // Tier 3: Body
    static let body        = Font.miqBody
    static let callout     = Font.miqBodySm

    // Tier 4: Caption
    static let caption     = Font.miqCaption

    // Specialized
    static let metric      = Font.miqMonoLg
    static let metricSmall = Font.miqMono
    static let timer       = Font.miqDisplaySm
}
