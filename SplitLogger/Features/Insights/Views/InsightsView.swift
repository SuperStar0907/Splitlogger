//
//  InsightsView.swift
//  SplitLogger
//

import SwiftUI
import Charts
import CoreData

struct InsightsView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @EnvironmentObject var appEnvironment: AppEnvironment
    @EnvironmentObject var featureFlags: FeatureFlags
    @State private var selectedTimeframe: Timeframe = .thisMonth
    @State private var showingBudgetView = false
    @State private var showingExportView = false
    
    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \Expense.createdAt, ascending: false)],
        predicate: NSPredicate(format: "isPersonal == YES"),
        animation: .default
    ) private var expenses: FetchedResults<Expense>
    
    enum Timeframe: String, CaseIterable {
        case thisWeek = "This Week"
        case thisMonth = "This Month"
        case last3Months = "Last 3 Months"
        case thisYear = "This Year"
        case allTime = "All Time"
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
            return CategorySpending(category: category, amount: amount, percentage: percentage)
        }.sorted { $0.amount > $1.amount }
    }
    
    var monthlyData: [MonthlySpending] {
        let calendar = Calendar.current
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM"
        
        let grouped = Dictionary(grouping: filteredExpenses) { expense in
            guard let date = expense.createdAt else { return Date() }
            return calendar.dateInterval(of: .month, for: date)?.start ?? date
        }
        
        return grouped.map { (date, expenses) in
            let amount = expenses.reduce(Decimal.zero) { $0 + ($1.amount?.decimalValue ?? 0) }
            return MonthlySpending(month: formatter.string(from: date), amount: amount, date: date)
        }.sorted { $0.date < $1.date }
    }
    
    var totalSpending: Decimal {
        filteredExpenses.reduce(Decimal.zero) { $0 + ($1.amount?.decimalValue ?? 0) }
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
                LazyVStack(spacing: 20) {
                    // Summary Cards
                    HStack(spacing: 16) {
                        SummaryCard(
                            title: "Total Spent",
                            value: "₹\(totalSpending.description)",
                            icon: "creditcard.fill",
                            color: .blue
                        )
                        
                        SummaryCard(
                            title: "Daily Average",
                            value: "₹\(String(format: "%.2f", Double(truncating: averagePerDay as NSNumber)))",
                            icon: "calendar",
                            color: .green
                        )
                    }
                    .padding(.horizontal)
                    
                    // Timeframe Picker
                    Picker("Timeframe", selection: $selectedTimeframe) {
                        ForEach(Timeframe.allCases, id: \.self) { timeframe in
                            Text(timeframe.rawValue).tag(timeframe)
                        }
                    }
                    .pickerStyle(SegmentedPickerStyle())
                    .padding(.horizontal)
                    
                    // Category Chart
                    CategoryChartView(data: categoryData)
                        .padding(.horizontal)
                    
                    // Monthly Trend Chart
                    if monthlyData.count > 1 {
                        MonthlyTrendChartView(data: monthlyData)
                            .padding(.horizontal)
                    }
                    
                    // Top Categories List
                    TopCategoriesView(data: categoryData)
                        .padding(.horizontal)
                }
                .padding(.vertical)
            }
            .navigationTitle("Insights")
            .refreshable {
                // Refresh can trigger data updates
            }
            .toolbar {
                if featureFlags.shouldShowBudgetFeatures {
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button("Budget") {
                            showingBudgetView = true
                        }
                    }
                }
                
                if featureFlags.shouldShowExportFeatures {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("Export") {
                            showingExportView = true
                        }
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
        }
    }
}

#Preview {
    InsightsView()
        .environmentObject(AppEnvironment.shared)
        .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
}

struct SummaryCard: View {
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
                .font(.title2)
                .fontWeight(.bold)
            
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
}

struct CategoryChartView: View {
    let data: [CategorySpending]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Spending by Category")
                .font(.headline)
            
            if data.isEmpty {
                Text("No expenses to show")
                    .foregroundColor(.secondary)
                    .frame(height: 200)
            } else if #available(iOS 16.0, *) {
                Chart(data.prefix(6)) { item in
                    SectorMark(
                        angle: .value("Amount", item.amount),
                        innerRadius: .ratio(0.5),
                        angularInset: 1.5
                    )
                    .foregroundStyle(by: .value("Category", item.category))
                    .opacity(0.8)
                }
                .frame(height: 200)
            } else {
                // Fallback for iOS 15
                VStack(spacing: 8) {
                    ForEach(data.prefix(5)) { item in
                        HStack {
                            Circle()
                                .fill(Color.blue.opacity(0.7))
                                .frame(width: 12, height: 12)
                            
                            Text(item.category)
                                .font(.caption)
                            
                            Spacer()
                            
                            Text("₹\(item.amount.description)")
                                .font(.caption)
                                .fontWeight(.medium)
                        }
                    }
                }
                .frame(height: 200)
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
}

struct MonthlyTrendChartView: View {
    let data: [MonthlySpending]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Monthly Trend")
                .font(.headline)
            
            if #available(iOS 16.0, *) {
                Chart(data) { item in
                    LineMark(
                        x: .value("Month", item.month),
                        y: .value("Amount", item.amount)
                    )
                    .foregroundStyle(.blue)
                    .symbol(Circle())
                    
                    AreaMark(
                        x: .value("Month", item.month),
                        y: .value("Amount", item.amount)
                    )
                    .foregroundStyle(.blue.opacity(0.3))
                }
                .frame(height: 200)
            } else {
                // Fallback chart representation
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 20) {
                        ForEach(data) { item in
                            VStack {
                                Text("₹\(item.amount.description)")
                                    .font(.caption2)
                                    .fontWeight(.medium)
                                
                                Rectangle()
                                    .fill(.blue)
                                    .frame(width: 20, height: max(20, min(100, Double(truncating: item.amount as NSNumber) / 100)))
                                
                                Text(item.month)
                                    .font(.caption2)
                            }
                        }
                    }
                    .padding()
                }
                .frame(height: 200)
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
}

struct TopCategoriesView: View {
    let data: [CategorySpending]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Top Categories")
                .font(.headline)
            
            if data.isEmpty {
                Text("No categories to show")
                    .foregroundColor(.secondary)
            } else {
                LazyVStack(spacing: 8) {
                    ForEach(data.prefix(5)) { category in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(category.category)
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                
                                Text("\(category.percentage, specifier: "%.1f")% of total")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            
                            Spacer()
                            
                            Text("₹\(category.amount.description)")
                                .font(.subheadline)
                                .fontWeight(.semibold)
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
}

#Preview {
    InsightsView()
        .environmentObject(AppEnvironment.shared)
        .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
}