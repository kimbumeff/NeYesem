//
//  DesignSystem.swift
//  CoreDesignSystem
//
//  Created by Dev User on 2026-08-03.
//  Copyright © 2026 NeYesem. All rights reserved.
//

import SwiftUI

// MARK: - Design System Module
// This module provides reusable UI components and view modifiers
// for consistent design across the app.

// MARK: - Design System Components

/// Standard button styles for the app
public struct AppButtonStyle: ButtonStyle {
    public enum Variant {
        case primary
        case secondary
        case tertiary
        case destructive
        case ghost
    }

    public let variant: Variant
    public let isLoading: Bool
    public let isDisabled: Bool

    public init(variant: Variant = .primary, isLoading: Bool = false, isDisabled: Bool = false) {
        self.variant = variant
        self.isLoading = isLoading
        self.isDisabled = isDisabled
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(AppFont.headline)
            .foregroundColor(foregroundColor)
            .frame(maxWidth: .infinity)
            .padding(.vertical, AppSpacing.medium)
            .padding(.horizontal, AppSpacing.large)
            .background(backgroundColor)
            .cornerRadius(AppRadius.medium)
            .overlay(
                RoundedRectangle(cornerRadius: AppRadius.medium)
                    .stroke(borderColor, lineWidth: variant == .ghost ? 1 : 0)
            )
            .shadow(color: shadowColor, radius: shadowRadius, x: 0, y: shadowY)
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .opacity(isDisabled || isLoading ? 0.6 : 1.0)
            .animation(.spring(response: 0.2, dampingFraction: 0.7), value: configuration.isPressed)
    }

    private var backgroundColor: Color {
        switch variant {
        case .primary: return isDisabled ? AppColor.primary.opacity(0.3) : AppColor.primary
        case .secondary: return isDisabled ? AppColor.secondary.opacity(0.3) : AppColor.secondary
        case .tertiary: return isDisabled ? AppColor.tertiary.opacity(0.3) : AppColor.tertiary
        case .destructive: return isDisabled ? AppColor.quaternary.opacity(0.3) : AppColor.quaternary
        case .ghost: return isDisabled ? AppColor.background : Color.clear
        }
    }

    private var foregroundColor: Color {
        switch variant {
        case .primary, .secondary, .tertiary, .destructive:
            return .white
        case .ghost:
            return AppColor.primary
        }
    }

    private var borderColor: Color {
        switch variant {
        case .ghost: return AppColor.primary
        default: return Color.clear
        }
    }

    private var shadowColor: Color {
        switch variant {
        case .primary: return AppColor.primary.opacity(0.3)
        case .secondary: return AppColor.secondary.opacity(0.3)
        case .tertiary: return AppColor.tertiary.opacity(0.3)
        case .destructive: return AppColor.quaternary.opacity(0.3)
        case .ghost: return Color.clear
        }
    }

    private var shadowRadius: CGFloat {
        variant == .ghost ? 0 : 4
    }

    private var shadowY: CGFloat {
        variant == .ghost ? 0 : 2
    }
}

/// Card container with consistent styling
public struct AppCard<Content: View>: View {
    let content: Content
    let padding: CGFloat
    let cornerRadius: CGFloat
    let shadow: ShadowValues

    public init(
        padding: CGFloat = AppSpacing.medium,
        cornerRadius: CGFloat = AppRadius.medium,
        shadow: ShadowValues = .medium,
        @ViewBuilder content: () -> Content
    ) {
        self.content = content()
        self.padding = padding
        self.cornerRadius = cornerRadius
        self.shadow = shadow
    }

    public var body: some View {
        content
            .padding(padding)
            .background(Color(.systemBackground))
            .cornerRadius(cornerRadius)
            .shadow(
                color: Color.black.opacity(0.1),
                radius: shadow.radius,
                x: shadow.x,
                y: shadow.y
            )
    }

    public struct ShadowValues {
        let radius: CGFloat
        let x: CGFloat
        let y: CGFloat

        public static let small = ShadowValues(radius: 2, x: 0, y: 1)
        public static let medium = ShadowValues(radius: 4, x: 0, y: 2)
        public static let large = ShadowValues(radius: 8, x: 0, y: 4)
    }
}

/// Standard section header
public struct AppSectionHeader: View {
    let title: String
    let actionTitle: String?
    let action: (() -> Void)?

    public init(title: String, actionTitle: String? = nil, action: (() -> Void)? = nil) {
        self.title = title
        self.actionTitle = actionTitle
        self.action = action
    }

    public var body: some View {
        HStack {
            Text(title)
                .font(AppFont.headline)
                .foregroundColor(AppColor.label)

            Spacer()

            if let actionTitle = actionTitle, let action = action {
                Button(action: action) {
                    Text(actionTitle)
                        .font(AppFont.subheadline)
                        .foregroundColor(AppColor.primary)
                }
            }
        }
        .padding(.horizontal, AppSpacing.medium)
        .padding(.vertical, AppSpacing.small)
    }
}

/// Empty state view
public struct AppEmptyState: View {
    let icon: String
    let title: String
    let message: String
    let actionTitle: String?
    let action: (() -> Void)?

    public init(
        icon: String,
        title: String,
        message: String,
        actionTitle: String? = nil,
        action: (() -> Void)? = nil
    ) {
        self.icon = icon
        self.title = title
        self.message = message
        self.actionTitle = actionTitle
        self.action = action
    }

    public var body: some View {
        VStack(spacing: AppSpacing.large) {
            Image(systemName: icon)
                .font(.system(size: 60))
                .foregroundColor(AppColor.tertiaryLabel)

            VStack(spacing: AppSpacing.small) {
                Text(title)
                    .font(AppFont.title3)
                    .foregroundColor(AppColor.label)
                    .multilineTextAlignment(.center)

                Text(message)
                    .font(AppFont.body)
                    .foregroundColor(AppColor.secondaryLabel)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, AppSpacing.xLarge)

            if let actionTitle = actionTitle, let action = action {
                Button(action: action) {
                    Text(actionTitle)
                        .font(AppFont.headline)
                        .foregroundColor(.white)
                        .padding(.horizontal, AppSpacing.xLarge)
                        .padding(.vertical, AppSpacing.medium)
                        .background(AppColor.primary)
                        .cornerRadius(AppRadius.medium)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, AppSpacing.xxxLarge)
    }
}

/// Loading view with animation
public struct AppLoadingView: View {
    let message: String?

    public init(message: String? = nil) {
        self.message = message
    }

    public var body: some View {
        VStack(spacing: AppSpacing.large) {
            ProgressView()
                .scaleEffect(1.5)
                .progressViewStyle(CircularProgressViewStyle(tint: AppColor.primary))

            if let message = message {
                Text(message)
                    .font(AppFont.body)
                    .foregroundColor(AppColor.secondaryLabel)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppColor.background)
    }
}

/// Error state view
public struct AppErrorView: View {
    let error: Error
    let retryAction: (() -> Void)?

    public init(error: Error, retryAction: (() -> Void)? = nil) {
        self.error = error
        self.retryAction = retryAction
    }

    public var body: some View {
        VStack(spacing: AppSpacing.large) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 60))
                .foregroundColor(AppColor.quaternary)

            VStack(spacing: AppSpacing.small) {
                Text("Bir Hata Oluştu")
                    .font(AppFont.title3)
                    .foregroundColor(AppColor.label)

                Text(error.localizedDescription)
                    .font(AppFont.body)
                    .foregroundColor(AppColor.secondaryLabel)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, AppSpacing.xLarge)

            if let retryAction = retryAction {
                Button(action: retryAction) {
                    Text("Tekrar Dene")
                        .font(AppFont.headline)
                        .foregroundColor(.white)
                        .padding(.horizontal, AppSpacing.xLarge)
                        .padding(.vertical, AppSpacing.medium)
                        .background(AppColor.primary)
                        .cornerRadius(AppRadius.medium)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, AppSpacing.xxxLarge)
    }
}

// MARK: - View Extensions

extension View {
    /// Apply standard screen padding
    public func appScreenPadding() -> some View {
        self.padding(.horizontal, AppSpacing.medium)
    }

    /// Apply standard card corner radius
    public func appCardCornerRadius() -> some View {
        self.cornerRadius(AppRadius.medium)
    }

    /// Apply standard shadow
    public func appShadow() -> some View {
        self.shadow(
            color: Color.black.opacity(0.1),
            radius: 4,
            x: 0,
            y: 2
        )
    }

    /// Hide view conditionally
    @ViewBuilder
    public func hidden(_ shouldHide: Bool) -> some View {
        if shouldHide {
            self.hidden()
        } else {
            self
        }
    }
}

// MARK: - Animation Presets

public struct AppAnimation {
    public static let springFast = Animation.spring(response: 0.3, dampingFraction: 0.7)
    public static let springMedium = Animation.spring(response: 0.5, dampingFraction: 0.7)
    public static let springSlow = Animation.spring(response: 0.7, dampingFraction: 0.7)
    public static let easeInOut = Animation.easeInOut(duration: 0.3)
    public static let easeOut = Animation.easeOut(duration: 0.3)
}

extension Animation {
    public static let appSpringFast = AppAnimation.springFast
    public static let appSpringMedium = AppAnimation.springMedium
    public static let appSpringSlow = AppAnimation.springSlow
    public static let appEaseInOut = AppAnimation.easeInOut
    public static let appEaseOut = AppAnimation.easeOut
}