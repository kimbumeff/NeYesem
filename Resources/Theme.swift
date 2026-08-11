// Importers/Callers: Various views throughout the app
// Affected API: SwiftUI
// Data Schemas: None (defines constants and modifiers)
// User's verbatim instruction: selamlar güzelimm 20 görev yapıyorduk en son nerede kaldık

//
//  Theme.swift
//  NeYesem
//
//  Created by Dev User on 2026-08-02.
//  Copyright © 2026 CompanyName. All rights reserved.
//

import SwiftUI

// MARK: - Colors
struct AppColor {
    static let background = Color("Background")
    static let secondaryBackground = Color("SecondaryBackground")
    static let primary = Color("ButtonBlue")
    static let secondary = Color("ButtonGreen")
    static let tertiary = Color("ButtonOrange")
    static let quaternary = Color("ButtonRed")
    static let label = Color("Label")
    static let secondaryLabel = Color("SecondaryLabel")
    static let tertiaryLabel = Color("TertiaryLabel")
    static let separator = Color("Separator")
}

// MARK: - Typography
struct AppFont {
    static let title1 = Font.system(size: 28, weight: .bold, design: .default)
    static let title2 = Font.system(size: 22, weight: .bold, design: .default)
    static let title3 = Font.system(size: 20, weight: .bold, design: .default)
    static let headline = Font.system(size: 17, weight: .semibold, design: .default)
    static let body = Font.system(size: 17, weight: .regular, design: .default)
    static let callout = Font.system(size: 16, weight: .regular, design: .default)
    static let subheadline = Font.system(size: 15, weight: .regular, design: .default)
    static let footnote = Font.system(size: 13, weight: .regular, design: .default)
    static let caption1 = Font.system(size: 12, weight: .regular, design: .default)
    static let caption2 = Font.system(size: 11, weight: .regular, design: .default)
}

// MARK: - Spacing
struct AppSpacing {
    static let xxxSmall: CGFloat = 2
    static let xxSmall: CGFloat = 4
    static let xSmall: CGFloat = 6
    static let small: CGFloat = 8
    static let medium: CGFloat = 12
    static let large: CGFloat = 16
    static let xLarge: CGFloat = 20
    static let xxLarge: CGFloat = 24
    static let xxxLarge: CGFloat = 32
}

// MARK: - Corner Radius
struct AppRadius {
    static let small: CGFloat = 4
    static let medium: CGFloat = 8
    static let large: CGFloat = 12
    static let extraLarge: CGFloat = 16
}

// MARK: - Shadows
struct AppShadow {
    static let small = Shadow(radius: 2, x: 0, y: 1)
    static let medium = Shadow(radius: 4, x: 0, y: 2)
    static let large = Shadow(radius: 8, x: 0, y: 4)

    struct Shadow {
        let radius: CGFloat
        let x: CGFloat
        let y: CGFloat

        func callAsFunction() -> Shadow {
            Shadow(radius: radius, x: x, y: y)
        }
    }
}

// MARK: - View Modifiers
extension View {
    func appBackground() -> some View {
        self.background(AppColor.background)
    }

    func appSecondaryBackground() -> some View {
        self.background(AppColor.secondaryBackground)
    }

    func appCardBackground() -> some View {
        self.background(Color(.systemBackground))
    }

    func appCornerRadius(_ radius: CGFloat = AppRadius.medium) -> some View {
        self.cornerRadius(radius)
    }

    func appShadow(_ shadow: AppShadow.Shadow = .medium) -> some View {
        let s = shadow()
        return self.shadow(color: Color.black.opacity(0.1), radius: s.radius, x: s.x, y: s.y)
    }

    func appPadding(_ padding: CGFloat = AppSpacing.medium) -> some View {
        self.padding(padding)
    }

    func appHorizontalPadding(_ padding: CGFloat = AppSpacing.medium) -> some View {
        self.padding(.horizontal, padding)
    }

    func appVerticalPadding(_ padding: CGFloat = AppSpacing.medium) -> some View {
        self.padding(.vertical, padding)
    }
}