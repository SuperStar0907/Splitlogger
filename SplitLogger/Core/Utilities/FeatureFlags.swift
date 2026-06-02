//
//  FeatureFlags.swift
//  SplitLogger
//

import Foundation

class FeatureFlags: ObservableObject {
    static let shared = FeatureFlags()
    
    @Published var enableGroupExpenses: Bool {
        didSet {
            UserDefaults.standard.set(enableGroupExpenses, forKey: "EnableGroupExpenses")
        }
    }
    
    @Published var enableAdvancedAnalytics: Bool {
        didSet {
            UserDefaults.standard.set(enableAdvancedAnalytics, forKey: "EnableAdvancedAnalytics")
        }
    }
    
    @Published var enableExportFeatures: Bool {
        didSet {
            UserDefaults.standard.set(enableExportFeatures, forKey: "EnableExportFeatures")
        }
    }
    
    @Published var enableBudgetTracking: Bool {
        didSet {
            UserDefaults.standard.set(enableBudgetTracking, forKey: "EnableBudgetTracking")
        }
    }
    
    @Published var enableReceiptScanning: Bool {
        didSet {
            UserDefaults.standard.set(enableReceiptScanning, forKey: "EnableReceiptScanning")
        }
    }
    
    private init() {
        // Default values - Groups disabled by default
        self.enableGroupExpenses = UserDefaults.standard.object(forKey: "EnableGroupExpenses") as? Bool ?? false
        self.enableAdvancedAnalytics = UserDefaults.standard.object(forKey: "EnableAdvancedAnalytics") as? Bool ?? true
        self.enableExportFeatures = UserDefaults.standard.object(forKey: "EnableExportFeatures") as? Bool ?? true
        self.enableBudgetTracking = UserDefaults.standard.object(forKey: "EnableBudgetTracking") as? Bool ?? true
        self.enableReceiptScanning = UserDefaults.standard.object(forKey: "EnableReceiptScanning") as? Bool ?? false
    }
    
    // Computed properties for easy access
    var shouldShowGroupsTab: Bool {
        return enableGroupExpenses
    }
    
    var shouldShowBudgetFeatures: Bool {
        return enableBudgetTracking
    }
    
    var shouldShowExportFeatures: Bool {
        return enableExportFeatures
    }
    
    var shouldShowAdvancedCharts: Bool {
        return enableAdvancedAnalytics
    }
    
    var shouldShowReceiptScanning: Bool {
        return enableReceiptScanning
    }
}