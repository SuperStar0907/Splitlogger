//
//  ExpenseSearchView.swift
//  SplitLogger
//

import SwiftUI
import CoreData

struct ExpenseSearchView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var appEnvironment: AppEnvironment
    
    @State private var searchText = ""
    @State private var selectedCategory = "All"
    @State private var selectedTimeframe: TimeframeMini = .allTime
    @State private var amountRange: ClosedRange<Double> = 0...10000
    @State private var showingFilters = false
    @State private var showingErrorAlert = false
    @State private var errorMessage = ""
    
    private let categories = ["All", "Fast Food", "Groceries", "Healthy", "Drinks", "Transportation", "Shopping", "Entertainment", "Utilities", "Healthcare", "Other"]
    
    enum TimeframeMini: String, CaseIterable {
        case lastWeek = "Last Week"
        case lastMonth = "Last Month" 
        case last3Months = "Last 3 Months"
        case allTime = "All Time"
    }
    
    var filteredExpenses: [Expense] {
        let request: NSFetchRequest<Expense> = Expense.fetchRequest()
        var predicates: [NSPredicate] = []
        
        // Show all expenses (both personal and shared)
        // predicates.append(NSPredicate(format: "TRUEPREDICATE"))
        
        // Text search
        if !searchText.isEmpty {
            let searchPredicate = NSPredicate(format: 
                "merchant CONTAINS[cd] %@ OR note CONTAINS[cd] %@ OR rawText CONTAINS[cd] %@",
                searchText, searchText, searchText
            )
            predicates.append(searchPredicate)
        }
        
        // Category filter
        if selectedCategory != "All" {
            predicates.append(NSPredicate(format: "category.name == %@", selectedCategory))
        }
        
        // Time filter
        if let startDate = getStartDate() {
            predicates.append(NSPredicate(format: "createdAt >= %@", startDate as NSDate))
        }
        
        // Amount range filter
        predicates.append(NSPredicate(format: "amount >= %@ AND amount <= %@", 
                                    NSDecimalNumber(value: amountRange.lowerBound),
                                    NSDecimalNumber(value: amountRange.upperBound)))
        
        request.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: predicates)
        request.sortDescriptors = [NSSortDescriptor(keyPath: \Expense.createdAt, ascending: false)]
        request.fetchLimit = 100
        
        do {
            return try viewContext.fetch(request)
        } catch {
            print("Error fetching filtered expenses: \(error)")
            DispatchQueue.main.async {
                errorMessage = "Failed to load expenses: \(error.localizedDescription)"
                showingErrorAlert = true
            }
            return []
        }
    }
    
    private func getStartDate() -> Date? {
        let calendar = Calendar.current
        let now = Date()
        
        switch selectedTimeframe {
        case .lastWeek:
            return calendar.date(byAdding: .weekOfYear, value: -1, to: now)
        case .lastMonth:
            return calendar.date(byAdding: .month, value: -1, to: now)
        case .last3Months:
            return calendar.date(byAdding: .month, value: -3, to: now)
        case .allTime:
            return nil
        }
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                LazyVStack(spacing: 20) {
                    // Header Card
                    VStack(spacing: 16) {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Search Expenses")
                                    .font(.title2)
                                    .fontWeight(.bold)
                                
                                Text("\(filteredExpenses.count) expenses found")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            }
                            
                            Spacer()
                            
                            Button(action: { showingFilters.toggle() }) {
                                Image(systemName: showingFilters ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                                    .font(.title2)
                                    .foregroundStyle(
                                        LinearGradient(
                                            colors: [Color(red: 0.4, green: 0.8, blue: 0.2), Color(red: 0.2, green: 0.7, blue: 0.4)],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                            }
                        }
                        
                        // Modern Search Bar
                        HStack {
                            Image(systemName: "magnifyingglass")
                                .foregroundColor(.secondary)
                            
                            TextField("Search by merchant, note, or amount...", text: $searchText)
                                .textFieldStyle(.plain)
                            
                            if !searchText.isEmpty {
                                Button(action: { searchText = "" }) {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                        .padding(16)
                        .background(Color(.systemGray6).opacity(0.8))
                        .cornerRadius(16)
                    }
                    .padding(20)
                    .background(
                        RoundedRectangle(cornerRadius: 20)
                            .fill(Color(.systemBackground))
                            .shadow(color: .black.opacity(0.1), radius: 10, x: 0, y: 5)
                    )
                    .padding(.horizontal)
                    
                    // Modern Filters Card
                    if showingFilters {
                        VStack(spacing: 20) {
                            HStack {
                                Text("Filters")
                                    .font(.title2)
                                    .fontWeight(.bold)
                                
                                Spacer()
                                
                                Button("Clear All") {
                                    selectedCategory = "All"
                                    selectedTimeframe = .allTime
                                    amountRange = 0...10000
                                }
                                .font(.subheadline)
                                .foregroundColor(Color(red: 0.4, green: 0.8, blue: 0.2))
                            }
                            
                            // Category Filter
                            VStack(alignment: .leading, spacing: 12) {
                                Text("Category")
                                    .font(.headline)
                                    .fontWeight(.medium)
                                
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 12) {
                                        ForEach(categories, id: \.self) { category in
                                            CategoryFilterChip(
                                                category: category,
                                                isSelected: selectedCategory == category,
                                                onTap: { selectedCategory = category }
                                            )
                                        }
                                    }
                                    .padding(.horizontal)
                                }
                            }
                            
                            // Time Filter
                            VStack(alignment: .leading, spacing: 12) {
                                Text("Time Period")
                                    .font(.headline)
                                    .fontWeight(.medium)
                                
                                Picker("Time Period", selection: $selectedTimeframe) {
                                    ForEach(TimeframeMini.allCases, id: \.self) { timeframe in
                                        Text(timeframe.rawValue).tag(timeframe)
                                    }
                                }
                                .pickerStyle(SegmentedPickerStyle())
                            }
                            
                            // Amount Range
                            VStack(alignment: .leading, spacing: 12) {
                                Text("Amount Range")
                                    .font(.headline)
                                    .fontWeight(.medium)
                                
                                HStack {
                                    Text("₹\(Int(amountRange.lowerBound))")
                                        .font(.subheadline)
                                        .fontWeight(.medium)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .background(Color(red: 0.4, green: 0.8, blue: 0.2).opacity(0.2))
                                        .cornerRadius(8)
                                    
                                    Spacer()
                                    
                                    Text("₹\(Int(amountRange.upperBound))")
                                        .font(.subheadline)
                                        .fontWeight(.medium)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .background(Color(red: 0.4, green: 0.8, blue: 0.2).opacity(0.2))
                                        .cornerRadius(8)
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
                    
                    // Modern Results Section
                    VStack(alignment: .leading, spacing: 16) {
                        if filteredExpenses.isEmpty {
                            VStack(spacing: 20) {
                                Image(systemName: "magnifyingglass.circle")
                                    .font(.system(size: 64))
                                    .foregroundStyle(
                                        LinearGradient(
                                            colors: [Color(red: 0.4, green: 0.8, blue: 0.2), Color(red: 0.2, green: 0.7, blue: 0.4)],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                
                                VStack(spacing: 8) {
                                    Text("No expenses found")
                                        .font(.title2)
                                        .fontWeight(.bold)
                                    
                                    Text("Try adjusting your search criteria or filters")
                                        .font(.subheadline)
                                        .foregroundColor(.secondary)
                                        .multilineTextAlignment(.center)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .padding(40)
                            .background(
                                RoundedRectangle(cornerRadius: 20)
                                    .fill(Color(.systemBackground))
                                    .shadow(color: .black.opacity(0.1), radius: 10, x: 0, y: 5)
                            )
                            .padding(.horizontal)
                        } else {
                            LazyVStack(spacing: 12) {
                                ForEach(filteredExpenses, id: \.objectID) { expense in
                                    NavigationLink(destination: ExpenseDetailView(expense: expense)) {
                                        ModernExpenseSearchRow(expense: expense)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal)
                        }
                    }
                    .padding(.bottom)
                }
            }
            .background(
                LinearGradient(
                    colors: [Color(.systemBackground), Color(.systemGray6).opacity(0.3)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .navigationTitle("Search Expenses")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .font(.headline)
                    .fontWeight(.medium)
                    .foregroundColor(Color(red: 0.4, green: 0.8, blue: 0.2))
                }
            }
            .alert("Search Error", isPresented: $showingErrorAlert) {
                Button("OK") { }
            } message: {
                Text(errorMessage)
            }
        }
    }
}

struct CategoryFilterChip: View {
    let category: String
    let isSelected: Bool
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 6) {
                Image(systemName: categoryIcon(for: category))
                    .font(.caption)
                
                Text(category)
                    .font(.subheadline)
                    .fontWeight(.medium)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 20)
                    .fill(isSelected ? Color(red: 0.4, green: 0.8, blue: 0.2) : Color(.systemGray6))
            )
            .foregroundColor(isSelected ? .white : .primary)
        }
        .animation(.easeInOut(duration: 0.2), value: isSelected)
    }
    
    private func categoryIcon(for category: String) -> String {
        switch category {
        case "All": return "tag"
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

struct ModernExpenseSearchRow: View {
    let expense: Expense
    
    var categoryColor: Color {
        let colors: [Color] = [
            Color(red: 0.4, green: 0.8, blue: 0.2),
            Color(red: 0.2, green: 0.7, blue: 0.4),
            Color(red: 0.1, green: 0.6, blue: 0.5),
            .orange,
            .purple,
            .pink,
            .blue,
            .indigo
        ]
        let categoryName = expense.category?.name ?? "Other"
        let index = abs(categoryName.hashValue) % colors.count
        return colors[index]
    }
    
    var body: some View {
        HStack(spacing: 16) {
            // Category Icon
            Circle()
                .fill(categoryColor.opacity(0.2))
                .frame(width: 48, height: 48)
                .overlay(
                    Image(systemName: categoryIcon(for: expense.category?.name))
                        .font(.title3)
                        .foregroundColor(categoryColor)
                )
            
            // Expense Details
            VStack(alignment: .leading, spacing: 6) {
                Text(expense.merchant ?? "Unknown Merchant")
                    .font(.headline)
                    .fontWeight(.medium)
                    .lineLimit(1)
                
                HStack(spacing: 8) {
                    Text(expense.category?.name ?? "Uncategorized")
                        .font(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(categoryColor.opacity(0.2))
                        .foregroundColor(categoryColor)
                        .cornerRadius(8)
                    
                    if let date = expense.createdAt {
                        Text(date.formatted(.relative(presentation: .named)))
                            .font(.caption)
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
                        .padding(.vertical, 2)
                        .background(Color.blue.opacity(0.2))
                        .foregroundColor(.blue)
                        .cornerRadius(6)
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.08), radius: 8, x: 0, y: 4)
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