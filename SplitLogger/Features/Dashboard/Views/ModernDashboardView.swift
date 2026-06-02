//
//  ModernDashboardView.swift
//  SplitLogger
//

import SwiftUI
import CoreData
import Charts

struct ModernDashboardView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @EnvironmentObject var appEnvironment: AppEnvironment
    @EnvironmentObject var featureFlags: FeatureFlags
    
    @State private var showingAddExpense = false
    @State private var selectedTimeframe: TimeFrame = .thisMonth
    @State private var animateCards = false
    @State private var showingBudgetTracking = false
    @State private var showingExpensesList = false
    @State private var showingTextParser = false
    @State private var textToParse = ""
    @State private var currentDraft: ExpenseDraft? = nil
    @State private var showingErrorAlert = false
    @State private var errorMessage = ""
    
    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \Expense.createdAt, ascending: false)],
        predicate: NSPredicate(format: "TRUEPREDICATE"),
        animation: .default
    ) private var allExpenses: FetchedResults<Expense>
    
    enum TimeFrame: String, CaseIterable {
        case thisWeek = "This Week"
        case thisMonth = "This Month"
        case thisYear = "This Year"
    }
    
    var filteredExpenses: [Expense] {
        let calendar = Calendar.current
        let now = Date()
        
        var startDate: Date
        switch selectedTimeframe {
        case .thisWeek:
            startDate = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now
        case .thisMonth:
            startDate = calendar.dateInterval(of: .month, for: now)?.start ?? now
        case .thisYear:
            startDate = calendar.dateInterval(of: .year, for: now)?.start ?? now
        }
        
        return allExpenses.filter { expense in
            guard let date = expense.createdAt else { return false }
            return date >= startDate
        }
    }
    
    var totalSpent: Decimal {
        filteredExpenses.reduce(0) { $0 + ($1.amount?.decimalValue ?? 0) }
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
    
    var recentExpenses: [Expense] {
        Array(filteredExpenses.prefix(5))
    }
    
    var dailySpending: [DailySpending] {
        let calendar = Calendar.current
        let now = Date()
        
        // Always show weekly data for the analytics chart for better visualization
        let weekInterval = calendar.dateInterval(of: .weekOfYear, for: now)!
        let startDate = weekInterval.start
        let endDate = weekInterval.end
        
        // Group expenses by date (filter by selected timeframe but always show weekly chart)
        let timeframeFilteredExpenses = filteredExpenses
        let grouped = Dictionary(grouping: timeframeFilteredExpenses) { expense in
            calendar.startOfDay(for: expense.createdAt ?? Date())
        }
        
        // Generate all 7 days of the current week
        var allDates: [Date] = []
        var currentDate = calendar.startOfDay(for: startDate)
        
        while currentDate < endDate {
            allDates.append(currentDate)
            currentDate = calendar.date(byAdding: .day, value: 1, to: currentDate)!
        }
        
        // Create DailySpending for each day of the week, with zero if no expenses
        return allDates.map { date in
            let expenses = grouped[date] ?? []
            let total = expenses.reduce(Decimal.zero) { $0 + ($1.amount?.decimalValue ?? 0) }
            return DailySpending(
                date: date, 
                amount: total, 
                label: date.formatted(.dateTime.day().month(.wide))
            )
        }.sorted { $0.date < $1.date }
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                LazyVStack(spacing: 20) {
                    // Header Section
                    HeaderSection()
                        .offset(y: animateCards ? 0 : -50)
                        .opacity(animateCards ? 1 : 0)
                    
                    // Main Spending Card
                    MainSpendingCard(
                        totalSpent: totalSpent,
                        myTotalShare: myTotalShare,
                        timeframe: selectedTimeframe,
                        onTimeframeChange: { timeframe in
                            selectedTimeframe = timeframe
                        }
                    )
                    .offset(y: animateCards ? 0 : -30)
                    .opacity(animateCards ? 1 : 0)
                    
                    // Analytics Chart Card
                    AnalyticsCard(dailySpending: dailySpending, timeframe: selectedTimeframe)
                        .offset(y: animateCards ? 0 : -20)
                        .opacity(animateCards ? 1 : 0)
                    
                    // Quick Actions
                    QuickActionsCard(
                        onAddExpense: { 
                            currentDraft = nil // Clear any existing draft for manual entry
                            showingAddExpense = true 
                        },
                        onParseSMS: { showingTextParser = true },
                        onSearch: { showingExpensesList = true },
                        onBudget: { showingBudgetTracking = true }
                    )
                        .offset(y: animateCards ? 0 : -10)
                        .opacity(animateCards ? 1 : 0)
                    
                    // Recent Transactions
                    RecentTransactionsCard(
                        expenses: recentExpenses,
                        onViewAll: { showingExpensesList = true }
                    )
                        .offset(y: animateCards ? 0 : 10)
                        .opacity(animateCards ? 1 : 0)
                    
                    // Budget Overview if enabled
                    if featureFlags.shouldShowBudgetFeatures {
                        DashboardBudgetOverviewCard(
                            onManage: { showingBudgetTracking = true }
                        )
                            .offset(y: animateCards ? 0 : 20)
                            .opacity(animateCards ? 1 : 0)
                    }
                }
                .padding(.horizontal)
                .padding(.top, 10)
            }
            .background(
                LinearGradient(
                    colors: [
                        Color(.systemBackground),
                        Color(.systemGray6).opacity(0.3)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
            )
            .navigationTitle("")
            .navigationBarHidden(true)
            .sheet(isPresented: $showingAddExpense) {
                AddExpenseView(draftExpense: currentDraft, viewContext: viewContext)
                    .environmentObject(appEnvironment)
                    .environment(\.managedObjectContext, viewContext)
                    .onDisappear {
                        // Clear the draft when the sheet is dismissed
                        currentDraft = nil
                    }
            }
            .sheet(isPresented: $showingBudgetTracking) {
                BudgetTrackingView()
                    .environmentObject(appEnvironment)
                    .environment(\.managedObjectContext, viewContext)
            }
            .sheet(isPresented: $showingExpensesList) {
                ExpenseSearchView()
                    .environmentObject(appEnvironment)
                    .environment(\.managedObjectContext, viewContext)
            }
            .sheet(isPresented: $showingTextParser) {
                ModernTextParserView(textToParse: $textToParse) { draft in
                    // Store the draft and close the text parser
                    currentDraft = draft
                    showingTextParser = false
                    // Then after a delay, open the add expense view with the draft
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        showingAddExpense = true
                    }
                }
                .environmentObject(appEnvironment)
            }
            .alert("Dashboard Error", isPresented: $showingErrorAlert) {
                Button("OK") { }
            } message: {
                Text(errorMessage)
            }
            .onAppear {
                withAnimation(.easeOut(duration: 0.8).delay(0.1)) {
                    animateCards = true
                }
            }
        }
    }
}

// MARK: - Header Section
struct HeaderSection: View {
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Good \(currentTimeGreeting())")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                
                Text("Welcome back!")
                    .font(.title2)
                    .fontWeight(.bold)
            }
            
            Spacer()
            
            // Profile/Notification Button
            Button(action: {}) {
                ZStack {
                    Circle()
                        .fill(LinearGradient(
                            colors: [.blue, .purple],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ))
                        .frame(width: 40, height: 40)
                    
                    Image(systemName: "person.fill")
                        .foregroundColor(.white)
                        .font(.system(size: 18))
                }
            }
        }
        .padding(.horizontal)
    }
    
    private func currentTimeGreeting() -> String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 0..<12: return "Morning"
        case 12..<17: return "Afternoon"
        default: return "Evening"
        }
    }
}

// MARK: - Main Spending Card
struct MainSpendingCard: View {
    let totalSpent: Decimal
    let myTotalShare: Decimal
    let timeframe: ModernDashboardView.TimeFrame
    let onTimeframeChange: (ModernDashboardView.TimeFrame) -> Void
    
    var body: some View {
        VStack(spacing: 16) {
            // Timeframe Selector
            HStack {
                ForEach(ModernDashboardView.TimeFrame.allCases, id: \.self) { frame in
                    Button(action: { onTimeframeChange(frame) }) {
                        Text(frame.rawValue)
                            .font(.caption)
                            .fontWeight(timeframe == frame ? .semibold : .regular)
                            .foregroundColor(timeframe == frame ? .white : .secondary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(timeframe == frame ? Color.blue : Color.clear)
                            )
                    }
                }
                Spacer()
            }
            
            // Amount Display - showing both values
            VStack(spacing: 16) {
                // Total Spent
                VStack(spacing: 8) {
                    Text(timeframe.rawValue.lowercased() + " total spend")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    
                    Text("₹\(totalSpent.description)")
                        .font(.system(size: 40, weight: .bold, design: .rounded))
                        .foregroundColor(.primary)
                }
                
                // Personal Share
                VStack(spacing: 4) {
                    Text("my share")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Text("₹\(myTotalShare.description)")
                        .font(.system(size: 24, weight: .semibold, design: .rounded))
                        .foregroundColor(.primary)
                }
                
                // Progress indicator
                HStack(spacing: 4) {
                    Image(systemName: "chart.line.uptrend.xyaxis")
                        .foregroundColor(.green)
                        .font(.caption)
                    
                    Text("+12% from last period")
                        .font(.caption)
                        .foregroundColor(.green)
                }
            }
        }
        .padding(24)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.1), radius: 20, x: 0, y: 10)
        )
    }
}

// MARK: - Analytics Card
struct AnalyticsCard: View {
    let dailySpending: [DailySpending]
    let timeframe: ModernDashboardView.TimeFrame
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Weekly Analytics")
                    .font(.headline)
                    .fontWeight(.bold)
                
                Spacer()
                
                Text("This Week")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color(.systemGray6))
                    .cornerRadius(6)
            }
            
            if #available(iOS 16.0, *) {
                Chart(dailySpending) { spending in
                    BarMark(
                        x: .value("Date", spending.date, unit: .day),
                        y: .value("Amount", Double(truncating: spending.amount as NSNumber))
                    )
                    .foregroundStyle(
                        LinearGradient(
                            colors: [.blue, .purple],
                            startPoint: .bottom,
                            endPoint: .top
                        )
                    )
                    .cornerRadius(4)
                }
                .frame(height: 120)
                .chartYAxis(.hidden)
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day)) { _ in
                        AxisValueLabel(format: .dateTime.weekday(.abbreviated))
                            .foregroundStyle(.secondary)
                    }
                }
            } else {
                // Fallback for iOS 15
                HStack(alignment: .bottom, spacing: 8) {
                    ForEach(dailySpending, id: \.date) { spending in
                        VStack {
                            RoundedRectangle(cornerRadius: 2)
                                .fill(LinearGradient(
                                    colors: [.blue, .purple],
                                    startPoint: .bottom,
                                    endPoint: .top
                                ))
                                .frame(width: 20, height: max(Double(truncating: spending.amount as NSNumber) / 100, 4))
                            
                            Text(spending.date.formatted(.dateTime.weekday(.abbreviated)))
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .frame(height: 120)
                .frame(maxWidth: .infinity)
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.05), radius: 10, x: 0, y: 4)
        )
    }
}

// MARK: - Quick Actions Card
struct QuickActionsCard: View {
    let onAddExpense: () -> Void
    let onParseSMS: () -> Void
    let onSearch: () -> Void
    let onBudget: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Quick Actions")
                .font(.headline)
                .fontWeight(.bold)
            
            HStack(spacing: 12) {
                // Add Expense
                Button(action: onAddExpense) {
                    DashboardQuickActionButton(
                        icon: "plus.circle.fill",
                        title: "Add Expense",
                        color: .blue
                    )
                }
                
                // Parse SMS
                Button(action: onParseSMS) {
                    DashboardQuickActionButton(
                        icon: "message.badge.waveform",
                        title: "Parse SMS",
                        color: .green
                    )
                }
                
                // Search
                Button(action: onSearch) {
                    DashboardQuickActionButton(
                        icon: "magnifyingglass.circle.fill",
                        title: "Search",
                        color: .purple
                    )
                }
                
                // Budget
                Button(action: onBudget) {
                    DashboardQuickActionButton(
                        icon: "chart.pie.fill",
                        title: "Budget",
                        color: .orange
                    )
                }
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.05), radius: 10, x: 0, y: 4)
        )
    }
}

struct DashboardQuickActionButton: View {
    let icon: String
    let title: String
    let color: Color
    
    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .fill(color.opacity(0.2))
                    .frame(width: 50, height: 50)
                
                Image(systemName: icon)
                    .font(.system(size: 20))
                    .foregroundColor(color)
            }
            
            Text(title)
                .font(.caption)
                .fontWeight(.medium)
                .multilineTextAlignment(.center)
                .foregroundColor(.primary)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Recent Transactions Card
struct RecentTransactionsCard: View {
    let expenses: [Expense]
    let onViewAll: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Recent Transactions")
                    .font(.headline)
                    .fontWeight(.bold)
                
                Spacer()
                
                Button("View All") {
                    onViewAll()
                }
                .font(.caption)
                .foregroundColor(.blue)
            }
            
            if expenses.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "tray")
                        .font(.title)
                        .foregroundColor(.secondary)
                    
                    Text("No recent transactions")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(expenses, id: \.objectID) { expense in
                        ModernTransactionRow(expense: expense)
                    }
                }
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.05), radius: 10, x: 0, y: 4)
        )
    }
}

struct ModernTransactionRow: View {
    let expense: Expense
    
    var categoryIcon: String {
        guard let categoryName = expense.category?.name else { return "questionmark.circle" }
        
        switch categoryName.lowercased() {
        case "fast food": return "car.fill"
        case "groceries": return "cart.fill"
        case "healthy": return "leaf.fill"
        case "drinks": return "cup.and.saucer.fill"
        case "transportation": return "car.fill"
        case "shopping": return "bag.fill"
        case "entertainment": return "gamecontroller.fill"
        case "utilities": return "house.fill"
        case "healthcare": return "cross.fill"
        default: return "circle.fill"
        }
    }
    
    var categoryColor: Color {
        guard let categoryName = expense.category?.name else { return .gray }
        
        switch categoryName.lowercased() {
        case "fast food": return .red
        case "groceries": return .green
        case "healthy": return .mint
        case "drinks": return .blue
        case "transportation": return .orange
        case "shopping": return .purple
        case "entertainment": return .pink
        case "utilities": return .brown
        case "healthcare": return .red
        default: return .gray
        }
    }
    
    var body: some View {
        HStack(spacing: 12) {
            // Category Icon
            ZStack {
                Circle()
                    .fill(categoryColor.opacity(0.2))
                    .frame(width: 40, height: 40)
                
                Image(systemName: categoryIcon)
                    .font(.system(size: 16))
                    .foregroundColor(categoryColor)
            }
            
            // Transaction Details
            VStack(alignment: .leading, spacing: 2) {
                Text(expense.merchant ?? "Unknown Merchant")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .lineLimit(1)
                
                HStack(spacing: 4) {
                    Text(expense.category?.name ?? "Uncategorized")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    if let date = expense.createdAt {
                        Text("•")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        Text(date.formatted(.relative(presentation: .named)))
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
            
            Spacer()
            
            // Amount
            Text("₹\(expense.amount?.description ?? "0")")
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundColor(.primary)
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Dashboard Budget Overview Card
struct DashboardBudgetOverviewCard: View {
    let onManage: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Budget Overview")
                    .font(.headline)
                    .fontWeight(.bold)
                
                Spacer()
                
                Button("Manage") {
                    onManage()
                }
                .font(.caption)
                .foregroundColor(.blue)
            }
            
            // Sample budget progress
            VStack(spacing: 12) {
                BudgetProgressRow(category: "Food & Dining", spent: 2400, budget: 5000, color: .red)
                BudgetProgressRow(category: "Transportation", spent: 800, budget: 2000, color: .blue)
                BudgetProgressRow(category: "Shopping", spent: 1200, budget: 3000, color: .purple)
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.05), radius: 10, x: 0, y: 4)
        )
    }
}

struct BudgetProgressRow: View {
    let category: String
    let spent: Double
    let budget: Double
    let color: Color
    
    var progress: Double {
        min(spent / budget, 1.0)
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(category)
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                Spacer()
                
                Text("₹\(Int(spent)) / ₹\(Int(budget))")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color(.systemGray6))
                        .frame(height: 6)
                    
                    RoundedRectangle(cornerRadius: 4)
                        .fill(color)
                        .frame(width: geometry.size.width * progress, height: 6)
                }
            }
            .frame(height: 6)
        }
    }
}

#Preview {
    ModernDashboardView()
        .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
        .environmentObject(AppEnvironment.shared)
        .environmentObject(FeatureFlags.shared)
}