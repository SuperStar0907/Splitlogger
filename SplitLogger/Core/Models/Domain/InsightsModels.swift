//
//  InsightsModels.swift
//  SplitLogger
//

import Foundation

struct CategorySpending: Identifiable {
    let id = UUID()
    let category: String
    let amount: Decimal
    let percentage: Double
    let expenseCount: Int
    
    // Backward compatibility initializer
    init(category: String, amount: Decimal, percentage: Double, expenseCount: Int = 0) {
        self.category = category
        self.amount = amount
        self.percentage = percentage
        self.expenseCount = expenseCount
    }
}

struct MonthlySpending: Identifiable {
    let id = UUID()
    let month: String
    let amount: Decimal
    let date: Date
}

struct DailySpending: Identifiable {
    let id = UUID()
    let date: Date
    let amount: Decimal
    let label: String
}

struct PaymentMethodSpending: Identifiable {
    let id = UUID()
    let paymentMethod: String
    let amount: Decimal
    let percentage: Double
    let expenseCount: Int
    
    // Backward compatibility initializer
    init(paymentMethod: String, amount: Decimal, percentage: Double, expenseCount: Int = 0) {
        self.paymentMethod = paymentMethod
        self.amount = amount
        self.percentage = percentage
        self.expenseCount = expenseCount
    }
}