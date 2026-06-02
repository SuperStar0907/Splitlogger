//
//  ExpenseDetailView.swift
//  SplitLogger
//

import SwiftUI
import CoreData

struct ExpenseDetailView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var appEnvironment: AppEnvironment
    
    @ObservedObject var expense: Expense
    @State private var showingEditSheet = false
    @State private var showingDeleteAlert = false
    
    // Computed properties to break down complex expressions
    private var amountGradient: LinearGradient {
        LinearGradient(
            colors: [Color(red: 0.4, green: 0.8, blue: 0.2), Color(red: 0.2, green: 0.7, blue: 0.4)],
            startPoint: .leading,
            endPoint: .trailing
        )
    }
    
    private var editButtonGradient: LinearGradient {
        LinearGradient(
            colors: [Color(red: 0.4, green: 0.8, blue: 0.2), Color(red: 0.2, green: 0.7, blue: 0.4)],
            startPoint: .leading,
            endPoint: .trailing
        )
    }
    
    private var deleteButtonGradient: LinearGradient {
        LinearGradient(
            colors: [.red, .red.opacity(0.8)],
            startPoint: .leading,
            endPoint: .trailing
        )
    }
    
    private var backgroundGradient: LinearGradient {
        LinearGradient(
            colors: [Color(.systemBackground), Color(.systemGray6).opacity(0.3)],
            startPoint: .top,
            endPoint: .bottom
        )
    }
    
    var body: some View {
        ScrollView {
            LazyVStack(spacing: 24) {
                heroAmountCard
                detailsCard
                rawTextCard
                actionButtons
            }
        }
        .background(backgroundGradient)
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingEditSheet) {
            EditExpenseView(expense: expense, viewContext: viewContext)
                .environmentObject(appEnvironment)
                .environment(\.managedObjectContext, viewContext)
        }
        .alert("Delete Expense", isPresented: $showingDeleteAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Delete", role: .destructive) {
                deleteExpense()
            }
        } message: {
            Text("Are you sure you want to delete this expense? This action cannot be undone.")
        }
    }
    
    // MARK: - View Components
    
    private var heroAmountCard: some View {
        VStack(spacing: 20) {
            amountDisplay
            categoryBadges
        }
        .padding(24)
        .background(
            RoundedRectangle(cornerRadius: 24)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.1), radius: 15, x: 0, y: 8)
        )
        .padding(.horizontal)
    }
    
    private var amountDisplay: some View {
        VStack(spacing: 12) {
            Text("₹\(expense.amount?.description ?? "0")")
                .font(.system(size: 48, weight: .bold, design: .rounded))
                .foregroundStyle(amountGradient)
            
            Text(expense.merchant ?? "Unknown Merchant")
                .font(.title2)
                .fontWeight(.bold)
                .foregroundColor(.primary)
            
            if let date = expense.createdAt {
                Text(date.formatted(date: .complete, time: .shortened))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
        }
    }
    
    private var categoryBadges: some View {
        HStack(spacing: 12) {
            CategoryBadge(
                categoryName: expense.category?.name ?? "Uncategorized",
                icon: categoryIcon(for: expense.category?.name)
            )
            
            if let source = expense.source, source != "manual" {
                SourceBadge(source: source)
            }
        }
    }
    
    private var detailsCard: some View {
        VStack(alignment: .leading, spacing: 20) {
            detailsHeader
            detailsContent
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.1), radius: 10, x: 0, y: 5)
        )
        .padding(.horizontal)
    }
    
    private var detailsHeader: some View {
        HStack {
            Text("Expense Details")
                .font(.title2)
                .fontWeight(.bold)
            
            Spacer()
            
            StatusIndicator(status: expense.status?.capitalized ?? "Posted")
        }
    }
    
    private var detailsContent: some View {
        VStack(spacing: 16) {
            ModernDetailRow(
                title: "Currency",
                value: expense.currency ?? "INR",
                icon: "dollarsign.circle",
                color: Color(red: 0.4, green: 0.8, blue: 0.2)
            )
            
            if let paymentMethod = expense.paymentMethod {
                ModernDetailRow(
                    title: "Payment Method",
                    value: paymentMethod,
                    icon: "creditcard",
                    color: .blue
                )
            }
            
            ModernDetailRow(
                title: "Source",
                value: expense.source?.capitalized ?? "Manual",
                icon: "info.circle",
                color: .orange
            )
            
            if let note = expense.note, !note.isEmpty {
                ModernDetailRow(
                    title: "Note",
                    value: note,
                    icon: "note.text",
                    color: .purple,
                    isMultiline: true
                )
            }
            
            companionsSection
        }
    }
    
    @ViewBuilder
    private var companionsSection: some View {
        if let companions = expense.companions, companions.count > 0 {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: "person.2.fill")
                        .foregroundColor(.pink)
                    Text("Companions")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                }
                
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(companions.allObjects as! [Companion], id: \.objectID) { companion in
                            CompanionTag(companion: companion)
                        }
                    }
                    .padding(.horizontal, 4)
                }
            }
        }
    }
    
    @ViewBuilder
    private var rawTextCard: some View {
        if let rawText = expense.rawText,
           !rawText.isEmpty,
           rawText != "Manual entry: \(expense.merchant ?? "") - \(expense.amount?.description ?? "")" {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Image(systemName: "doc.text.fill")
                        .foregroundColor(.indigo)
                    Text("Original Text")
                        .font(.headline)
                        .fontWeight(.bold)
                }
                
                Text(rawText)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .padding(16)
                    .background(Color(.systemGray6).opacity(0.5))
                    .cornerRadius(12)
            }
            .padding(20)
            .background(
                RoundedRectangle(cornerRadius: 20)
                    .fill(Color(.systemBackground))
                    .shadow(color: .black.opacity(0.1), radius: 10, x: 0, y: 5)
            )
            .padding(.horizontal)
        }
    }
    
    private var actionButtons: some View {
        VStack(spacing: 12) {
            editButton
            deleteButton
        }
        .padding(.horizontal)
        .padding(.bottom)
    }
    
    private var editButton: some View {
        Button(action: { showingEditSheet = true }) {
            HStack {
                Image(systemName: "pencil.circle.fill")
                Text("Edit Expense")
            }
            .font(.headline)
            .fontWeight(.medium)
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding(16)
            .background(editButtonGradient)
            .cornerRadius(16)
        }
    }
    
    private var deleteButton: some View {
        Button(action: { showingDeleteAlert = true }) {
            HStack {
                Image(systemName: "trash.circle.fill")
                Text("Delete Expense")
            }
            .font(.headline)
            .fontWeight(.medium)
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding(16)
            .background(deleteButtonGradient)
            .cornerRadius(16)
        }
    }
    
    private func deleteExpense() {
        viewContext.delete(expense)
        
        do {
            try viewContext.save()
            dismiss()
        } catch {
            print("Error deleting expense: \(error)")
        }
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

struct CategoryBadge: View {
    let categoryName: String
    let icon: String
    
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
        let index = abs(categoryName.hashValue) % colors.count
        return colors[index]
    }
    
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.subheadline)
            Text(categoryName)
                .font(.subheadline)
                .fontWeight(.medium)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(categoryColor.opacity(0.2))
        .foregroundColor(categoryColor)
        .cornerRadius(20)
    }
}

struct SourceBadge: View {
    let source: String
    
    var body: some View {
        Text(source.capitalized)
            .font(.caption)
            .fontWeight(.medium)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color.blue.opacity(0.2))
            .foregroundColor(.blue)
            .cornerRadius(16)
    }
}

struct StatusIndicator: View {
    let status: String
    
    var statusColor: Color {
        switch status.lowercased() {
        case "posted": return .green
        case "pending": return .orange
        case "failed": return .red
        default: return .gray
        }
    }
    
    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(statusColor)
                .frame(width: 8, height: 8)
            
            Text(status)
                .font(.caption)
                .fontWeight(.medium)
                .foregroundColor(statusColor)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(statusColor.opacity(0.1))
        .cornerRadius(12)
    }
}

struct ModernDetailRow: View {
    let title: String
    let value: String
    let icon: String
    let color: Color
    var isMultiline: Bool = false
    
    var body: some View {
        HStack(alignment: isMultiline ? .top : .center, spacing: 16) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .foregroundColor(color)
                    .frame(width: 20)
                
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.secondary)
            }
            .frame(width: 120, alignment: .leading)
            
            if isMultiline {
                VStack(alignment: .leading, spacing: 4) {
                    Text(value)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Spacer()
                
                Text(value)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .multilineTextAlignment(.trailing)
            }
        }
        .padding(.vertical, 4)
    }
}

struct CompanionTag: View {
    let companion: Companion
    
    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(Color.pink.opacity(0.2))
                .frame(width: 20, height: 20)
                .overlay(
                    Text(String((companion.nickname ?? companion.name ?? "?").prefix(1)).uppercased())
                        .font(.caption2)
                        .fontWeight(.bold)
                        .foregroundColor(.pink)
                )
            
            Text(companion.nickname ?? companion.name ?? "Unknown")
                .font(.caption)
                .fontWeight(.medium)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color.pink.opacity(0.1))
        .foregroundColor(.pink)
        .cornerRadius(12)
    }
}