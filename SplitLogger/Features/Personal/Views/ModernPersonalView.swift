//
//  ModernPersonalView.swift
//  SplitLogger
//

import SwiftUI
import CoreData

struct ModernPersonalView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @EnvironmentObject var appEnvironment: AppEnvironment
    @EnvironmentObject var featureFlags: FeatureFlags
    @State private var activeSheet: ActiveSheet?
    @State private var textToParse = ""
    
    enum ActiveSheet: Identifiable {
        case addExpense(ExpenseDraft?)
        case textParser
        case search
        
        var id: Int {
            switch self {
            case .addExpense: return 0
            case .textParser: return 1
            case .search: return 2
            }
        }
    }
    
    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \Expense.createdAt, ascending: false)],
        predicate: NSPredicate(format: "TRUEPREDICATE"),
        animation: .default
    ) private var expenses: FetchedResults<Expense>
    
    var totalSpent: Decimal {
        expenses.reduce(0) { $0 + ($1.amount?.decimalValue ?? 0) }
    }
    
    var myTotalShare: Decimal {
        expenses.reduce(Decimal.zero) { total, expense in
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
    
    var thisWeekSpent: Decimal {
        let calendar = Calendar.current
        let weekExpenses = expenses.filter { expense in
            guard let date = expense.createdAt else { return false }
            return calendar.isDate(date, equalTo: Date(), toGranularity: .weekOfYear)
        }
        return weekExpenses.reduce(0) { $0 + ($1.amount?.decimalValue ?? 0) }
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                LazyVStack(spacing: DesignSystem.Spacing.lg) {
                    // Welcome Header
                    WelcomeHeader()
                        .padding(.horizontal, DesignSystem.Spacing.md)
                    
                    // Hero Summary Cards
                    ModernSummaryCards(
                        totalSpent: totalSpent,
                        myTotalShare: myTotalShare,
                        thisWeekSpent: thisWeekSpent,
                        expenseCount: expenses.count
                    )
                    .padding(.horizontal, DesignSystem.Spacing.md)
                    
                    // Quick Actions
                    ModernQuickActions(
                        onAddExpense: { activeSheet = .addExpense(nil) },
                        onParseText: { activeSheet = .textParser },
                        onSearch: { activeSheet = .search }
                    )
                    .padding(.horizontal, DesignSystem.Spacing.md)
                    
                    // Recent Expenses
                    ModernExpensesList(
                        expenses: Array(expenses.prefix(10)),
                        onViewAll: { activeSheet = .search }
                    )
                        .padding(.horizontal, DesignSystem.Spacing.md)
                }
                .padding(.vertical, DesignSystem.Spacing.lg)
            }
            .background(DesignSystem.Colors.background)
            .navigationTitle("Personal")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: { activeSheet = .addExpense(nil) }) {
                        Image(systemName: "plus.circle.fill")
                            .font(.title2)
                            .foregroundColor(DesignSystem.Colors.primary)
                    }
                }
            }
            .sheet(item: $activeSheet) { sheet in
                switch sheet {
                case .addExpense(let draft):
                    AddExpenseView(draftExpense: draft, viewContext: viewContext)
                        .environmentObject(appEnvironment)
                        .environment(\.managedObjectContext, viewContext)

                case .textParser:
                    ModernTextParserView(textToParse: $textToParse) { draft in
                        activeSheet = .addExpense(draft)
                    }
                
                case .search:
                    ExpenseSearchView()
                        .environmentObject(appEnvironment)
                        .environment(\.managedObjectContext, viewContext)
                }
            }
            .refreshable {
                // Refresh logic
            }
        }
    }
    
    private func deleteExpenses(offsets: IndexSet) {
        offsets.forEach { index in
            viewContext.delete(expenses[index])
        }
        
        do {
            try viewContext.save()
        } catch {
            print("Error deleting expense: \(error)")
        }
    }
}

struct ModernSummaryCards: View {
    let totalSpent: Decimal
    let myTotalShare: Decimal
    let thisWeekSpent: Decimal
    let expenseCount: Int
    
    var body: some View {
        VStack(spacing: 16) {
            // Main spending card
            VStack(spacing: DesignSystem.Spacing.sm) {
                Text("All Expenses")
                    .font(DesignSystem.Typography.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(DesignSystem.Colors.textSecondary)
                
                Text("₹\(String(format: "%.2f", Double(truncating: totalSpent as NSNumber)))")
                    .font(DesignSystem.Typography.largeTitle)
                    .fontWeight(.bold)
                    .foregroundColor(DesignSystem.Colors.primary)
                
                Text("My Share: ₹\(String(format: "%.2f", Double(truncating: myTotalShare as NSNumber)))")
                    .font(DesignSystem.Typography.callout)
                    .fontWeight(.medium)
                    .foregroundColor(DesignSystem.Colors.accent)
                
                Text("Across \(expenseCount) expenses")
                    .font(DesignSystem.Typography.caption)
                    .foregroundColor(DesignSystem.Colors.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .padding(DesignSystem.Spacing.lg)
            .cardStyle()
            
            // Weekly comparison
            HStack(spacing: DesignSystem.Spacing.md) {
                MiniStatCard(
                    title: "This Week",
                    value: "₹\(String(format: "%.2f", Double(truncating: thisWeekSpent as NSNumber)))",
                    icon: "calendar.badge.clock",
                    color: DesignSystem.Colors.primary
                )
                
                MiniStatCard(
                    title: "Average",
                    value: "₹\(expenseCount > 0 ? String(format: "%.2f", Double(truncating: (totalSpent / Decimal(expenseCount)) as NSNumber)) : "0")",
                    icon: "chart.line.uptrend.xyaxis",
                    color: DesignSystem.Colors.warning
                )
            }
        }
    }
}

struct MiniStatCard: View {
    let title: String
    let value: String
    let icon: String
    let color: Color
    
    var body: some View {
        VStack(spacing: DesignSystem.Spacing.sm) {
            Image(systemName: icon)
                .font(DesignSystem.Typography.title3)
                .foregroundColor(color)
            
            Text(value)
                .font(DesignSystem.Typography.headline)
                .fontWeight(.bold)
                .foregroundColor(DesignSystem.Colors.text)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            
            Text(title)
                .font(DesignSystem.Typography.caption)
                .foregroundColor(DesignSystem.Colors.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(DesignSystem.Spacing.md)
        .cardStyle()
    }
}

struct ModernQuickActions: View {
    let onAddExpense: () -> Void
    let onParseText: () -> Void
    let onSearch: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Spacing.md) {
            Text("Quick Actions")
                .font(DesignSystem.Typography.title2)
                .fontWeight(.bold)
                .foregroundColor(DesignSystem.Colors.text)
            
            HStack(spacing: DesignSystem.Spacing.sm) {
                QuickActionButton(
                    title: "Add Expense",
                    icon: "plus.circle.fill",
                    color: DesignSystem.Colors.primary,
                    action: onAddExpense
                )
                
                QuickActionButton(
                    title: "Parse SMS",
                    icon: "message.fill",
                    color: DesignSystem.Colors.success,
                    action: onParseText
                )
                
                QuickActionButton(
                    title: "Search",
                    icon: "magnifyingglass.circle.fill",
                    color: DesignSystem.Colors.warning,
                    action: onSearch
                )
            }
        }
    }
}

struct QuickActionButton: View {
    let title: String
    let icon: String
    let color: Color
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: DesignSystem.Spacing.sm) {
                Image(systemName: icon)
                    .font(DesignSystem.Typography.title3)
                    .foregroundColor(.white)
                
                Text(title)
                    .font(DesignSystem.Typography.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, DesignSystem.Spacing.md)
            .background(color)
            .cornerRadius(DesignSystem.CornerRadius.md)
        }
        .buttonStyle(.plain)
    }
}

struct ModernExpensesList: View {
    let expenses: [Expense]
    let onViewAll: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Recent Expenses")
                    .font(.title2)
                    .fontWeight(.bold)
                
                Spacer()
                
                Button("View All") {
                    onViewAll()
                }
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(.blue)
            }
            
            if expenses.isEmpty {
                EmptyExpenseState()
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(expenses, id: \.objectID) { expense in
                        NavigationLink(destination: ExpenseDetailView(expense: expense)) {
                            ModernExpenseRow(expense: expense)
                        }
                        .buttonStyle(.plain)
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

struct ModernExpenseRow: View {
    let expense: Expense
    
    var categoryColor: Color {
        let colors: [Color] = [.blue, .green, .orange, .purple, .red, .pink, .yellow, .cyan]
        let categoryName = expense.category?.name ?? "Other"
        let index = abs(categoryName.hashValue) % colors.count
        return colors[index]
    }
    
    var body: some View {
        HStack(spacing: 16) {
            // Category icon
            Circle()
                .fill(categoryColor.opacity(0.2))
                .frame(width: 48, height: 48)
                .overlay(
                    Image(systemName: categoryIcon(for: expense.category?.name))
                        .font(.title3)
                        .foregroundColor(categoryColor)
                )
            
            // Expense details
            VStack(alignment: .leading, spacing: 4) {
                Text(expense.merchant ?? "Unknown Merchant")
                    .font(.headline)
                    .fontWeight(.medium)
                    .lineLimit(1)
                
                HStack(spacing: 8) {
                    Text(expense.category?.name ?? "Uncategorized")
                        .font(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(categoryColor.opacity(0.2))
                        .foregroundColor(categoryColor)
                        .cornerRadius(6)
                    
                    if let date = expense.createdAt {
                        Text(date.formatted(.relative(presentation: .named)))
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    // Companions indicator
                    if let companions = expense.companions, companions.count > 0 {
                        Image(systemName: "person.2.fill")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }
                
                if let note = expense.note, !note.isEmpty {
                    Text(note)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                }
            }
            
            Spacer()
            
            // Amount
            VStack(alignment: .trailing, spacing: 4) {
                Text("₹\(expense.amount?.description ?? "0")")
                    .font(.headline)
                    .fontWeight(.bold)
                
                if let source = expense.source, source != "manual" {
                    Text(source.capitalized)
                        .font(.caption2)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(Color.blue.opacity(0.2))
                        .foregroundColor(.blue)
                        .cornerRadius(4)
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(.systemGray6).opacity(0.3))
        )
    }
    
    private func categoryIcon(for category: String?) -> String {
        switch category {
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
}

struct EmptyExpenseState: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "creditcard")
                .font(.system(size: 48))
                .foregroundColor(.secondary)
            
            VStack(spacing: 8) {
                Text("No expenses yet")
                    .font(.headline)
                    .fontWeight(.medium)
                
                Text("Tap the + button to add your first expense or use the SMS parser to automatically extract expense details")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: 120)
    }
}

struct ModernTextParserView: View {
    @Binding var textToParse: String
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var appEnvironment: AppEnvironment
    @State private var showingErrorAlert = false
    @State private var errorMessage = ""
    @State private var isParsing = false
    
    let onParsed: (ExpenseDraft) -> Void
    
    var body: some View {
        NavigationView {
            VStack(spacing: 24) {
                // Header
                VStack(spacing: 12) {
                    Image(systemName: "message.badge.waveform")
                        .font(.system(size: 48))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [.blue, .purple],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    
                    Text("Smart SMS Parser")
                        .font(.title2)
                        .fontWeight(.bold)
                    
                    Text("Paste your bank SMS or transaction message below and we'll automatically extract the expense details")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal)
                
                // Text input
                VStack(alignment: .leading, spacing: 12) {
                    Text("Transaction Message")
                        .font(.headline)
                        .fontWeight(.medium)
                    
                    TextEditor(text: $textToParse)
                        .padding(16)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(Color(.systemGray6))
                        )
                        .frame(minHeight: 120)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Color.blue.opacity(0.3), lineWidth: 1)
                        )
                }
                .padding(.horizontal)
                
                // Parse button
                Button(action: parseText) {
                    HStack {
                        if isParsing {
                            ProgressView()
                                .scaleEffect(0.8)
                                .foregroundColor(.white)
                        } else {
                            Image(systemName: "wand.and.rays")
                        }
                        Text(isParsing ? "Parsing..." : "Parse and Add Expense")
                    }
                    .font(.headline)
                    .fontWeight(.medium)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(16)
                    .background(
                        LinearGradient(
                            colors: [.blue, .purple],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .cornerRadius(16)
                }
                .disabled(textToParse.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isParsing)
                .padding(.horizontal)
                
                Spacer()
            }
            .padding(.vertical)
            .navigationTitle("Parse SMS")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
            .alert("Parsing Error", isPresented: $showingErrorAlert) {
                Button("OK") { }
            } message: {
                Text(errorMessage)
            }
        }
    }
    
    private func parseText() {
        guard !textToParse.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            errorMessage = "Please enter some text to parse"
            showingErrorAlert = true
            return
        }
        
        isParsing = true
        
        let draft = appEnvironment.parserService.parse(text: textToParse)
        
        // Validate that we got at least some meaningful data
        if draft.amount == nil && draft.merchant == nil {
            isParsing = false
            errorMessage = "Could not extract expense information from the text. Please check the format and try again."
            showingErrorAlert = true
            return
        }
        
        isParsing = false
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            onParsed(draft)
        }
    }
}

struct WelcomeHeader: View {
    @State private var currentTime = Date()
    
    var greeting: String {
        let hour = Calendar.current.component(.hour, from: currentTime)
        switch hour {
        case 0..<12: return "Good Morning"
        case 12..<17: return "Good Afternoon"
        default: return "Good Evening"
        }
    }
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(greeting)
                    .font(.title2)
                    .fontWeight(.medium)
                    .foregroundColor(.secondary)
                
                Text("Welcome Back!")
                    .font(.largeTitle)
                    .fontWeight(.bold)
            }
            
            Spacer()
            
            Circle()
                .fill(
                    LinearGradient(
                        colors: [Color(red: 0.4, green: 0.8, blue: 0.2), Color(red: 0.2, green: 0.7, blue: 0.4)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 50, height: 50)
                .overlay(
                    Text("💰")
                        .font(.title2)
                )
        }
        .onAppear {
            currentTime = Date()
        }
    }
}