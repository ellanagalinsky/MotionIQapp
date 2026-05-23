import SwiftUI

enum MIQTypography {
    // MARK: - Tier 1: Title

    /// Large hero text (onboarding, empty states)
    static let largeTitle = DesignSystem.Typography.largeTitle

    /// Screen headers
    static let title = DesignSystem.Typography.title

    // MARK: - Tier 2: Section

    /// Card titles, sub-headers, bold labels
    static let headline = DesignSystem.Typography.headline

    /// Sub-section titles (maps to title tier for backward compat)
    static let title3 = Font.system(size: 20, weight: .semibold, design: .default)

    /// Secondary labels
    static let subheadline = DesignSystem.Typography.subheadline

    // MARK: - Tier 3: Body

    /// Standard body text
    static let body = DesignSystem.Typography.body

    /// Secondary body — descriptions
    static let callout = DesignSystem.Typography.callout

    // MARK: - Tier 4: Caption

    /// Small labels, tags, timestamps
    static let caption = DesignSystem.Typography.caption

    // MARK: - Specialized

    /// Numbers, stats, timers
    static let metric = DesignSystem.Typography.metric

    /// Smaller metrics (sets, reps)
    static let metricSmall = DesignSystem.Typography.metricSmall

    /// Timer display
    static let timer = DesignSystem.Typography.timer
}
