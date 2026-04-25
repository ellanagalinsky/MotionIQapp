import SwiftUI

enum MIQTypography {
    // MARK: - Display
    
    /// Large hero text (onboarding, empty states)
    static let largeTitle = Font.system(.largeTitle, design: .rounded, weight: .bold)
    
    /// Section titles, screen headers
    static let title = Font.system(.title2, design: .rounded, weight: .semibold)
    
    /// Card titles, sub-headers
    static let title3 = Font.system(.title3, design: .rounded, weight: .semibold)
    
    // MARK: - Content
    
    /// Bold labels, row titles
    static let headline = Font.system(.headline, design: .default, weight: .semibold)
    
    /// Standard body text
    static let body = Font.system(.body, design: .default)
    
    /// Secondary descriptions
    static let callout = Font.system(.callout, design: .default)
    
    /// Smaller supporting text
    static let subheadline = Font.system(.subheadline, design: .default)
    
    /// Small labels, tags, timestamps
    static let caption = Font.system(.caption, design: .default, weight: .medium)
    
    /// Extra small text
    static let caption2 = Font.system(.caption2, design: .default)
    
    // MARK: - Specialized
    
    /// Numbers, stats, timers
    static let metric = Font.system(.title, design: .rounded, weight: .bold).monospacedDigit()
    
    /// Smaller metrics (sets, reps)
    static let metricSmall = Font.system(.title3, design: .rounded, weight: .semibold).monospacedDigit()
    
    /// Timer display
    static let timer = Font.system(size: 48, weight: .light, design: .rounded).monospacedDigit()
}
