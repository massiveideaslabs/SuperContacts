import SwiftUI

extension Color {
    /// Card/surface background that adapts to light/dark mode
    static let cardBackground = Color(uiColor: UIColor.secondarySystemGroupedBackground)
    
    /// Subtle text for captions and labels
    static let subtleText = Color(uiColor: UIColor.tertiaryLabel)
    
    /// Section header text
    static let sectionHeader = Color(uiColor: UIColor.secondaryLabel)
    
    /// Chip/capsule inactive background
    static let chipBackground = Color(uiColor: UIColor.tertiarySystemFill)
    
    /// Primary surface background
    static let surfaceBackground = Color(uiColor: UIColor.systemGroupedBackground)
}

extension ShapeStyle where Self == Color {
    /// Card/surface background that adapts to light/dark mode
    static var cardBackground: Color { Color.cardBackground }
    
    /// Subtle text for captions and labels
    static var subtleText: Color { Color.subtleText }
    
    /// Chip/capsule inactive background
    static var chipBackground: Color { Color.chipBackground }
}
