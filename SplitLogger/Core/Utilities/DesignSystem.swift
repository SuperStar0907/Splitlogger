//
//  DesignSystem.swift
//  SplitLogger
//
//  Design system
//

import SwiftUI

// MARK: - Design System
struct DesignSystem {
    
    // MARK: - Colors
    struct Colors {
        // Primary Colors
        static let background = Color(hex: "FEFCF4")        // Warm off-white background
        static let primary = Color(hex: "2D6DC4")           // Professional blue
        static let text = Color(hex: "151515")              // Rich dark gray
        
        // Supporting Colors
        static let textSecondary = Color(hex: "6B7280")     // Muted gray
        static let cardBackground = Color.white             // Pure white for cards
        static let accent = Color(hex: "2D6DC4")            // Same as primary
        static let success = Color(hex: "10B981")           // Success green
        static let warning = Color(hex: "F59E0B")           // Warning amber
        static let error = Color(hex: "EF4444")             // Error red
        
        // Overlay Colors
        static let overlay = Color.black.opacity(0.1)
        static let shadowColor = Color.black.opacity(0.08)
    }
    
    // MARK: - Typography
    struct Typography {
        // Heading Styles
        static let largeTitle = Font.system(size: 34, weight: .bold, design: .default)
        static let title1 = Font.system(size: 28, weight: .bold, design: .default)
        static let title2 = Font.system(size: 22, weight: .semibold, design: .default)
        static let title3 = Font.system(size: 20, weight: .semibold, design: .default)
        
        // Body Styles
        static let headline = Font.system(size: 17, weight: .semibold, design: .default)
        static let body = Font.system(size: 17, weight: .regular, design: .default)
        static let callout = Font.system(size: 16, weight: .regular, design: .default)
        static let subheadline = Font.system(size: 15, weight: .regular, design: .default)
        static let footnote = Font.system(size: 13, weight: .regular, design: .default)
        static let caption = Font.system(size: 12, weight: .regular, design: .default)
        static let caption2 = Font.system(size: 11, weight: .regular, design: .default)
    }
    
    // MARK: - Spacing (8px grid system)
    struct Spacing {
        static let xs: CGFloat = 4      // 0.5 * base
        static let sm: CGFloat = 8      // 1 * base
        static let md: CGFloat = 16     // 2 * base
        static let lg: CGFloat = 24     // 3 * base
        static let xl: CGFloat = 32     // 4 * base
        static let xxl: CGFloat = 48    // 6 * base
        static let xxxl: CGFloat = 64   // 8 * base
    }
    
    // MARK: - Corner Radius
    struct CornerRadius {
        static let sm: CGFloat = 8
        static let md: CGFloat = 12
        static let lg: CGFloat = 16
        static let xl: CGFloat = 20
        static let round: CGFloat = 50  // For circular elements
    }
    
    // MARK: - Shadows
    struct Shadow {
        static let subtle = Shadow(color: Colors.shadowColor, radius: 4, x: 0, y: 2)
        static let medium = Shadow(color: Colors.shadowColor, radius: 8, x: 0, y: 4)
        static let large = Shadow(color: Colors.shadowColor, radius: 16, x: 0, y: 8)
        
        let color: Color
        let radius: CGFloat
        let x: CGFloat
        let y: CGFloat
    }
}

// MARK: - Color Extension for Hex Support
extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (1, 1, 1, 0)
        }

        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue:  Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

// MARK: - View Extensions for Design System
extension View {
    // Apply design system card style
    func cardStyle() -> some View {
        self
            .background(DesignSystem.Colors.cardBackground)
            .cornerRadius(DesignSystem.CornerRadius.md)
            .shadow(
                color: DesignSystem.Shadow.subtle.color,
                radius: DesignSystem.Shadow.subtle.radius,
                x: DesignSystem.Shadow.subtle.x,
                y: DesignSystem.Shadow.subtle.y
            )
    }
    
    // Apply primary button style
    func primaryButtonStyle() -> some View {
        self
            .font(DesignSystem.Typography.headline)
            .foregroundColor(.white)
            .padding(.horizontal, DesignSystem.Spacing.lg)
            .padding(.vertical, DesignSystem.Spacing.md)
            .background(DesignSystem.Colors.primary)
            .cornerRadius(DesignSystem.CornerRadius.md)
    }
    
    // Apply secondary button style
    func secondaryButtonStyle() -> some View {
        self
            .font(DesignSystem.Typography.headline)
            .foregroundColor(DesignSystem.Colors.primary)
            .padding(.horizontal, DesignSystem.Spacing.lg)
            .padding(.vertical, DesignSystem.Spacing.md)
            .background(DesignSystem.Colors.cardBackground)
            .overlay(
                RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.md)
                    .stroke(DesignSystem.Colors.primary, lineWidth: 1)
            )
    }
}