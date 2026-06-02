//
//  EditExpenseView.swift
//  SplitLogger
//

import SwiftUI
import CoreData

struct EditExpenseView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var appEnvironment: AppEnvironment
    
    @ObservedObject var expense: Expense
    
    @State private var amount: String = ""
    @State private var currency: String = "INR"
    @State private var merchant: String = ""
    @State private var note: String = ""
    @State private var category: String = "Other"
    @State private var paymentMethod: String = "Cash"
    @State private var isPersonal: Bool = true
    @State private var selectedDate = Date()
    @State private var showingAlert = false
    @State private var alertMessage = ""
    @State private var selectedCompanions: Set<CompanionSelection> = []
    @State private var showingCompanionSheet = false
    
    @StateObject private var companionService: CompanionService
    
    private let categories = ["Fast Food", "Groceries", "Healthy", "Drinks", "Transportation", "Shopping", "Entertainment", "Utilities", "Healthcare", "Other"]
    private let currencies = ["INR", "USD", "EUR"]
    private let paymentMethods = ["Cash", "Credit Card", "Debit Card", "UPI", "Bank Transfer", "Net Banking"]
    
    init(expense: Expense, viewContext: NSManagedObjectContext) {
        self.expense = expense
        self._companionService = StateObject(wrappedValue: CompanionService(viewContext: viewContext))
    }
    
    var body: some View {
        NavigationView {
            Form {
                Section("Expense Details") {
                    HStack {
                        Text("Amount")
                        Spacer()
                        TextField("0.00", text: $amount)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }
                    
                    Picker("Currency", selection: $currency) {
                        ForEach(currencies, id: \.self) { curr in
                            Text(curr).tag(curr)
                        }
                    }
                    
                    TextField("Merchant", text: $merchant)
                    TextField("Note", text: $note)
                    
                    Picker("Category", selection: $category) {
                        ForEach(categories, id: \.self) { cat in
                            Text(cat).tag(cat)
                        }
                    }
                    
                    Picker("Payment Method", selection: $paymentMethod) {
                        ForEach(paymentMethods, id: \.self) { method in
                            Text(method).tag(method)
                        }
                    }
                    
                    DatePicker("Date", selection: $selectedDate, displayedComponents: .date)
                    
                    Toggle("Personal Expense", isOn: $isPersonal)
                    
                    // Companions Selection
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("With Companions")
                                .font(.subheadline)
                                .fontWeight(.medium)
                            
                            Spacer()
                            
                            Button("Select") {
                                showingCompanionSheet = true
                            }
                            .font(.caption)
                            .foregroundColor(.blue)
                        }
                        
                        if !selectedCompanions.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(Array(selectedCompanions), id: \.id) { companionSelection in
                                        Text(companionSelection.displayName)
                                            .font(.caption)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 4)
                                            .background(Color.blue.opacity(0.2))
                                            .foregroundColor(.blue)
                                            .cornerRadius(8)
                                    }
                                }
                                .padding(.horizontal, 1)
                            }
                        } else {
                            Text("No companions selected")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
                
                if !isPersonal {
                    Section("Group Details") {
                        Text("Group expenses coming soon!")
                            .foregroundColor(.secondary)
                    }
                }
                
                Section("Metadata") {
                    HStack {
                        Text("Source")
                        Spacer()
                        Text(expense.source?.capitalized ?? "Manual")
                            .foregroundColor(.secondary)
                    }
                    
                    HStack {
                        Text("Created")
                        Spacer()
                        Text(expense.createdAt?.formatted(date: .abbreviated, time: .shortened) ?? "Unknown")
                            .foregroundColor(.secondary)
                    }
                    
                    if let updatedAt = expense.updatedAt {
                        HStack {
                            Text("Last Updated")
                            Spacer()
                            Text(updatedAt.formatted(date: .abbreviated, time: .shortened))
                                .foregroundColor(.secondary)
                        }
                    }
                }
            }
            .navigationTitle("Edit Expense")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") {
                        saveExpense()
                    }
                    .disabled(amount.isEmpty)
                }
            }
            .onAppear {
                loadExpenseData()
            }
            .alert("Error", isPresented: $showingAlert) {
                Button("OK") { }
            } message: {
                Text(alertMessage)
            }
            .sheet(isPresented: $showingCompanionSheet) {
                CompanionSelectionView(
                    selectedCompanions: $selectedCompanions,
                    companionService: companionService,
                    expenseAmount: Decimal(string: amount) ?? 0
                )
            }
        }
    }
    
    private func loadExpenseData() {
        amount = expense.amount?.description ?? ""
        currency = expense.currency ?? "INR"
        merchant = expense.merchant ?? ""
        note = expense.note ?? ""
        category = expense.category?.name ?? "Other"
        paymentMethod = expense.paymentMethod ?? "Cash"
        isPersonal = expense.isPersonal
        selectedDate = expense.createdAt ?? Date()
        
        // Load existing companions
        if let companions = expense.companions as? Set<Companion> {
            selectedCompanions = Set(companions.map { companion in
                CompanionSelection(companion: companion)
            })
        }
    }
    
    private func saveExpense() {
        guard let amountDecimal = Decimal(string: amount.replacingOccurrences(of: ",", with: "")) else {
            alertMessage = "Please enter a valid amount"
            showingAlert = true
            return
        }
        
        // Update expense
        expense.amount = amountDecimal as NSDecimalNumber
        expense.currency = currency
        expense.merchant = merchant.isEmpty ? nil : merchant
        expense.note = note.isEmpty ? nil : note
        expense.paymentMethod = paymentMethod
        expense.isPersonal = isPersonal
        expense.createdAt = selectedDate
        expense.updatedAt = Date()
        
        // Update category
        let categoryEntity = findOrCreateCategory(name: category)
        expense.category = categoryEntity
        
        // Update companions - first remove existing ones
        if let existingCompanions = expense.companions as? Set<Companion> {
            for companion in existingCompanions {
                expense.removeFromCompanions(companion)
            }
        }
        
        // Add new companions
        for companionSelection in selectedCompanions {
            expense.addToCompanions(companionSelection.companion)
            // Increment companion frequency
            companionService.incrementCompanionFrequency(companionSelection.companion)
        }
        
        // Update hash for deduplication
        let hash = appEnvironment.dedupService.computeHash(
            amount: amountDecimal,
            merchant: merchant.isEmpty ? nil : merchant,
            last4: expense.last4,
            date: selectedDate
        )
        expense.uniqueHash = hash
        
        do {
            try viewContext.save()
            dismiss()
        } catch {
            alertMessage = "Failed to save expense: \(error.localizedDescription)"
            showingAlert = true
        }
    }
    
    private func findOrCreateCategory(name: String) -> Category {
        let request: NSFetchRequest<Category> = Category.fetchRequest()
        request.predicate = NSPredicate(format: "name == %@", name)
        request.fetchLimit = 1
        
        if let existingCategory = try? viewContext.fetch(request).first {
            return existingCategory
        }
        
        // Create new category
        let newCategory = Category(context: viewContext)
        newCategory.id = UUID()
        newCategory.name = name
        
        return newCategory
    }
}
