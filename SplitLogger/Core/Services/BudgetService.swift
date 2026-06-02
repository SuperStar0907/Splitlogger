//
//  BudgetService.swift
//  SplitLogger
//

import Foundation
import CoreData

class BudgetService: ObservableObject {
    private let viewContext: NSManagedObjectContext
    @Published var budgets: [Budget] = []
    
    init(viewContext: NSManagedObjectContext) {
        self.viewContext = viewContext
        loadBudgets()
        initializeDefaultBudgets()
    }
    
    private func loadBudgets() {
        let request: NSFetchRequest<Budget> = Budget.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(keyPath: \Budget.category, ascending: true)]
        request.predicate = NSPredicate(format: "isActive == YES")
        
        do {
            budgets = try viewContext.fetch(request)
        } catch {
            print("Error loading budgets: \(error)")
            budgets = []
        }
    }
    
    private func initializeDefaultBudgets() {
        let categories = ["Fast Food", "Groceries", "Healthy", "Drinks", "Transportation", "Shopping", "Entertainment", "Utilities", "Healthcare", "Other"]
        let defaultAmounts: [String: Decimal] = [
            "Fast Food": 3000,
            "Groceries": 5000,
            "Healthy": 2000,
            "Drinks": 1500,
            "Transportation": 3000,
            "Shopping": 4000,
            "Entertainment": 2000,
            "Utilities": 2500,
            "Healthcare": 1500,
            "Other": 2000
        ]
        
        for category in categories {
            if !budgetExists(for: category, period: .monthly) {
                createBudget(category: category, amount: defaultAmounts[category] ?? 2000, period: .monthly)
            }
        }
    }
    
    private func budgetExists(for category: String, period: BudgetPeriod) -> Bool {
        let request: NSFetchRequest<Budget> = Budget.fetchRequest()
        request.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
            NSPredicate(format: "category == %@", category),
            NSPredicate(format: "period == %@", period.rawValue),
            NSPredicate(format: "isActive == YES")
        ])
        request.fetchLimit = 1
        
        do {
            let results = try viewContext.fetch(request)
            return !results.isEmpty
        } catch {
            print("Error checking budget existence: \(error)")
            return false
        }
    }
    
    func createBudget(category: String, amount: Decimal, period: BudgetPeriod) {
        let budget = Budget(context: viewContext)
        budget.id = UUID()
        budget.category = category
        budget.amount = amount as NSDecimalNumber
        budget.period = period.rawValue
        budget.isActive = true
        budget.createdAt = Date()
        budget.updatedAt = Date()
        
        saveContext()
        loadBudgets()
    }
    
    func updateBudget(_ budget: Budget, amount: Decimal) {
        budget.amount = amount as NSDecimalNumber
        budget.updatedAt = Date()
        
        saveContext()
        loadBudgets()
    }
    
    func deleteBudget(_ budget: Budget) {
        budget.isActive = false
        budget.updatedAt = Date()
        
        saveContext()
        loadBudgets()
    }
    
    private func saveContext() {
        if viewContext.hasChanges {
            do {
                try viewContext.save()
            } catch {
                print("Error saving budget: \(error)")
            }
        }
    }
    
    func getBudgetAmount(for category: String, period: BudgetPeriod) -> Decimal {
        let budget = budgets.first { 
            $0.category == category && $0.period == period.rawValue 
        }
        return budget?.amount?.decimalValue ?? 2000
    }
    
    func calculateBudgetStatus(for category: String, period: BudgetPeriod) -> BudgetStatus {
        let expenses = getExpenses(for: category, period: period)
        let totalSpent = expenses.reduce(Decimal.zero) { $0 + ($1.amount?.decimalValue ?? 0) }
        
        let budgetLimit = getBudgetAmount(for: category, period: period)
        let percentageUsed = budgetLimit > 0 ? Double(truncating: (totalSpent / budgetLimit * 100) as NSNumber) : 0
        let remaining = budgetLimit - totalSpent
        
        return BudgetStatus(
            category: category,
            budgetLimit: budgetLimit,
            spent: totalSpent,
            remaining: remaining,
            percentageUsed: percentageUsed,
            isOverBudget: totalSpent > budgetLimit,
            daysLeft: getDaysLeft(in: period)
        )
    }
    
    func getAllBudgetStatuses(for period: BudgetPeriod) -> [BudgetStatus] {
        let categories = ["Fast Food", "Groceries", "Healthy", "Drinks", "Transportation", "Shopping", "Entertainment", "Utilities", "Healthcare", "Other"]
        return categories.map { calculateBudgetStatus(for: $0, period: period) }
    }
    
    private func getExpenses(for category: String, period: BudgetPeriod) -> [Expense] {
        let request: NSFetchRequest<Expense> = Expense.fetchRequest()
        let calendar = Calendar.current
        let now = Date()
        
        let startDate: Date
        switch period {
        case .monthly:
            startDate = calendar.dateInterval(of: .month, for: now)?.start ?? now
        case .weekly:
            startDate = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now
        case .yearly:
            startDate = calendar.dateInterval(of: .year, for: now)?.start ?? now
        }
        
        request.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
            NSPredicate(format: "isPersonal == YES"),
            NSPredicate(format: "category.name == %@", category),
            NSPredicate(format: "createdAt >= %@", startDate as NSDate)
        ])
        
        do {
            return try viewContext.fetch(request)
        } catch {
            print("Error fetching expenses for budget: \(error)")
            return []
        }
    }
    
    private func getDaysLeft(in period: BudgetPeriod) -> Int {
        let calendar = Calendar.current
        let now = Date()
        
        let endDate: Date
        switch period {
        case .monthly:
            endDate = calendar.dateInterval(of: .month, for: now)?.end ?? now
        case .weekly:
            endDate = calendar.dateInterval(of: .weekOfYear, for: now)?.end ?? now
        case .yearly:
            endDate = calendar.dateInterval(of: .year, for: now)?.end ?? now
        }
        
        return calendar.dateComponents([.day], from: now, to: endDate).day ?? 0
    }
}

struct BudgetStatus {
    let category: String
    let budgetLimit: Decimal
    let spent: Decimal
    let remaining: Decimal
    let percentageUsed: Double
    let isOverBudget: Bool
    let daysLeft: Int
    
    var status: BudgetHealthStatus {
        if isOverBudget {
            return .overBudget
        } else if percentageUsed >= 80 {
            return .warning
        } else if percentageUsed >= 60 {
            return .caution
        } else {
            return .healthy
        }
    }
}

enum BudgetPeriod: String, CaseIterable {
    case weekly = "weekly"
    case monthly = "monthly" 
    case yearly = "yearly"
}

enum BudgetHealthStatus {
    case healthy, caution, warning, overBudget
    
    var color: String {
        switch self {
        case .healthy: return "green"
        case .caution: return "yellow"
        case .warning: return "orange"
        case .overBudget: return "red"
        }
    }
    
    var description: String {
        switch self {
        case .healthy: return "On Track"
        case .caution: return "Watch Spending"
        case .warning: return "Near Limit"
        case .overBudget: return "Over Budget"
        }
    }
}