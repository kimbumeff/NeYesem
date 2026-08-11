//
//  AnalyticsService.swift
//  CoreAnalytics
//
//  Created by Dev User on 2026-08-03.
//  Copyright © 2026 NeYesem. All rights reserved.
//

import Foundation
import FirebaseAnalytics

// MARK: - Analytics Protocol

public protocol AnalyticsServiceProtocol: Sendable {
    /// Log an event with optional parameters
    func logEvent(_ name: String, parameters: [String: Any]?)

    /// Set a user property
    func setUserProperty(_ value: String?, forName name: String)

    /// Set the user ID
    func setUserID(_ userID: String?)

    /// Log a screen view
    func logScreenView(screenName: String, screenClass: String)

    /// Log a purchase event
    func logPurchase(amount: Double, currency: String, parameters: [String: Any]?)

    /// Log an error event
    func logError(_ error: Error, context: String)
}

// MARK: - Event Names

public struct AnalyticsEvent {
    public static let screenView = "screen_view"
    public static let selectContent = "select_content"
    public static let share = "share"
    public static let signUp = "sign_up"
    public static let login = "login"
    public static let purchase = "purchase"
    public static let addToCart = "add_to_cart"
    public static let beginCheckout = "begin_checkout"
    public static let search = "search"
    public static let tutorialComplete = "tutorial_complete"

    // App-specific events
    public static let itemAddedToInventory = "item_added_to_inventory"
    public static let itemRemovedFromInventory = "item_removed_from_inventory"
    public static let itemScanned = "item_scanned"
    public static let recipeViewed = "recipe_viewed"
    public static let recipeCooked = "recipe_cooked"
    public static let shoppingItemAdded = "shopping_item_added"
    public static let shoppingItemPurchased = "shopping_item_purchased"
    public static let backupCreated = "backup_created"
    public static let backupRestored = "backup_restored"
    public static let aiChefUsed = "ai_chef_used"
    public static let voiceInputUsed = "voice_input_used"
}

public struct AnalyticsParameter {
    public static let itemID = "item_id"
    public static let itemName = "item_name"
    public static let itemCategory = "item_category"
    public static let value = "value"
    public static let currency = "currency"
    public static let method = "method"
    public static let contentType = "content_type"
    public static let itemListID = "item_list_id"
    public static let itemListName = "item_list_name"
    public static let searchTerm = "search_term"
    public static let screenName = "screen_name"
    public static let screenClass = "screen_class"
    public static let success = "success"
    public static let errorDescription = "error_description"
}

// MARK: - Firebase Analytics Implementation

final class FirebaseAnalyticsService: AnalyticsServiceProtocol {
    static let shared = FirebaseAnalyticsService()

    private init() {
        // Firebase Analytics is automatically initialized with FirebaseApp.configure()
    }

    func logEvent(_ name: String, parameters: [String: Any]? = nil) {
        Analytics.logEvent(name, parameters: parameters)
    }

    func setUserProperty(_ value: String?, forName name: String) {
        Analytics.setUserProperty(value, forName: name)
    }

    func setUserID(_ userID: String?) {
        Analytics.setUserID(userID)
    }

    func logScreenView(screenName: String, screenClass: String) {
        Analytics.logEvent(AnalyticsEvent.screenView, parameters: [
            AnalyticsParameter.screenName: screenName,
            AnalyticsParameter.screenClass: screenClass
        ])
    }

    func logPurchase(amount: Double, currency: String, parameters: [String: Any]? = nil) {
        var params = parameters ?? [:]
        params[AnalyticsParameter.value] = amount
        params[AnalyticsParameter.currency] = currency
        Analytics.logEvent(AnalyticsEvent.purchase, parameters: params)
    }

    func logError(_ error: Error, context: String) {
        let params: [String: Any] = [
            AnalyticsParameter.errorDescription: "\(context): \(error.localizedDescription)"
        ]
        Analytics.logEvent("app_error", parameters: params)
    }
}

// MARK: - Analytics Manager (Facade)

@MainActor
public final class AnalyticsManager: ObservableObject {
    public static let shared = AnalyticsManager()

    private let service: AnalyticsServiceProtocol
    private var isEnabled = true

    private init(service: AnalyticsServiceProtocol = FirebaseAnalyticsService.shared) {
        self.service = service
    }

    public func setEnabled(_ enabled: Bool) {
        isEnabled = enabled
        service.setUserProperty(enabled ? "true" : "false", forName: "analytics_enabled")
    }

    public func logEvent(_ event: String, parameters: [String: Any]? = nil) {
        guard isEnabled else { return }
        service.logEvent(event, parameters: parameters)
    }

    public func logScreenView(_ screenName: String, screenClass: String) {
        guard isEnabled else { return }
        service.logScreenView(screenName: screenName, screenClass: screenClass)
    }

    public func trackError(_ error: Error, context: String) {
        service.logError(error, context: context)
    }

    public func setUserID(_ userID: String?) {
        service.setUserID(userID)
    }
}