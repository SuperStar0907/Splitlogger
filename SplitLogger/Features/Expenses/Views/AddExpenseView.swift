//
//  AddExpenseView.swift
//  SplitLogger
//

import SwiftUI
import CoreData

struct AddExpenseView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var appEnvironment: AppEnvironment
    
    @State private var amount: String = ""
    @State private var currency: String = "INR"
    @State private var merchant: String = ""
    @State private var note: String = ""
    @State private var category: String = "Other"
    @State private var paymentMethod: String = "Cash"
    @State private var isPersonal: Bool = true
    @State private var selectedDate = Date()
    @State private var showingAlert = false
    @State private var showingDuplicateAlert = false
    @State private var alertMessage = ""
    @State private var pendingExpenseData: (amountDecimal: Decimal, category: String)? = nil
    @State private var selectedCompanions: Set<CompanionSelection> = []
    @State private var showingCompanionSheet = false
    @State private var isSaving = false
    @State private var showingErrorAlert = false
    @State private var errorMessage = ""
    
    @StateObject private var companionService: CompanionService
    
    let draftExpense: ExpenseDraft?
    
    private let categories = ["Fast Food", "Groceries", "Healthy", "Drinks", "Transportation", "Shopping", "Entertainment", "Utilities", "Healthcare", "Other"]
    private let currencies = ["INR", "USD", "EUR"]
    private let paymentMethods = ["Cash", "Credit Card", "Debit Card", "UPI", "Bank Transfer", "Net Banking"]
    
    init(draftExpense: ExpenseDraft? = nil, viewContext: NSManagedObjectContext) {
        self.draftExpense = draftExpense
        self._companionService = StateObject(wrappedValue: CompanionService(viewContext: viewContext))
    }
    
    // Extract complex gradient to avoid compiler type-checking issues
    private var headerGradient: LinearGradient {
        LinearGradient(
            colors: [Color(red: 0.4, green: 0.8, blue: 0.2), Color(red: 0.2, green: 0.7, blue: 0.4)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
    
    // Break down complex view into smaller components
    private var headerCard: some View {
        VStack(spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Add New Expense")
                        .font(.title2)
                        .fontWeight(.bold)
                    
                    Text("Track your spending")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                Circle()
                    .fill(headerGradient)
                    .frame(width: 50, height: 50)
                    .overlay(
                        Text("₹")
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundColor(.white)
                    )
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.1), radius: 10, x: 0, y: 5)
        )
        .padding(.horizontal)
    }
    
    private var amountCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Amount & Currency")
                .font(.headline)
                .fontWeight(.bold)
            
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Amount")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                    
                    TextField("0.00", text: $amount)
                        .keyboardType(.decimalPad)
                        .font(.title)
                        .fontWeight(.bold)
                        .padding(16)
                        .background(Color(.systemGray6).opacity(0.5))
                        .cornerRadius(12)
                }
                
                VStack(alignment: .leading, spacing: 8) {
                    Text("Currency")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                    
                    Picker("Currency", selection: $currency) {
                        ForEach(currencies, id: \.self) { curr in
                            Text(curr).tag(curr)
                        }
                    }
                    .pickerStyle(.menu)
                    .padding(16)
                    .background(Color(.systemGray6).opacity(0.5))
                    .cornerRadius(12)
                }
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.1), radius: 10, x: 0, y: 5)
        )
        .padding(.horizontal)
    }
    
    private var detailsCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Expense Details")
                .font(.headline)
                .fontWeight(.bold)
            
            VStack(spacing: 16) {
                ModernInputField(
                    title: "Merchant",
                    text: $merchant,
                    placeholder: "Where did you spend?",
                    icon: "building.2"
                )
                
                ModernInputField(
                    title: "Note",
                    text: $note,
                    placeholder: "Add a note (optional)",
                    icon: "note.text"
                )
                
                categoryPicker
                paymentMethodPicker
                datePicker
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.1), radius: 10, x: 0, y: 5)
        )
        .padding(.horizontal)
    }
    
    private var categoryPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "tag")
                    .foregroundColor(Color(red: 0.4, green: 0.8, blue: 0.2))
                Text("Category")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.secondary)
            }
            
            Picker("Category", selection: $category) {
                ForEach(categories, id: \.self) { cat in
                    HStack {
                        Image(systemName: categoryIcon(for: cat))
                        Text(cat)
                    }.tag(cat)
                }
            }
            .pickerStyle(.menu)
            .padding(16)
            .background(Color(.systemGray6).opacity(0.5))
            .cornerRadius(12)
        }
    }
    
    private var paymentMethodPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "creditcard")
                    .foregroundColor(Color(red: 0.4, green: 0.8, blue: 0.2))
                Text("Payment Method")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.secondary)
            }
            
            Picker("Payment Method", selection: $paymentMethod) {
                ForEach(paymentMethods, id: \.self) { method in
                    Text(method).tag(method)
                }
            }
            .pickerStyle(.menu)
            .padding(16)
            .background(Color(.systemGray6).opacity(0.5))
            .cornerRadius(12)
        }
    }
    
    private var datePicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "calendar")
                    .foregroundColor(Color(red: 0.4, green: 0.8, blue: 0.2))
                Text("Date")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.secondary)
            }
            
            DatePicker("Date", selection: $selectedDate, displayedComponents: .date)
                .datePickerStyle(.compact)
                .padding(16)
                .background(Color(.systemGray6).opacity(0.5))
                .cornerRadius(12)
        }
    }
    
    private var companionsCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Companions")
                    .font(.headline)
                    .fontWeight(.bold)
                
                Spacer()
                
                Button("Select") {
                    showingCompanionSheet = true
                }
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(Color(red: 0.4, green: 0.8, blue: 0.2))
            }
            
            HStack {
                Image(systemName: "person.2")
                    .foregroundColor(Color(red: 0.4, green: 0.8, blue: 0.2))
                Text("Who was with you?")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            
            companionsList
            
            Toggle("Personal Expense", isOn: $isPersonal)
                .toggleStyle(SwitchToggleStyle(tint: Color(red: 0.4, green: 0.8, blue: 0.2)))
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.1), radius: 10, x: 0, y: 5)
        )
        .padding(.horizontal)
    }
    
    @ViewBuilder
    private var companionsList: some View {
        if !selectedCompanions.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(Array(selectedCompanions), id: \.id) { companionSelection in
                        CompanionChip(companion: companionSelection)
                    }
                }
                .padding(.horizontal, 4)
            }
        } else {
            Text("No companions selected")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .padding(16)
                .frame(maxWidth: .infinity)
                .background(Color(.systemGray6).opacity(0.5))
                .cornerRadius(12)
        }
    }
    
    private var saveButton: some View {
        Button(action: saveExpense) {
            HStack {
                if isSaving {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                        .scaleEffect(0.8)
                    Text("Saving...")
                } else {
                    Image(systemName: "checkmark.circle.fill")
                    Text("Save Expense")
                }
            }
            .font(.headline)
            .fontWeight(.medium)
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding(18)
            .background(saveButtonGradient)
            .cornerRadius(16)
        }
        .disabled(amount.isEmpty || isSaving)
        .padding(.horizontal)
        .padding(.bottom)
    }
    
    private var saveButtonGradient: LinearGradient {
        LinearGradient(
            colors: (amount.isEmpty || isSaving) ? [Color.gray] : [Color(red: 0.4, green: 0.8, blue: 0.2), Color(red: 0.2, green: 0.7, blue: 0.4)],
            startPoint: .leading,
            endPoint: .trailing
        )
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                LazyVStack(spacing: 24) {
                    // Header Card
                    headerCard
                    
                    // Amount Card
                    amountCard
                    
                    // Details Card
                    detailsCard
                    
                    // Companions Card
                    companionsCard
                    
                    // Save Button
                    saveButton
                }
            }
            .background(
                LinearGradient(
                    colors: [Color(.systemBackground), Color(.systemGray6).opacity(0.3)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .navigationTitle("Add Expense")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .font(.headline)
                    .fontWeight(.medium)
                    .foregroundColor(.red)
                }
            }
            .onAppear {
                prefillFromDraft()
            }
            .alert("Error", isPresented: $showingAlert) {
                Button("OK") { }
            } message: {
                Text(alertMessage)
            }
            .alert("Potential Duplicate", isPresented: $showingDuplicateAlert) {
                Button("Cancel", role: .cancel) { 
                    pendingExpenseData = nil
                }
                Button("Save Anyway") {
                    if let data = pendingExpenseData {
                        isSaving = true
                        performSave(amountDecimal: data.amountDecimal, category: data.category)
                    }
                    pendingExpenseData = nil
                }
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
    
    private func prefillFromDraft() {
        guard let draft = draftExpense else {
            return
        }

        if let draftAmount = draft.amount {
            let formattedAmount = String(format: "%.2f", Double(truncating: draftAmount as NSNumber))
            amount = formattedAmount
        }
        if let draftCurrency = draft.currency {
            currency = draftCurrency
        }
        merchant = draft.merchant ?? ""
        note = draft.note ?? ""
        selectedDate = draft.date

        // Use payment method from draft if available
        if let draftPaymentMethod = draft.paymentMethod {
            paymentMethod = draftPaymentMethod
        }

        // Use category from draft if available, otherwise auto-classify
        if let draftCategory = draft.category {
            category = draftCategory
        } else {
            let classifiedCategory = appEnvironment.categoryClassifier.classifyExpense(
                merchant: draft.merchant,
                note: draft.note
            )
            category = classifiedCategory
        }
    }
    
    private func saveExpense() {
        // Disable save button and show loading
        isSaving = true

        guard let amountDecimal = Decimal(string: amount.replacingOccurrences(of: ",", with: "")) else {
            isSaving = false
            alertMessage = "Please enter a valid amount"
            showingAlert = true
            return
        }

        // Store the category for later use
        let finalCategory = category

        // Check for duplicates
        let draft = ExpenseDraft(
            amount: amountDecimal,
            currency: currency,
            merchant: merchant.isEmpty ? nil : merchant,
            note: note.isEmpty ? nil : note,
            date: selectedDate,
            source: "manual",
            rawText: "Manual entry: \(merchant) - \(amount)"
        )

        if appEnvironment.dedupService.checkAndMarkDuplicate(draft, in: viewContext) {
            isSaving = false
            // Store the data for potential save
            pendingExpenseData = (amountDecimal: amountDecimal, category: finalCategory)
            alertMessage = "This expense might be a duplicate. Do you want to save it anyway?"
            showingDuplicateAlert = true
            return
        }

        // Save the expense directly
        performSave(amountDecimal: amountDecimal, category: finalCategory)
    }
    
    private func performSave(amountDecimal: Decimal, category: String) {
        // Create expense
        let expense = Expense(context: viewContext)
        expense.id = UUID()
        expense.amount = amountDecimal as NSDecimalNumber
        expense.currency = currency
        expense.merchant = merchant.isEmpty ? nil : merchant
        expense.note = note.isEmpty ? nil : note
        expense.createdAt = selectedDate
        expense.updatedAt = Date()
        expense.source = draftExpense?.source ?? "manual"
        expense.status = "posted"
        expense.isPersonal = isPersonal
        expense.rawText = draftExpense?.rawText
        expense.paymentMethod = paymentMethod

        // Create category if needed and link
        let categoryEntity = findOrCreateCategory(name: category)
        expense.category = categoryEntity

        // Create hash for deduplication
        let hash = appEnvironment.dedupService.computeHash(
            amount: amountDecimal,
            merchant: merchant.isEmpty ? nil : merchant,
            last4: draftExpense?.last4,
            date: selectedDate
        )
        expense.uniqueHash = hash

        // Add companions to expense
        for companionSelection in selectedCompanions {
            expense.addToCompanions(companionSelection.companion)
            // Increment companion frequency
            companionService.incrementCompanionFrequency(companionSelection.companion)
        }

        do {
            try viewContext.save()
            isSaving = false
            dismiss()
        } catch {
            isSaving = false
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
    
    private func categoryIcon(for category: String) -> String {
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

struct ModernInputField: View {
    let title: String
    @Binding var text: String
    let placeholder: String
    let icon: String
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: icon)
                    .foregroundColor(Color(red: 0.4, green: 0.8, blue: 0.2))
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.secondary)
            }
            
            TextField(placeholder, text: $text)
                .padding(16)
                .background(Color(.systemGray6).opacity(0.5))
                .cornerRadius(12)
        }
    }
}

struct CompanionChip: View {
    let companion: CompanionSelection
    
    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(Color(red: 0.4, green: 0.8, blue: 0.2).opacity(0.2))
                .frame(width: 24, height: 24)
                .overlay(
                    Text(String(companion.displayName.prefix(1)).uppercased())
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundColor(Color(red: 0.4, green: 0.8, blue: 0.2))
                )
            
            Text(companion.displayName)
                .font(.subheadline)
                .fontWeight(.medium)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(red: 0.4, green: 0.8, blue: 0.2).opacity(0.2))
        .foregroundColor(Color(red: 0.4, green: 0.8, blue: 0.2))
        .cornerRadius(20)
    }
}

#Preview {
    AddExpenseView(viewContext: PersistenceController.preview.container.viewContext)
        .environmentObject(AppEnvironment.shared)
        .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
}