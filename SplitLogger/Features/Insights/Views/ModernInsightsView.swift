//
//  ModernInsightsView.swift
//  SplitLogger
//

import SwiftUI
import Charts
import CoreData

struct ModernInsightsView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @EnvironmentObject var appEnvironment: AppEnvironment
    @EnvironmentObject var featureFlags: FeatureFlags
    @State private var selectedTimeframe: Timeframe = .thisMonth
    @State private var showingBudgetView = false
    @State private var showingExportView = false
    @State private var showingExpenseSearch = false
    @State private var selectedInsightType: InsightType = .category
    @State private var showingErrorAlert = false
    @State private var errorMessage = ""
    
    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \Expense.createdAt, ascending: false)],
        predicate: NSPredicate(format: "TRUEPREDICATE"),
        animation: .default
    ) private var expenses: FetchedResults<Expense>
    
    enum Timeframe: String, CaseIterable {
        case thisWeek = "This Week"
        case thisMonth = "This Month"
        case last3Months = "Last 3 Months"
        case thisYear = "This Year"
        case allTime = "All Time"
    }
    
    enum InsightType: String, CaseIterable {
        case category = "Category"
        case paymentMethod = "Payment Method"
        case companions = "Companions"
    }
    
    // Companion analytics data structure
    struct CompanionSpending: Identifiable {
        let id = UUID()
        let companion: Companion
        let amount: Decimal
        let percentage: Double
        let expenseCount: Int
    }
    
    var filteredExpenses: [Expense] {
        let calendar = Calendar.current
        let now = Date()
        
        let filterDate: Date
        switch selectedTimeframe {
        case .thisWeek:
            filterDate = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now
        case .thisMonth:
            filterDate = calendar.dateInterval(of: .month, for: now)?.start ?? now
        case .last3Months:
            filterDate = calendar.date(byAdding: .month, value: -3, to: now) ?? now
        case .thisYear:
            filterDate = calendar.dateInterval(of: .year, for: now)?.start ?? now
        case .allTime:
            filterDate = Date.distantPast
        }
        
        return expenses.filter { expense in
            guard let createdAt = expense.createdAt else { return false }
            return createdAt >= filterDate
        }
    }
    
    var categoryData: [CategorySpending] {
        let grouped = Dictionary(grouping: filteredExpenses) { expense in
            expense.category?.name ?? "Uncategorized"
        }
        
        let total = filteredExpenses.reduce(Decimal.zero) { $0 + ($1.amount?.decimalValue ?? 0) }
        
        return grouped.map { (category, expenses) in
            let amount = expenses.reduce(Decimal.zero) { $0 + ($1.amount?.decimalValue ?? 0) }
            let percentage = total > 0 ? Double(truncating: (amount / total * 100) as NSNumber) : 0
            return CategorySpending(category: category, amount: amount, percentage: percentage, expenseCount: expenses.count)
        }.sorted { $0.amount > $1.amount }
    }
    
    var paymentMethodData: [PaymentMethodSpending] {
        let grouped = Dictionary(grouping: filteredExpenses) { expense in
            if let paymentMethod = expense.paymentMethod, !paymentMethod.isEmpty {
                return paymentMethod
            }
            
            switch expense.source?.lowercased() {
            case "sbi": return "Bank Account"
            case "hdfc": return "Credit Card"
            case "au": return "Credit Card"
            case "icici": return "Credit Card"
            case "manual": return "Cash"
            default: return expense.source?.capitalized ?? "Other"
            }
        }

        let total = filteredExpenses.reduce(Decimal.zero) { $0 + ($1.amount?.decimalValue ?? 0) }
        
        return grouped.map { (method, expenses) in
            let amount = expenses.reduce(Decimal.zero) { $0 + ($1.amount?.decimalValue ?? 0) }
            let percentage = total > 0 ? Double(truncating: (amount / total * 100) as NSNumber) : 0
            return PaymentMethodSpending(paymentMethod: method, amount: amount, percentage: percentage, expenseCount: expenses.count)
        }.sorted { $0.amount > $1.amount }
    }
    
    var companionData: [CompanionSpending] {
        // Get all expenses that have companions
        let expensesWithCompanions = filteredExpenses.filter { expense in
            guard let companions = expense.companions, companions.count > 0 else { return false }
            return true
        }
        
        // Create a dictionary to group by companion
        var companionExpenseMap: [Companion: [Expense]] = [:]
        
        for expense in expensesWithCompanions {
            if let companions = expense.companions {
                for companion in companions {
                    if let comp = companion as? Companion {
                        if companionExpenseMap[comp] == nil {
                            companionExpenseMap[comp] = []
                        }
                        companionExpenseMap[comp]?.append(expense)
                    }
                }
            }
        }
        
        let total = expensesWithCompanions.reduce(Decimal.zero) { $0 + ($1.amount?.decimalValue ?? 0) }
        
        return companionExpenseMap.map { (companion, expenses) in
            let totalAmount = expenses.reduce(Decimal.zero) { $0 + ($1.amount?.decimalValue ?? 0) }
            let companionShare = expenses.reduce(Decimal.zero) { total, expense in
                let expenseAmount = expense.amount?.decimalValue ?? 0
                if let companions = expense.companions, companions.count > 0 {
                    // Each person's share = total amount / (number of companions + you)
                    let totalPeople = companions.count + 1
                    return total + (expenseAmount / Decimal(totalPeople))
                }
                return total + expenseAmount
            }
            let percentage = total > 0 ? Double(truncating: (totalAmount / total * 100) as NSNumber) : 0
            return CompanionSpending(companion: companion, amount: companionShare, percentage: percentage, expenseCount: expenses.count)
        }.sorted { $0.amount > $1.amount }
    }
    
    var totalSpending: Decimal {
        filteredExpenses.reduce(Decimal.zero) { $0 + ($1.amount?.decimalValue ?? 0) }
    }
    
    var myTotalShare: Decimal {
        filteredExpenses.reduce(Decimal.zero) { total, expense in
            let expenseAmount = expense.amount?.decimalValue ?? 0
            
            // For personal expenses, you pay the full amount
            if expense.isPersonal {
                return total + expenseAmount
            }
            
            // For companion expenses, calculate your share
            if let companions = expense.companions, companions.count > 0 {
                // Your share = total amount / (number of companions + you)
                let totalPeople = companions.count + 1
                let myShare = expenseAmount / Decimal(totalPeople)
                return total + myShare
            }
            
            // If no companions but not personal, treat as personal expense
            return total + expenseAmount
        }
    }
    
    var averagePerDay: Decimal {
        let calendar = Calendar.current
        let days = calendar.dateComponents([.day], from: getStartDate(), to: Date()).day ?? 1
        return days > 0 ? totalSpending / Decimal(days) : 0
    }
    
    private func getStartDate() -> Date {
        let calendar = Calendar.current
        let now = Date()
        
        switch selectedTimeframe {
        case .thisWeek:
            return calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now
        case .thisMonth:
            return calendar.dateInterval(of: .month, for: now)?.start ?? now
        case .last3Months:
            return calendar.date(byAdding: .month, value: -3, to: now) ?? now
        case .thisYear:
            return calendar.dateInterval(of: .year, for: now)?.start ?? now
        case .allTime:
            return filteredExpenses.first?.createdAt ?? now
        }
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                LazyVStack(spacing: 24) {
                    // Hero Card
                    ModernHeroCard(
                        totalSpending: totalSpending,
                        myTotalShare: myTotalShare,
                        averagePerDay: averagePerDay,
                        timeframe: selectedTimeframe.rawValue,
                        expenseCount: filteredExpenses.count
                    )
                    .padding(.horizontal)
                    
                    // Time Selector
                    ModernTimeSelector(selectedTimeframe: $selectedTimeframe)
                        .padding(.horizontal)
                    
                    // Insight Type Selector
                    InsightTypeSelector(selectedType: $selectedInsightType)
                        .padding(.horizontal)
                    
                    // Chart based on selected insight type
                    if selectedInsightType == .category {
                        EnhancedCategoryInsights(
                            categoryData: categoryData,
                            expenses: filteredExpenses,
                            timeframe: selectedTimeframe.rawValue
                        )
                        .padding(.horizontal)
                    } else if selectedInsightType == .paymentMethod {
                        EnhancedPaymentMethodInsights(
                            paymentMethodData: paymentMethodData,
                            expenses: filteredExpenses,
                            timeframe: selectedTimeframe.rawValue
                        )
                        .padding(.horizontal)
                    } else if selectedInsightType == .companions {
                        SplitwiseInspiredCompanionAnalytics(
                            companionData: companionData,
                            expenses: filteredExpenses,
                            timeframe: selectedTimeframe.rawValue
                        )
                        .padding(.horizontal)
                    }
                    
                    // Monthly Trend Chart
                    ImprovedMonthlyChart(expenses: filteredExpenses)
                        .padding(.horizontal)
                    
                    // Recent Activity
                    ModernRecentActivity(
                        expenses: Array(filteredExpenses.prefix(5)),
                        onViewAll: { showingExpenseSearch = true }
                    )
                        .padding(.horizontal)
                }
                .padding(.vertical)
            }
            .background(LinearGradient(
                colors: [Color(.systemBackground), Color(.systemGray6).opacity(0.3)],
                startPoint: .top,
                endPoint: .bottom
            ))
            .navigationTitle("Insights")
            .navigationBarTitleDisplayMode(.large)
            .refreshable {
                // Refresh logic
            }
            .toolbar {
                if featureFlags.shouldShowBudgetFeatures {
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button("Budget") {
                            showingBudgetView = true
                        }
                        .font(.subheadline)
                        .fontWeight(.medium)
                    }
                }
                
                if featureFlags.shouldShowExportFeatures {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("Export") {
                            showingExportView = true
                        }
                        .font(.subheadline)
                        .fontWeight(.medium)
                    }
                }
            }
            .sheet(isPresented: $showingBudgetView) {
                BudgetTrackingView()
                    .environmentObject(appEnvironment)
                    .environment(\.managedObjectContext, viewContext)
            }
            .sheet(isPresented: $showingExportView) {
                ExportView()
                    .environmentObject(appEnvironment)
                    .environment(\.managedObjectContext, viewContext)
            }
            .sheet(isPresented: $showingExpenseSearch) {
                ExpenseSearchView()
                    .environmentObject(appEnvironment)
                    .environment(\.managedObjectContext, viewContext)
            }
            .alert("Insights Error", isPresented: $showingErrorAlert) {
                Button("OK") { }
            } message: {
                Text(errorMessage)
            }
        }
    }
}

struct ModernHeroCard: View {
    let totalSpending: Decimal
    let myTotalShare: Decimal
    let averagePerDay: Decimal
    let timeframe: String
    let expenseCount: Int
    
    var body: some View {
        VStack(spacing: 20) {
            // Main amounts - showing both total and personal share
            VStack(spacing: 16) {
                // Total Spending
                VStack(spacing: 8) {
                    Text("Total Spent")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                    
                    Text("₹\(String(format: "%.2f", Double(truncating: totalSpending as NSNumber)))")
                        .font(.system(size: 36, weight: .bold, design: .rounded))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Color(red: 0.4, green: 0.8, blue: 0.2), Color(red: 0.2, green: 0.7, blue: 0.4)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                }
                
                // Personal Share
                VStack(spacing: 4) {
                    Text("My Share")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                    
                    Text("₹\(String(format: "%.2f", Double(truncating: myTotalShare as NSNumber)))")
                        .font(.system(size: 24, weight: .semibold, design: .rounded))
                        .foregroundColor(.primary)
                }
                
                Text(timeframe)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.secondary)
            }
            
            // Stats row
            HStack(spacing: 32) {
                StatItem(
                    title: "Daily Avg",
                    value: "₹\(String(format: "%.2f", Double(truncating: averagePerDay as NSNumber)))",
                    icon: "calendar",
                    color: Color(red: 0.4, green: 0.8, blue: 0.2)
                )
                
                StatItem(
                    title: "Expenses",
                    value: "\(expenseCount)",
                    icon: "list.bullet",
                    color: .orange
                )
                
                StatItem(
                    title: "Categories",
                    value: "8",
                    icon: "tag",
                    color: .purple
                )
            }
        }
        .padding(24)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.1), radius: 10, x: 0, y: 5)
        )
    }
}

struct StatItem: View {
    let title: String
    let value: String
    let icon: String
    let color: Color
    
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(color)
            
            Text(value)
                .font(.headline)
                .fontWeight(.bold)
            
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }
}

struct ModernTimeSelector: View {
    @Binding var selectedTimeframe: ModernInsightsView.Timeframe
    
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(ModernInsightsView.Timeframe.allCases, id: \.self) { timeframe in
                    Button(action: { selectedTimeframe = timeframe }) {
                        Text(timeframe.rawValue)
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 20)
                                    .fill(selectedTimeframe == timeframe ? Color.blue : Color(.systemGray6))
                            )
                            .foregroundColor(selectedTimeframe == timeframe ? .white : .primary)
                    }
                    .animation(.easeInOut(duration: 0.2), value: selectedTimeframe)
                }
            }
            .padding(.horizontal)
        }
    }
}

struct ModernCategoryChart: View {
    let categoryData: [CategorySpending]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Spending by Category")
                .font(.title2)
                .fontWeight(.bold)
            
            if categoryData.isEmpty {
                EmptyStateView(
                    title: "No expenses to show",
                    subtitle: "Start logging expenses to see your spending breakdown",
                    icon: "chart.pie"
                )
            } else if #available(iOS 16.0, *) {
                Chart(categoryData.prefix(6)) { item in
                    SectorMark(
                        angle: .value("Amount", item.amount),
                        innerRadius: .ratio(0.5),
                        angularInset: 2
                    )
                    .foregroundStyle(by: .value("Category", item.category))
                    .opacity(0.9)
                }
                .frame(height: 250)
                .chartLegend(position: .bottom, alignment: .leading)
            } else {
                // iOS 15 fallback
                VStack(spacing: 12) {
                    ForEach(categoryData.prefix(5)) { item in
                        ModernCategoryRow(item: item)
                    }
                }
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.08), radius: 8, x: 0, y: 4)
        )
    }
}

struct ModernCategoryRow: View {
    let item: CategorySpending
    
    var body: some View {
        HStack {
            Circle()
                .fill(Color.blue.opacity(0.8))
                .frame(width: 12, height: 12)
            
            Text(item.category)
                .font(.subheadline)
                .fontWeight(.medium)
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 2) {
                Text("₹\(item.amount.description)")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                
                Text("\(item.percentage, specifier: "%.1f")%")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }
}

struct ModernTrendChart: View {
    let expenses: [Expense]
    
    var dailyData: [DailySpending] {
        let calendar = Calendar.current
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        
        let grouped = Dictionary(grouping: expenses) { expense in
            guard let date = expense.createdAt else { return Date() }
            return calendar.startOfDay(for: date)
        }
        
        return grouped.map { (date, expenses) in
            let amount = expenses.reduce(Decimal.zero) { $0 + ($1.amount?.decimalValue ?? 0) }
            return DailySpending(date: date, amount: amount, label: formatter.string(from: date))
        }.sorted { $0.date < $1.date }
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Spending Trend")
                .font(.title2)
                .fontWeight(.bold)
            
            if #available(iOS 16.0, *) {
                Chart(dailyData) { item in
                    LineMark(
                        x: .value("Date", item.date),
                        y: .value("Amount", item.amount)
                    )
                    .foregroundStyle(
                        LinearGradient(
                            colors: [.blue, .purple],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))
                    
                    AreaMark(
                        x: .value("Date", item.date),
                        y: .value("Amount", item.amount)
                    )
                    .foregroundStyle(
                        LinearGradient(
                            colors: [.blue.opacity(0.3), .purple.opacity(0.1)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                }
                .frame(height: 200)
                .chartXAxis(.hidden)
                .chartYAxis(.hidden)
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.08), radius: 8, x: 0, y: 4)
        )
    }
}

struct ModernStatsGrid: View {
    let categoryData: [CategorySpending]
    let expenses: [Expense]
    
    var topCategory: String {
        categoryData.first?.category ?? "None"
    }
    
    var avgExpense: Decimal {
        guard !expenses.isEmpty else { return 0 }
        let total = expenses.reduce(Decimal.zero) { $0 + ($1.amount?.decimalValue ?? 0) }
        return total / Decimal(expenses.count)
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Quick Stats")
                .font(.title2)
                .fontWeight(.bold)
            
            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: 16) {
                QuickStatCard(
                    title: "Top Category",
                    value: topCategory,
                    icon: "star.fill",
                    color: .yellow
                )
                
                QuickStatCard(
                    title: "Avg Expense",
                    value: "₹\(avgExpense.description)",
                    icon: "chart.bar.fill",
                    color: .blue
                )
                
                QuickStatCard(
                    title: "This Week",
                    value: "\(expenses.filter { isThisWeek($0.createdAt) }.count)",
                    icon: "calendar.badge.plus",
                    color: .green
                )
                
                QuickStatCard(
                    title: "Merchants",
                    value: "\(Set(expenses.compactMap { $0.merchant }).count)",
                    icon: "building.2.fill",
                    color: .purple
                )
            }
        }
    }
    
    private func isThisWeek(_ date: Date?) -> Bool {
        guard let date = date else { return false }
        let calendar = Calendar.current
        return calendar.isDate(date, equalTo: Date(), toGranularity: .weekOfYear)
    }
}

struct QuickStatCard: View {
    let title: String
    let value: String
    let icon: String
    let color: Color
    
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(color)
            
            Text(value)
                .font(.headline)
                .fontWeight(.bold)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(.systemGray6).opacity(0.5))
        )
    }
}

struct ModernRecentActivity: View {
    let expenses: [Expense]
    let onViewAll: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Recent Activity")
                    .font(.title2)
                    .fontWeight(.bold)
                
                Spacer()
                
                Button("View All") {
                    onViewAll()
                }
                .font(.subheadline)
                .foregroundColor(.blue)
            }
            
            if expenses.isEmpty {
                EmptyStateView(
                    title: "No recent activity",
                    subtitle: "Your recent expenses will appear here",
                    icon: "clock"
                )
            } else {
                VStack(spacing: 12) {
                    ForEach(expenses, id: \.objectID) { expense in
                        ModernActivityRow(expense: expense)
                    }
                }
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.08), radius: 8, x: 0, y: 4)
        )
    }
}

struct ModernActivityRow: View {
    let expense: Expense
    
    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(Color.blue.opacity(0.2))
                .frame(width: 40, height: 40)
                .overlay(
                    Text(String(expense.merchant?.prefix(1) ?? "E"))
                        .font(.headline)
                        .fontWeight(.bold)
                        .foregroundColor(.blue)
                )
            
            VStack(alignment: .leading, spacing: 4) {
                Text(expense.merchant ?? "Unknown Merchant")
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                HStack {
                    Text(expense.category?.name ?? "Uncategorized")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    if let date = expense.createdAt {
                        Text("• \(date.formatted(.relative(presentation: .named)))")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
            
            Spacer()
            
            Text("₹\(expense.amount?.description ?? "0")")
                .font(.subheadline)
                .fontWeight(.semibold)
        }
        .padding(.vertical, 4)
    }
}

struct EmptyStateView: View {
    let title: String
    let subtitle: String
    let icon: String
    
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: icon)
                .font(.system(size: 48))
                .foregroundColor(.secondary)
            
            VStack(spacing: 8) {
                Text(title)
                    .font(.headline)
                    .fontWeight(.medium)
                
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: 150)
    }
}

// MARK: - New Activity Screen Components

struct ModernMonthlyChart: View {
    let expenses: [Expense]
    
    var monthlyData: [MonthlySpending] {
        let calendar = Calendar.current
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM"
        
        let grouped = Dictionary(grouping: expenses) { expense in
            guard let date = expense.createdAt else { return Date() }
            return calendar.dateInterval(of: .month, for: date)?.start ?? date
        }
        
        return grouped.map { (date, expenses) in
            let amount = expenses.reduce(Decimal.zero) { $0 + ($1.amount?.decimalValue ?? 0) }
            return MonthlySpending(month: formatter.string(from: date), amount: amount, date: date)
        }.sorted { $0.date < $1.date }.suffix(6)
    }
    
    var body: some View {
        VStack(spacing: 0) {
            if #available(iOS 16.0, *), !monthlyData.isEmpty {
                Chart(monthlyData) { item in
                    BarMark(
                        x: .value("Month", item.month),
                        y: .value("Amount", item.amount)
                    )
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Color(red: 0.4, green: 0.8, blue: 0.2), Color(red: 0.2, green: 0.7, blue: 0.4)],
                            startPoint: .bottom,
                            endPoint: .top
                        )
                    )
                    .cornerRadius(6)
                }
                .frame(height: 150)
                .chartXAxis {
                    AxisMarks(values: .automatic) { value in
                        AxisValueLabel()
                            .foregroundStyle(.secondary)
                    }
                }
                .chartYAxis(.hidden)
                .padding(.horizontal)
                .background(
                    RoundedRectangle(cornerRadius: 20)
                        .fill(Color(.systemGray6).opacity(0.8))
                        .padding(.horizontal, -20)
                        .padding(.vertical, -20)
                )
            }
        }
    }
}

struct IncomeExpenseCards: View {
    let expenses: [Expense]
    
    var totalExpenses: Decimal {
        expenses.reduce(Decimal.zero) { $0 + ($1.amount?.decimalValue ?? 0) }
    }
    
    // For demo purposes, showing mock income
    var totalIncome: Decimal {
        totalExpenses * 2 // Mock income as double expenses
    }
    
    var body: some View {
        HStack(spacing: 16) {
            IncomeExpenseCard(
                title: "Income",
                amount: totalIncome,
                icon: "arrow.up",
                color: Color(red: 1.0, green: 0.8, blue: 0.0),
                isIncome: true
            )
            
            IncomeExpenseCard(
                title: "Expense",
                amount: totalExpenses,
                icon: "arrow.down",
                color: Color(red: 0.4, green: 0.8, blue: 0.2),
                isIncome: false
            )
        }
    }
}

struct IncomeExpenseCard: View {
    let title: String
    let amount: Decimal
    let icon: String
    let color: Color
    let isIncome: Bool
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundColor(color)
                
                Spacer()
                
                Image(systemName: "arrow.up.right")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                
                Text("₹\(String(format: "%.0f", Double(truncating: amount as NSNumber)))")
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(.primary)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(color.opacity(0.1))
        )
    }
}

struct ModernCategoryCards: View {
    let categoryData: [CategorySpending]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Categories")
                    .font(.title2)
                    .fontWeight(.bold)
                
                Spacer()
                
                Menu {
                    Button("Expense") { }
                    Button("Income") { }
                } label: {
                    HStack(spacing: 4) {
                        Text("Expense")
                            .font(.subheadline)
                        Image(systemName: "chevron.down")
                            .font(.caption)
                    }
                    .foregroundColor(.secondary)
                }
            }
            
            if categoryData.isEmpty {
                EmptyStateView(
                    title: "No categories to show",
                    subtitle: "Start logging expenses to see category breakdown",
                    icon: "tag"
                )
            } else {
                LazyVGrid(columns: [
                    GridItem(.flexible()),
                    GridItem(.flexible()),
                    GridItem(.flexible())
                ], spacing: 16) {
                    ForEach(categoryData.prefix(6)) { category in
                        CategoryCard(category: category)
                    }
                }
            }
        }
    }
}

struct CategoryCard: View {
    let category: CategorySpending
    
    var categoryColor: Color {
        let colors: [Color] = [
            Color(red: 0.4, green: 0.8, blue: 0.2),
            Color(red: 0.2, green: 0.7, blue: 0.4),
            Color(red: 0.1, green: 0.6, blue: 0.5),
            .orange,
            .purple,
            .pink
        ]
        let index = abs(category.category.hashValue) % colors.count
        return colors[index]
    }
    
    var categoryIcon: String {
        switch category.category {
        case "Fast Food": return "fork.knife"
        case "Groceries": return "cart.fill"
        case "Healthy": return "leaf.fill"
        case "Drinks": return "cup.and.saucer.fill"
        case "Transportation": return "car.fill"
        case "Shopping": return "bag.fill"
        case "Entertainment": return "tv.fill"
        case "Utilities": return "bolt.fill"
        case "Healthcare": return "cross.fill"
        default: return "tag.fill"
        }
    }
    
    var body: some View {
        VStack(spacing: 12) {
            Circle()
                .fill(categoryColor.opacity(0.2))
                .frame(width: 48, height: 48)
                .overlay(
                    Image(systemName: categoryIcon)
                        .font(.title3)
                        .foregroundColor(categoryColor)
                )
            
            VStack(spacing: 4) {
                Text(category.category.count > 12 ? String(category.category.prefix(10)) + "..." : category.category)
                    .font(.caption)
                    .fontWeight(.medium)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                
                Text("₹\(String(format: "%.0f", Double(truncating: category.amount as NSNumber)))")
                    .font(.subheadline)
                    .fontWeight(.bold)
                    .foregroundColor(.primary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 2)
        )
    }
}

struct ModernPaymentMethodCards: View {
    let expenses: [Expense]
    
    var paymentMethodData: [PaymentMethodSpending] {
        let grouped = Dictionary(grouping: expenses) { expense in
            // Use the paymentMethod field directly, fallback to source mapping if needed
            if let paymentMethod = expense.paymentMethod, !paymentMethod.isEmpty {
                return paymentMethod
            }
            
            // Fallback: Map source to payment method names for existing data
            switch expense.source?.lowercased() {
            case "sbi": return "Bank Account"
            case "hdfc": return "Credit Card"
            case "au": return "Credit Card"
            case "icici": return "Credit Card"
            case "manual": return "Cash"
            default: return expense.source?.capitalized ?? "Other"
            }
        }
        
        let total = expenses.reduce(Decimal.zero) { $0 + ($1.amount?.decimalValue ?? 0) }
        
        return grouped.map { (method, expenses) in
            let amount = expenses.reduce(Decimal.zero) { $0 + ($1.amount?.decimalValue ?? 0) }
            let percentage = total > 0 ? Double(truncating: (amount / total * 100) as NSNumber) : 0
            return PaymentMethodSpending(paymentMethod: method, amount: amount, percentage: percentage)
        }.sorted { $0.amount > $1.amount }
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Payment Methods")
                    .font(.title2)
                    .fontWeight(.bold)
                
                Spacer()
                
                Text("How You Paid")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            
            if paymentMethodData.isEmpty {
                EmptyStateView(
                    title: "No payment methods to show",
                    subtitle: "Your payment method breakdown will appear here",
                    icon: "creditcard"
                )
            } else {
                LazyVGrid(columns: [
                    GridItem(.flexible()),
                    GridItem(.flexible())
                ], spacing: 16) {
                    ForEach(paymentMethodData.prefix(6)) { method in
                        PaymentMethodCard(method: method)
                    }
                }
            }
        }
    }
}

struct PaymentMethodCard: View {
    let method: PaymentMethodSpending
    
    var methodColor: Color {
        switch method.paymentMethod {
        case "Bank Account": return Color(red: 0.2, green: 0.4, blue: 0.8)
        case "Credit Card": return Color(red: 0.8, green: 0.2, blue: 0.2)
        case "Cash": return Color(red: 0.2, green: 0.7, blue: 0.2)
        default: return Color.gray
        }
    }

    var methodIcon: String {
        switch method.paymentMethod {
        case "Bank Account": return "building.columns.fill"
        case "Credit Card": return "creditcard.fill"
        case "Cash": return "banknote.fill"
        default: return "creditcard"
        }
    }

    var body: some View {
        VStack(spacing: 12) {
            Circle()
                .fill(methodColor.opacity(0.2))
                .frame(width: 48, height: 48)
                .overlay(
                    Image(systemName: methodIcon)
                        .font(.title3)
                        .foregroundColor(methodColor)
                )
            
            VStack(spacing: 4) {
                Text(method.paymentMethod.count > 15 ? String(method.paymentMethod.prefix(12)) + "..." : method.paymentMethod)
                    .font(.caption)
                    .fontWeight(.medium)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                
                Text("₹\(String(format: "%.0f", Double(truncating: method.amount as NSNumber)))")
                    .font(.subheadline)
                    .fontWeight(.bold)
                    .foregroundColor(.primary)
                
                Text("\(method.percentage, specifier: "%.1f")%")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 2)
        )
    }
}

// MARK: - New Enhanced Insight Components

struct InsightTypeSelector: View {
    @Binding var selectedType: ModernInsightsView.InsightType
    
    var body: some View {
        HStack(spacing: 16) {
            ForEach(ModernInsightsView.InsightType.allCases, id: \.self) { type in
                Button(action: { selectedType = type }) {
                    VStack(spacing: 8) {
                        Image(systemName: type == .category ? "tag.fill" : "creditcard.fill")
                            .font(.title2)
                            .foregroundColor(selectedType == type ? .white : Color(red: 0.4, green: 0.8, blue: 0.2))
                        
                        Text(type.rawValue)
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(selectedType == type ? .white : .primary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(
                        RoundedRectangle(cornerRadius: 16)
                            .fill(selectedType == type ? Color(red: 0.4, green: 0.8, blue: 0.2) : Color(.systemGray6))
                    )
                }
                .animation(.easeInOut(duration: 0.2), value: selectedType)
            }
        }
    }
}

struct EnhancedCategoryInsights: View {
    let categoryData: [CategorySpending]
    let expenses: [Expense]
    let timeframe: String
    
    // Consistent color mapping function for both chart and legend
    func getConsistentCategoryColor(for category: String) -> Color {
        let colors: [Color] = [
            Color(red: 0.4, green: 0.8, blue: 0.2),   // Green
            Color(red: 0.2, green: 0.7, blue: 0.4),   // Teal Green  
            Color(red: 0.1, green: 0.6, blue: 0.5),   // Dark Teal
            .orange,                                    // Orange
            .purple,                                    // Purple
            .pink,                                      // Pink
            .blue,                                      // Blue
            .indigo                                     // Indigo
        ]
        let index = abs(category.hashValue) % colors.count
        return colors[index]
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Category Breakdown")
                        .font(.title2)
                        .fontWeight(.bold)
                    
                    Text("What you spent on")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                Text(timeframe)
                    .font(.caption)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color(.systemGray6))
                    .cornerRadius(8)
            }
            
            if categoryData.isEmpty {
                EmptyStateView(
                    title: "No categories to show",
                    subtitle: "Start logging expenses to see category breakdown",
                    icon: "tag"
                )
            } else {
                VStack(spacing: 16) {
                    // Pie Chart
                    if #available(iOS 16.0, *) {
                        Chart(categoryData.prefix(6)) { item in
                            SectorMark(
                                angle: .value("Amount", item.amount),
                                innerRadius: .ratio(0.4),
                                angularInset: 3
                            )
                            .foregroundStyle(getConsistentCategoryColor(for: item.category))
                            .opacity(0.9)
                        }
                        .frame(height: 200)
                        .chartLegend(.hidden)
                    }
                    
                    // Category List
                    VStack(spacing: 12) {
                        ForEach(categoryData.prefix(5)) { item in
                            EnhancedCategoryRow(item: item, categoryColor: getConsistentCategoryColor(for: item.category))
                        }
                    }
                }
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.1), radius: 10, x: 0, y: 5)
        )
    }
}

struct EnhancedPaymentMethodInsights: View {
    let paymentMethodData: [PaymentMethodSpending]
    let expenses: [Expense]
    let timeframe: String
    
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Payment Methods")
                        .font(.title2)
                        .fontWeight(.bold)
                    
                    Text("How you paid")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                Text(timeframe)
                    .font(.caption)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color(.systemGray6))
                    .cornerRadius(8)
            }
            
            if paymentMethodData.isEmpty {
                EmptyStateView(
                    title: "No payment methods to show",
                    subtitle: "Your payment method breakdown will appear here",
                    icon: "creditcard"
                )
            } else {
                VStack(spacing: 16) {
                    // Horizontal Bar Chart
                    if #available(iOS 16.0, *) {
                        Chart(paymentMethodData.prefix(5)) { item in
                            BarMark(
                                x: .value("Amount", item.amount),
                                y: .value("Method", item.paymentMethod)
                            )
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [Color(red: 0.4, green: 0.8, blue: 0.2), Color(red: 0.2, green: 0.7, blue: 0.4)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .cornerRadius(6)
                        }
                        .frame(height: 200)
                        .chartXAxis(.hidden)
                        .chartYAxis {
                            AxisMarks { value in
                                AxisValueLabel()
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    
                    // Payment Method Stats
                    VStack(spacing: 12) {
                        ForEach(paymentMethodData.prefix(4)) { item in
                            EnhancedPaymentMethodRow(item: item)
                        }
                    }
                }
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.1), radius: 10, x: 0, y: 5)
        )
    }
}

struct EnhancedCategoryRow: View {
    let item: CategorySpending
    let categoryColor: Color
    
    var categoryIcon: String {
        switch item.category {
        case "Fast Food": return "fork.knife"
        case "Groceries": return "cart.fill"
        case "Healthy": return "leaf.fill"
        case "Drinks": return "cup.and.saucer.fill"
        case "Transportation": return "car.fill"
        case "Shopping": return "bag.fill"
        case "Entertainment": return "tv.fill"
        case "Utilities": return "bolt.fill"
        case "Healthcare": return "cross.fill"
        default: return "tag.fill"
        }
    }
    
    var body: some View {
        HStack(spacing: 16) {
            Circle()
                .fill(categoryColor)
                .frame(width: 12, height: 12)
            
            HStack {
                Image(systemName: categoryIcon)
                    .font(.title3)
                    .foregroundColor(categoryColor)
                    .frame(width: 20)
                
                Text(item.category)
                    .font(.subheadline)
                    .fontWeight(.medium)
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 2) {
                Text("₹\(String(format: "%.0f", Double(truncating: item.amount as NSNumber)))")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                
                Text("\(item.percentage, specifier: "%.1f")%")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

struct EnhancedPaymentMethodRow: View {
    let item: PaymentMethodSpending
    
    var methodColor: Color {
        switch item.paymentMethod {
        case "Bank Account": return Color(red: 0.2, green: 0.4, blue: 0.8)
        case "Credit Card": return Color(red: 0.8, green: 0.2, blue: 0.2)
        case "Cash": return Color(red: 0.2, green: 0.7, blue: 0.2)
        default: return Color.gray
        }
    }

    var methodIcon: String {
        switch item.paymentMethod {
        case "Bank Account": return "building.columns.fill"
        case "Credit Card": return "creditcard.fill"
        case "Cash": return "banknote.fill"
        default: return "creditcard"
        }
    }
    
    var body: some View {
        HStack(spacing: 16) {
            Rectangle()
                .fill(methodColor)
                .frame(width: 4, height: 40)
                .cornerRadius(2)
            
            HStack {
                Image(systemName: methodIcon)
                    .font(.title3)
                    .foregroundColor(methodColor)
                    .frame(width: 20)
                
                Text(item.paymentMethod.count > 20 ? String(item.paymentMethod.prefix(17)) + "..." : item.paymentMethod)
                    .font(.subheadline)
                    .fontWeight(.medium)
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 2) {
                Text("₹\(String(format: "%.0f", Double(truncating: item.amount as NSNumber)))")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                
                Text("\(item.percentage, specifier: "%.1f")%")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

struct ImprovedMonthlyChart: View {
    let expenses: [Expense]
    
    var monthlyData: [MonthlySpending] {
        let calendar = Calendar.current
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM"
        
        let grouped = Dictionary(grouping: expenses) { expense in
            guard let date = expense.createdAt else { return Date() }
            return calendar.dateInterval(of: .month, for: date)?.start ?? date
        }
        
        return grouped.map { (date, expenses) in
            let amount = expenses.reduce(Decimal.zero) { $0 + ($1.amount?.decimalValue ?? 0) }
            return MonthlySpending(month: formatter.string(from: date), amount: amount, date: date)
        }.sorted { $0.date < $1.date }.suffix(6)
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Monthly Trend")
                        .font(.title2)
                        .fontWeight(.bold)
                    
                    Text("Last 6 months")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                if let maxAmount = monthlyData.max(by: { $0.amount < $1.amount })?.amount {
                    Text("Peak: ₹\(String(format: "%.0f", Double(truncating: maxAmount as NSNumber)))")
                        .font(.caption)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color(.systemGray6))
                        .cornerRadius(8)
                }
            }
            
            if #available(iOS 16.0, *), !monthlyData.isEmpty {
                Chart(monthlyData) { item in
                    AreaMark(
                        x: .value("Month", item.month),
                        y: .value("Amount", item.amount)
                    )
                    .foregroundStyle(
                        LinearGradient(
                            colors: [
                                Color(red: 0.4, green: 0.8, blue: 0.2).opacity(0.3),
                                Color(red: 0.2, green: 0.7, blue: 0.4).opacity(0.1)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    
                    LineMark(
                        x: .value("Month", item.month),
                        y: .value("Amount", item.amount)
                    )
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Color(red: 0.4, green: 0.8, blue: 0.2), Color(red: 0.2, green: 0.7, blue: 0.4)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))
                    
                    PointMark(
                        x: .value("Month", item.month),
                        y: .value("Amount", item.amount)
                    )
                    .foregroundStyle(Color(red: 0.4, green: 0.8, blue: 0.2))
                    .symbolSize(40)
                }
                .frame(height: 200)
                .chartXAxis {
                    AxisMarks(values: .automatic) { value in
                        AxisValueLabel()
                            .foregroundStyle(.secondary)
                    }
                }
                .chartYAxis {
                    AxisMarks { value in
                        AxisValueLabel()
                            .foregroundStyle(.secondary)
                    }
                }
            } else {
                EmptyStateView(
                    title: "No monthly data",
                    subtitle: "Add more expenses to see monthly trends",
                    icon: "chart.line.uptrend.xyaxis"
                )
                .frame(height: 200)
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.1), radius: 10, x: 0, y: 5)
        )
    }
}
// MARK: - Splitwise-Inspired Companion Analytics

struct SplitwiseInspiredCompanionAnalytics: View {
    let companionData: [ModernInsightsView.CompanionSpending]
    let expenses: [Expense]
    let timeframe: String
    @State private var selectedCompanion: ModernInsightsView.CompanionSpending?
    @State private var showingCompanionDetail = false
    
    // Calculate total spending with companions
    private var totalCompanionSpending: Decimal {
        companionData.reduce(Decimal.zero) { $0 + $1.amount }
    }
    
    // Calculate average per companion
    private var averagePerCompanion: Decimal {
        guard !companionData.isEmpty else { return 0 }
        return totalCompanionSpending / Decimal(companionData.count)
    }
    
    // Get most frequent companion
    private var topCompanion: ModernInsightsView.CompanionSpending? {
        companionData.max { $0.expenseCount < $1.expenseCount }
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            // Header with summary stats
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Companion Spending")
                            .font(.title2)
                            .fontWeight(.bold)
                        
                        Text("Split expenses with friends")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    
                    Spacer()
                    
                    Text(timeframe)
                        .font(.caption)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color(.systemGray6))
                        .cornerRadius(8)
                }
                
                // Summary Statistics Cards
                if !companionData.isEmpty {
                    HStack(spacing: 12) {
                        CompanionStatCard(
                            title: "Total Split",
                            value: "₹\(totalCompanionSpending.description)",
                            icon: "person.2.fill",
                            color: .blue
                        )
                        
                        CompanionStatCard(
                            title: "Companions",
                            value: "\(companionData.count)",
                            icon: "person.3.fill",
                            color: .green
                        )
                        
                        if let topCompanion = topCompanion {
                            CompanionStatCard(
                                title: "Top Friend",
                                value: topCompanion.companion.name ?? "Unknown",
                                icon: "star.fill",
                                color: .orange
                            )
                        }
                    }
                }
            }
            
            if companionData.isEmpty {
                EmptyCompanionState()
            } else {
                VStack(spacing: 16) {
                    // Pie Chart for Companion Distribution
                    if #available(iOS 16.0, *) {
                        Chart(companionData.prefix(8)) { item in
                            SectorMark(
                                angle: .value("Amount", item.amount),
                                innerRadius: .ratio(0.4),
                                angularInset: 3
                            )
                            .foregroundStyle(getCompanionColor(for: item.companion))
                            .opacity(0.9)
                        }
                        .frame(height: 200)
                        .chartLegend(.hidden)
                    }
                    
                    // Companion List with Splitwise-style design
                    VStack(spacing: 12) {
                        ForEach(companionData.prefix(6)) { item in
                            SplitwiseCompanionRow(
                                companionSpending: item,
                                color: getCompanionColor(for: item.companion)
                            ) {
                                selectedCompanion = item
                                showingCompanionDetail = true
                            }
                        }
                        
                        if companionData.count > 6 {
                            HStack {
                                Text("And \(companionData.count - 6) more companions...")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                Spacer()
                            }
                            .padding(.horizontal, 4)
                        }
                    }
                }
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.1), radius: 10, x: 0, y: 5)
        )
        .sheet(isPresented: $showingCompanionDetail) {
            if let companion = selectedCompanion {
                CompanionDetailView(
                    companionSpending: companion,
                    allExpenses: expenses
                )
            }
        }
    }
    
    // Get consistent colors for companions
    private func getCompanionColor(for companion: Companion) -> Color {
        let colors: [Color] = [
            .blue, .green, .orange, .purple, .pink, .red, .indigo, .teal,
            Color(red: 0.4, green: 0.8, blue: 0.2),
            Color(red: 0.8, green: 0.4, blue: 0.2),
            Color(red: 0.2, green: 0.4, blue: 0.8),
            Color(red: 0.8, green: 0.2, blue: 0.6)
        ]
        
        let companionName = companion.name ?? "Unknown"
        let index = abs(companionName.hashValue) % colors.count
        return colors[index]
    }
}

struct CompanionStatCard: View {
    let title: String
    let value: String
    let icon: String
    let color: Color
    
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(color)
            
            Text(value)
                .font(.caption)
                .fontWeight(.bold)
                .multilineTextAlignment(.center)
            
            Text(title)
                .font(.caption2)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(color.opacity(0.1))
        )
    }
}

struct SplitwiseCompanionRow: View {
    let companionSpending: ModernInsightsView.CompanionSpending
    let color: Color
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 16) {
                // Avatar or initials circle
                ZStack {
                    Circle()
                        .fill(color.opacity(0.2))
                        .frame(width: 50, height: 50)
                    
                    if let name = companionSpending.companion.name, !name.isEmpty {
                        Text(String(name.prefix(2)).uppercased())
                            .font(.headline)
                            .fontWeight(.bold)
                            .foregroundColor(color)
                    } else {
                        Image(systemName: "person.fill")
                            .font(.title2)
                            .foregroundColor(color)
                    }
                }
                
                // Companion details
                VStack(alignment: .leading, spacing: 4) {
                    Text(companionSpending.companion.name ?? "Unknown")
                        .font(.headline)
                        .fontWeight(.semibold)
                        .foregroundColor(.primary)
                    
                    HStack {
                        Text("\(companionSpending.expenseCount) expenses")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        Text("•")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        Text("\(companionSpending.percentage, specifier: "%.1f")% of shared spending")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                
                Spacer()
                
                // Amount and arrow
                VStack(alignment: .trailing, spacing: 4) {
                    Text("₹\(companionSpending.amount.description)")
                        .font(.headline)
                        .fontWeight(.bold)
                        .foregroundColor(color)
                    
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color(.systemBackground))
                    .shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 2)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
}

struct EmptyCompanionState: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "person.2.badge.plus")
                .font(.system(size: 48))
                .foregroundColor(.secondary)
            
            Text("No Shared Expenses")
                .font(.headline)
                .fontWeight(.bold)
            
            Text("Start adding companions to your expenses to see your split spending analytics here!")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(40)
    }
}

// MARK: - Companion Detail View

struct CompanionDetailView: View {
    let companionSpending: ModernInsightsView.CompanionSpending
    let allExpenses: [Expense]
    @Environment(\.dismiss) private var dismiss
    
    // Get expenses for this companion
    private var companionExpenses: [Expense] {
        allExpenses.filter { expense in
            guard let companions = expense.companions else { return false }
            return companions.contains(companionSpending.companion)
        }
    }
    
    // Group expenses by category for this companion
    private var categoryBreakdown: [CategorySpending] {
        let grouped = Dictionary(grouping: companionExpenses) { expense in
            expense.category?.name ?? "Uncategorized"
        }
        
        let total = companionExpenses.reduce(Decimal.zero) { $0 + ($1.amount?.decimalValue ?? 0) }
        
        return grouped.map { (category, expenses) in
            let amount = expenses.reduce(Decimal.zero) { $0 + ($1.amount?.decimalValue ?? 0) }
            let percentage = total > 0 ? Double(truncating: (amount / total * 100) as NSNumber) : 0
            return CategorySpending(category: category, amount: amount, percentage: percentage, expenseCount: expenses.count)
        }.sorted { $0.amount > $1.amount }
    }
    
    private var averagePerExpense: Decimal {
        guard !companionExpenses.isEmpty else { return 0 }
        return companionSpending.amount / Decimal(companionExpenses.count)
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                LazyVStack(spacing: 20) {
                    // Header Card
                    CompanionHeaderCard(companionSpending: companionSpending)
                    
                    // Quick Stats
                    CompanionQuickStats(
                        totalAmount: companionSpending.amount,
                        expenseCount: companionSpending.expenseCount,
                        averageAmount: averagePerExpense
                    )
                    
                    // Category Breakdown Chart
                    if !categoryBreakdown.isEmpty {
                        CompanionCategoryBreakdown(categoryData: categoryBreakdown)
                    }
                    
                    // Recent Expenses List
                    CompanionExpensesList(expenses: Array(companionExpenses.prefix(10)))
                }
                .padding(.horizontal)
            }
            .navigationTitle(companionSpending.companion.name ?? "Companion")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
}

struct CompanionHeaderCard: View {
    let companionSpending: ModernInsightsView.CompanionSpending
    
    var body: some View {
        VStack(spacing: 16) {
            // Avatar
            ZStack {
                Circle()
                    .fill(LinearGradient(
                        colors: [.blue.opacity(0.3), .purple.opacity(0.3)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ))
                    .frame(width: 80, height: 80)
                
                if let name = companionSpending.companion.name, !name.isEmpty {
                    Text(String(name.prefix(2)).uppercased())
                        .font(.largeTitle)
                        .fontWeight(.bold)
                        .foregroundColor(.blue)
                } else {
                    Image(systemName: "person.fill")
                        .font(.largeTitle)
                        .foregroundColor(.blue)
                }
            }
            
            VStack(spacing: 8) {
                Text(companionSpending.companion.name ?? "Unknown Companion")
                    .font(.title2)
                    .fontWeight(.bold)
                
                Text("Total Shared: ₹\(companionSpending.amount.description)")
                    .font(.title3)
                    .fontWeight(.semibold)
                    .foregroundStyle(LinearGradient(
                        colors: [.blue, .purple],
                        startPoint: .leading,
                        endPoint: .trailing
                    ))
            }
        }
        .padding(24)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.1), radius: 10, x: 0, y: 5)
        )
    }
}

struct CompanionQuickStats: View {
    let totalAmount: Decimal
    let expenseCount: Int
    let averageAmount: Decimal
    
    var body: some View {
        HStack(spacing: 12) {
            StatCard(
                title: "Total Spent",
                value: "₹\(totalAmount.description)",
                icon: "dollarsign.circle.fill",
                color: .green
            )
            
            StatCard(
                title: "Expenses",
                value: "\(expenseCount)",
                icon: "list.bullet.circle.fill",
                color: .blue
            )
            
            StatCard(
                title: "Average",
                value: "₹\(averageAmount.description)",
                icon: "chart.line.uptrend.xyaxis.circle.fill",
                color: .orange
            )
        }
    }
}

struct StatCard: View {
    let title: String
    let value: String
    let icon: String
    let color: Color
    
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(color)
            
            Text(value)
                .font(.headline)
                .fontWeight(.bold)
            
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(.systemGray6).opacity(0.5))
        )
    }
}

struct CompanionCategoryBreakdown: View {
    let categoryData: [CategorySpending]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Category Breakdown")
                .font(.headline)
                .fontWeight(.bold)
            
            if #available(iOS 16.0, *) {
                Chart(categoryData.prefix(5)) { item in
                    BarMark(
                        x: .value("Amount", item.amount),
                        y: .value("Category", item.category)
                    )
                    .foregroundStyle(getCategoryColor(for: item.category))
                }
                .frame(height: 200)
            } else {
                VStack(spacing: 8) {
                    ForEach(categoryData.prefix(5)) { item in
                        HStack {
                            Text(item.category)
                                .font(.subheadline)
                            
                            Spacer()
                            
                            Text("₹\(item.amount.description)")
                                .font(.subheadline)
                                .fontWeight(.semibold)
                        }
                    }
                }
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.05), radius: 8, x: 0, y: 4)
        )
    }
    
    private func getCategoryColor(for category: String) -> Color {
        let colors: [Color] = [.blue, .green, .orange, .purple, .pink, .red]
        let index = abs(category.hashValue) % colors.count
        return colors[index]
    }
}

struct CompanionExpensesList: View {
    let expenses: [Expense]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Recent Expenses")
                    .font(.headline)
                    .fontWeight(.bold)
                
                Spacer()
                
                if expenses.count > 0 {
                    Text("\(expenses.count) expenses")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            if expenses.isEmpty {
                Text("No expenses found")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .padding()
            } else {
                VStack(spacing: 8) {
                    ForEach(expenses, id: \.objectID) { expense in
                        CompanionExpenseRow(expense: expense)
                    }
                }
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.05), radius: 8, x: 0, y: 4)
        )
    }
}

struct CompanionExpenseRow: View {
    let expense: Expense
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(expense.merchant ?? "Unknown Merchant")
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                Text(expense.category?.name ?? "Uncategorized")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                if let date = expense.createdAt {
                    Text(date.formatted(date: .abbreviated, time: .omitted))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            Spacer()
            
            Text("₹\(expense.amount?.description ?? "0")")
                .font(.subheadline)
                .fontWeight(.semibold)
        }
        .padding(.vertical, 4)
    }
}
