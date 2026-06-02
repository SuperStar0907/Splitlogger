//
//  BudgetTrackingView.swift
//  SplitLogger
//

import SwiftUI
import CoreData

struct BudgetTrackingView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var appEnvironment: AppEnvironment
    
    @State private var selectedPeriod: BudgetPeriod = .monthly
    @State private var budgetStatuses: [BudgetStatus] = []
    @State private var showingEditBudget = false
    @State private var selectedBudgetStatus: BudgetStatus?
    
    @StateObject private var budgetService: BudgetService
    
    init() {
        self._budgetService = StateObject(wrappedValue: BudgetService(viewContext: PersistenceController.shared.container.viewContext))
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                LazyVStack(spacing: 16) {
                    // Period Selector
                    Picker("Budget Period", selection: $selectedPeriod) {
                        Text("Weekly").tag(BudgetPeriod.weekly)
                        Text("Monthly").tag(BudgetPeriod.monthly)
                        Text("Yearly").tag(BudgetPeriod.yearly)
                    }
                    .pickerStyle(SegmentedPickerStyle())
                    .padding(.horizontal)
                    
                    // Overview Card
                    BudgetOverviewCard(budgetStatuses: budgetStatuses)
                    
                    // Add/Edit Instructions
                    InstructionCard()
                    
                    // Category Budget Cards
                    ForEach(budgetStatuses.sorted(by: { $0.percentageUsed > $1.percentageUsed }), id: \.category) { status in
                        EditableBudgetCategoryCard(
                            status: status,
                            onEdit: {
                                selectedBudgetStatus = status
                                showingEditBudget = true
                            }
                        )
                        .padding(.horizontal)
                    }
                }
                .padding(.vertical)
            }
            .navigationTitle("Budget Tracking")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Add Category") {
                        selectedBudgetStatus = nil
                        showingEditBudget = true
                    }
                    .font(.subheadline)
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .onAppear {
                loadBudgetStatuses()
            }
            .onChange(of: selectedPeriod) {
                loadBudgetStatuses()
            }
            .sheet(isPresented: $showingEditBudget) {
                EditBudgetView(
                    budgetStatus: selectedBudgetStatus,
                    period: selectedPeriod,
                    budgetService: budgetService
                ) {
                    loadBudgetStatuses()
                }
            }
        }
    }
    
    private func loadBudgetStatuses() {
        budgetStatuses = budgetService.getAllBudgetStatuses(for: selectedPeriod)
    }
}

struct BudgetOverviewCard: View {
    let budgetStatuses: [BudgetStatus]
    
    private func colorForPercentage(_ percentage: Double) -> Color {
        if percentage >= 100 {
            return .red
        } else if percentage >= 80 {
            return .orange
        } else if percentage >= 60 {
            return .yellow
        } else {
            return .green
        }
    }
    
    var body: some View {
        VStack(spacing: 12) {
            Text("Budget Overview")
                .font(.headline)
            
            let totalBudget = budgetStatuses.reduce(Decimal.zero) { $0 + $1.budgetLimit }
            let totalSpent = budgetStatuses.reduce(Decimal.zero) { $0 + $1.spent }
            let overallPercentage = totalBudget > 0 ? Double(truncating: (totalSpent / totalBudget * 100) as NSNumber) : 0
            
            HStack(spacing: 20) {
                VStack {
                    Text("₹\(totalBudget.description)")
                        .font(.title2)
                        .fontWeight(.bold)
                    Text("Total Budget")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                VStack {
                    Text("₹\(totalSpent.description)")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(overallPercentage > 100 ? .red : .primary)
                    Text("Total Spent")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                VStack {
                    Text("\(overallPercentage, specifier: "%.1f")%")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(colorForPercentage(overallPercentage))
                    Text("Used")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            // Overall Progress Bar
            ProgressView(value: min(overallPercentage, 100), total: 100)
                .tint(colorForPercentage(overallPercentage))
                .scaleEffect(x: 1, y: 2, anchor: .center)
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.1), radius: 8, x: 0, y: 4)
        )
        .padding(.horizontal)
    }
}

struct InstructionCard: View {
    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "lightbulb.fill")
                    .foregroundColor(.blue)
                    .font(.title3)
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("Budget Management")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                    
                    Text("Tap any category to edit its budget amount. Tap 'Add Category' to create new budget categories.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.blue.opacity(0.1))
        )
        .padding(.horizontal)
    }
}

struct EditableBudgetCategoryCard: View {
    let status: BudgetStatus
    let onEdit: () -> Void
    
    private var statusColor: Color {
        switch status.status {
        case .healthy: return .green
        case .caution: return .yellow
        case .warning: return .orange
        case .overBudget: return .red
        }
    }
    
    var body: some View {
        Button(action: onEdit) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(status.category)
                        .font(.headline)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                    
                    Spacer()
                    
                    HStack(spacing: 8) {
                        Text(status.status.description)
                            .font(.caption)
                            .fontWeight(.medium)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(statusColor.opacity(0.2))
                            .foregroundColor(statusColor)
                            .cornerRadius(8)
                        
                        Image(systemName: "pencil")
                            .font(.caption)
                            .foregroundColor(.blue)
                    }
                }
                
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("₹\(status.spent.description) of ₹\(status.budgetLimit.description)")
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(.primary)
                        
                        Text("\(status.percentageUsed, specifier: "%.1f")% used")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    Spacer()
                    
                    if status.remaining >= 0 {
                        VStack(alignment: .trailing, spacing: 4) {
                            Text("₹\(status.remaining.description)")
                                .font(.subheadline)
                                .fontWeight(.medium)
                                .foregroundColor(.green)
                            
                            Text("remaining")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    } else {
                        VStack(alignment: .trailing, spacing: 4) {
                            Text("₹\(abs(status.remaining).description)")
                                .font(.subheadline)
                                .fontWeight(.medium)
                                .foregroundColor(.red)
                            
                            Text("over budget")
                                .font(.caption)
                                .foregroundColor(.red)
                        }
                    }
                }
                
                // Progress Bar
                ProgressView(value: min(status.percentageUsed, 100), total: 100)
                    .tint(statusColor)
                    .scaleEffect(x: 1, y: 1.5, anchor: .center)
                
                if status.daysLeft > 0 {
                    Text("\(status.daysLeft) days left in period")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(.systemBackground))
                    .shadow(color: .black.opacity(0.08), radius: 6, x: 0, y: 3)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
}

struct EditBudgetView: View {
    @Environment(\.dismiss) private var dismiss
    let budgetStatus: BudgetStatus?
    let period: BudgetPeriod
    let budgetService: BudgetService
    let onComplete: () -> Void
    
    @State private var selectedCategory: String
    @State private var budgetAmount: String
    @State private var showingAlert = false
    @State private var alertMessage = ""
    
    private let categories = ["Fast Food", "Groceries", "Healthy", "Drinks", "Transportation", "Shopping", "Entertainment", "Utilities", "Healthcare", "Other"]
    
    init(budgetStatus: BudgetStatus?, period: BudgetPeriod, budgetService: BudgetService, onComplete: @escaping () -> Void) {
        self.budgetStatus = budgetStatus
        self.period = period
        self.budgetService = budgetService
        self.onComplete = onComplete
        
        if let status = budgetStatus {
            self._selectedCategory = State(initialValue: status.category)
            self._budgetAmount = State(initialValue: String(format: "%.0f", Double(truncating: status.budgetLimit as NSNumber)))
        } else {
            self._selectedCategory = State(initialValue: categories.first ?? "Other")
            self._budgetAmount = State(initialValue: "2000")
        }
    }
    
    var body: some View {
        NavigationView {
            Form {
                Section("Budget Details") {
                    if budgetStatus == nil {
                        Picker("Category", selection: $selectedCategory) {
                            ForEach(categories, id: \.self) { category in
                                Text(category).tag(category)
                            }
                        }
                    } else {
                        HStack {
                            Text("Category")
                            Spacer()
                            Text(selectedCategory)
                                .foregroundColor(.secondary)
                        }
                    }
                    
                    HStack {
                        Text("Budget Amount")
                        Spacer()
                        TextField("Amount", text: $budgetAmount)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                    }
                    
                    HStack {
                        Text("Period")
                        Spacer()
                        Text(period.rawValue.capitalized)
                            .foregroundColor(.secondary)
                    }
                }
                
                if let status = budgetStatus {
                    Section("Current Status") {
                        HStack {
                            Text("Amount Spent")
                            Spacer()
                            Text("₹\(status.spent.description)")
                                .foregroundColor(.secondary)
                        }
                        
                        HStack {
                            Text("Percentage Used")
                            Spacer()
                            Text("\(status.percentageUsed, specifier: "%.1f")%")
                                .foregroundColor(.secondary)
                        }
                    }
                }
            }
            .navigationTitle(budgetStatus == nil ? "Add Budget" : "Edit Budget")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") {
                        saveBudget()
                    }
                    .disabled(budgetAmount.isEmpty)
                }
            }
            .alert("Error", isPresented: $showingAlert) {
                Button("OK") { }
            } message: {
                Text(alertMessage)
            }
        }
    }
    
    private func saveBudget() {
        guard let amount = Decimal(string: budgetAmount), amount > 0 else {
            alertMessage = "Please enter a valid amount greater than 0"
            showingAlert = true
            return
        }
        
        if let existingBudget = budgetService.budgets.first(where: { 
            $0.category == selectedCategory && $0.period == period.rawValue 
        }) {
            budgetService.updateBudget(existingBudget, amount: amount)
        } else {
            budgetService.createBudget(category: selectedCategory, amount: amount, period: period)
        }
        
        onComplete()
        dismiss()
    }
}