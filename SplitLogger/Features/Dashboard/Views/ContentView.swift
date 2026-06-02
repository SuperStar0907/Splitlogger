//
//  ContentView.swift
//  SplitLogger
//
//  Created on 24/08/25.
//

import SwiftUI
import CoreData

struct ContentView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @StateObject private var appEnvironment = AppEnvironment.shared
    @StateObject private var featureFlags = FeatureFlags.shared
    @State private var draftExpense: ExpenseDraft?
    
    var body: some View {
        TabView {
            // Home Dashboard
            ModernDashboardView()
                .tabItem {
                    Image(systemName: "house.fill")
                    Text("Home")
                }
                .environmentObject(appEnvironment)
                .environmentObject(featureFlags)
            
            // Only show Groups tab if feature is enabled
            if featureFlags.shouldShowGroupsTab {
                GroupsView()
                    .tabItem {
                        Image(systemName: "person.3")
                        Text("Groups")
                    }
                    .environmentObject(appEnvironment)
                    .environmentObject(featureFlags)
            }
            
            ModernPersonalView()
                .tabItem {
                    Image(systemName: "list.bullet.rectangle")
                    Text("Expenses")
                }
                .environmentObject(appEnvironment)
                .environmentObject(featureFlags)
            
            ModernInsightsView()
                .tabItem {
                    Image(systemName: "chart.bar.fill")
                    Text("Insights")
                }
                .environmentObject(appEnvironment)
                .environmentObject(featureFlags)
            
            SettingsView()
                .tabItem {
                    Image(systemName: "gear")
                    Text("Settings")
                }
                .environmentObject(appEnvironment)
                .environmentObject(featureFlags)
        }
        .onReceive(appEnvironment.deepLinkService.draftExpensePublisher) { draft in
            draftExpense = draft
        }
        .onAppear {
            checkForShortcutExpenseText()
            startListeningForShortcutText()
        }
        .sheet(item: Binding<ExpenseDraftWrapper?>(
            get: { draftExpense.map(ExpenseDraftWrapper.init) },
            set: { _ in draftExpense = nil }
        )) { wrapper in
            AddExpenseView(draftExpense: wrapper.draft, viewContext: viewContext)
                .environmentObject(appEnvironment)
                .environment(\.managedObjectContext, viewContext)
        }
    }
    
    private func checkForShortcutExpenseText() {
        if let shortcutText = UserDefaults.standard.string(forKey: "shortcutExpenseText") {
            // Parse the text and create a draft expense
            let draft = appEnvironment.parserService.parse(text: shortcutText)
            draftExpense = draft
            // Clear the UserDefaults after processing
            UserDefaults.standard.removeObject(forKey: "shortcutExpenseText")
        }
    }
    
    private func startListeningForShortcutText() {
        NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification,
            object: nil,
            queue: .main
        ) { _ in
            checkForShortcutExpenseText()
        }
    }
}

// Wrapper to make ExpenseDraft conform to Identifiable
struct ExpenseDraftWrapper: Identifiable {
    let id = UUID()
    let draft: ExpenseDraft
}

struct GroupsView: View {
    @EnvironmentObject var appEnvironment: AppEnvironment
    
    var body: some View {
        NavigationView {
            List {
                Text("Groups feature coming soon!")
                    .foregroundColor(.secondary)
                    .italic()
                
                Text("• Create expense groups")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Text("• Split expenses with friends")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Text("• Track group balances")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .navigationTitle("Groups")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: {}) {
                        Image(systemName: "plus")
                    }
                    .disabled(true)
                }
            }
        }
    }
}

struct PersonalView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @EnvironmentObject var appEnvironment: AppEnvironment
    @State private var showingAddExpense = false
    @State private var showingTextParser = false
    @State private var textToParse = ""
    
    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \Expense.createdAt, ascending: false)],
        predicate: NSPredicate(format: "isPersonal == YES"),
        animation: .default
    ) private var expenses: FetchedResults<Expense>
    
    var totalSpent: Decimal {
        expenses.reduce(0) { $0 + ($1.amount?.decimalValue ?? 0) }
    }
    
    var body: some View {
        NavigationView {
            VStack {
                // Summary Card
                VStack(spacing: 12) {
                    Text("Total Spent")
                        .font(.headline)
                        .foregroundColor(.secondary)
                    
                    Text("₹\(totalSpent.description)")
                        .font(.title)
                        .fontWeight(.bold)
                        .foregroundColor(.primary)
                    
                    Text("This Month")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding()
                .background(Color(.systemGray6))
                .cornerRadius(12)
                .padding(.horizontal)
                
                // Expenses List
                List {
                    ForEach(expenses, id: \.objectID) { expense in
                        NavigationLink(destination: ExpenseDetailView(expense: expense)) {
                            ExpenseRowView(expense: expense)
                        }
                    }
                    .onDelete(perform: deleteExpenses)
                }
            }
            .navigationTitle("Personal")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Menu {
                        Button("Parse Text") {
                            showingTextParser = true
                        }
                        
                        Button("Search Expenses") {
                            // Add search functionality - placeholder
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: { showingAddExpense = true }) {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingAddExpense) {
                AddExpenseView(viewContext: viewContext)
                    .environmentObject(appEnvironment)
                    .environment(\.managedObjectContext, viewContext)
            }
            .sheet(isPresented: $showingTextParser) {
                TextParserView(textToParse: $textToParse) { draft in
                    let addExpenseView = AddExpenseView(draftExpense: draft, viewContext: viewContext)
                        .environmentObject(appEnvironment)
                        .environment(\.managedObjectContext, viewContext)
                    
                    if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                       let window = windowScene.windows.first {
                        let hostingController = UIHostingController(rootView: addExpenseView)
                        window.rootViewController?.present(hostingController, animated: true)
                    }
                }
            }
            .refreshable {
                // Refresh logic can be added here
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

struct ExpenseRowView: View {
    let expense: Expense
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(expense.merchant ?? "No merchant")
                    .font(.headline)
                
                if let note = expense.note, !note.isEmpty {
                    Text(note)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                }
                
                HStack {
                    if let date = expense.createdAt {
                        Text(date.formatted(date: .abbreviated, time: .omitted))
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    if let source = expense.source, source != "manual" {
                        Text("• \(source)")
                            .font(.caption)
                            .foregroundColor(.blue)
                    }
                }
            }
            
            Spacer()
            
            VStack(alignment: .trailing) {
                Text("₹\(expense.amount?.description ?? "0")")
                    .font(.headline)
                    .fontWeight(.semibold)
                
                Text(expense.category?.name ?? "Uncategorized")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

struct TextParserView: View {
    @Binding var textToParse: String
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var appEnvironment: AppEnvironment
    
    let onParsed: (ExpenseDraft) -> Void
    
    var body: some View {
        NavigationView {
            VStack {
                Text("Paste SMS or text containing expense information")
                    .font(.headline)
                    .padding()
                
                TextEditor(text: $textToParse)
                    .padding()
                    .background(Color(.systemGray6))
                    .cornerRadius(12)
                    .padding()
                
                Button("Parse and Add Expense") {
                    let draft = appEnvironment.parserService.parse(text: textToParse)
                    dismiss()
                    onParsed(draft)
                }
                .buttonStyle(.borderedProminent)
                .disabled(textToParse.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                
                Spacer()
            }
            .navigationTitle("Parse Text")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
    }
}

#Preview {
    ContentView()
        .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
}
