//
//  CompanionSelectionView.swift
//  SplitLogger
//

import SwiftUI
import CoreData
import Contacts

struct CompanionSelectionView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var selectedCompanions: Set<CompanionSelection>
    @StateObject var companionService: CompanionService
    let expenseAmount: Decimal
    
    @State private var showingAddCompanion = false
    @State private var searchText = ""
    @State private var isLoading = false
    @State private var contactPermissionStatus: CNAuthorizationStatus = .notDetermined
    @State private var showingPermissionAlert = false
    @State private var showingDeleteConfirmation = false
    @State private var companionToDelete: Companion?
    @State private var sortOption: SortOption = .frequency
    @State private var showingSplitConfiguration = false
    @State private var companionToConfigureSplit: Companion?
    
    enum SortOption: String, CaseIterable {
        case frequency = "Most Used"
        case alphabetical = "A-Z"
        case recent = "Recently Added"
        
        var systemImage: String {
            switch self {
            case .frequency: return "chart.bar.fill"
            case .alphabetical: return "textformat.abc"
            case .recent: return "clock.fill"
            }
        }
    }
    
    var filteredCompanions: [Companion] {
        var companions = companionService.companions
        
        // Apply search filter
        if !searchText.isEmpty {
            companions = companions.filter { companion in
                let name = companion.name?.lowercased() ?? ""
                let nickname = companion.nickname?.lowercased() ?? ""
                let search = searchText.lowercased()
                
                // Search in name, nickname, and also support partial matching
                return name.contains(search) || 
                       nickname.contains(search) ||
                       name.localizedStandardContains(search) ||
                       nickname.localizedStandardContains(search)
            }
        }
        
        // Apply sorting
        switch sortOption {
        case .frequency:
            companions.sort { (first, second) in
                if first.frequency == second.frequency {
                    return (first.nickname ?? first.name ?? "") < (second.nickname ?? second.name ?? "")
                }
                return first.frequency > second.frequency
            }
        case .alphabetical:
            companions.sort { (first, second) in
                let firstName = first.nickname ?? first.name ?? ""
                let secondName = second.nickname ?? second.name ?? ""
                return firstName.localizedCaseInsensitiveCompare(secondName) == .orderedAscending
            }
        case .recent:
            companions.sort { (first, second) in
                guard let firstDate = first.createdAt, let secondDate = second.createdAt else {
                    return false
                }
                return firstDate > secondDate
            }
        }
        
        return companions
    }
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Enhanced Search Bar with Clear Button
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.secondary)
                    
                    TextField("Search companions...", text: $searchText)
                        .textFieldStyle(.plain)
                        .autocorrectionDisabled()
                    
                    if !searchText.isEmpty {
                        Button(action: { searchText = "" }) {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .padding(12)
                .background(Color(.systemGray6))
                .cornerRadius(10)
                .padding(.horizontal)
                
                // Sort and Filter Options
                HStack {
                    // Sort Picker
                    Menu {
                        ForEach(SortOption.allCases, id: \.self) { option in
                            Button(action: { sortOption = option }) {
                                HStack {
                                    Image(systemName: option.systemImage)
                                    Text(option.rawValue)
                                    if sortOption == option {
                                        Spacer()
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: sortOption.systemImage)
                            Text(sortOption.rawValue)
                            Image(systemName: "chevron.down")
                        }
                        .font(.caption)
                        .foregroundColor(.blue)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.blue.opacity(0.1))
                        .cornerRadius(8)
                    }
                    
                    Spacer()
                    
                    // Results count
                    if !searchText.isEmpty {
                        Text("\(filteredCompanions.count) result\(filteredCompanions.count == 1 ? "" : "s")")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    // Selected count
                    if !selectedCompanions.isEmpty {
                        Text("\(selectedCompanions.count) selected")
                            .font(.caption)
                            .foregroundColor(.blue)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.blue.opacity(0.1))
                            .cornerRadius(6)
                    }
                }
                .padding(.horizontal)
                .padding(.top, 8)
                
                // Permission Status Info
                if contactPermissionStatus == .denied {
                    VStack(spacing: 12) {
                        HStack {
                            Image(systemName: "person.2.slash")
                                .foregroundColor(.orange)
                            Text("Contact Access Denied")
                                .font(.subheadline)
                                .fontWeight(.medium)
                            Spacer()
                        }
                        
                        Text("To import contacts as companions, enable contact access in Settings > Privacy & Security > Contacts > SplitLogger")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        Button("Open Settings") {
                            if let settingsUrl = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(settingsUrl)
                            }
                        }
                        .font(.caption)
                        .foregroundColor(.blue)
                    }
                    .padding()
                    .background(Color.orange.opacity(0.1))
                    .cornerRadius(12)
                    .padding(.horizontal)
                }
                
                // Loading or Content
                if isLoading {
                    VStack(spacing: 16) {
                        Spacer()
                        ProgressView()
                            .scaleEffect(1.2)
                        Text(contactPermissionStatus == .notDetermined ? "Requesting contact access..." : "Loading companions...")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        Spacer()
                    }
                } else {
                    // Enhanced Companions List
                    List {
                        // Permission section if no companions and no access
                        if companionService.companions.isEmpty && contactPermissionStatus != .authorized {
                            VStack(alignment: .leading, spacing: 12) {
                                HStack {
                                    Image(systemName: "person.2.fill")
                                        .foregroundColor(.blue)
                                    Text("Import from Contacts")
                                        .fontWeight(.medium)
                                }
                                
                                Text("Allow access to your contacts to quickly add friends and family as companions.")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                
                                Button("Request Contact Access") {
                                    requestContactPermission()
                                }
                                .font(.subheadline)
                                .foregroundColor(.blue)
                            }
                            .padding()
                            .background(Color.blue.opacity(0.1))
                            .cornerRadius(12)
                            .listRowSeparator(.hidden)
                        }
                        
                        // No results message
                        if !searchText.isEmpty && filteredCompanions.isEmpty {
                            VStack(spacing: 12) {
                                Image(systemName: "person.fill.questionmark")
                                    .font(.title2)
                                    .foregroundColor(.secondary)
                                
                                Text("No companions found")
                                    .font(.headline)
                                    .foregroundColor(.secondary)
                                
                                Text("Try a different search term or add a new companion.")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity)
                            .padding()
                            .listRowSeparator(.hidden)
                        }
                        
                        // Companions with swipe-to-delete
                        ForEach(filteredCompanions, id: \.objectID) { companion in
                            EnhancedCompanionRow(
                                companion: companion,
                                companionSelection: selectedCompanions.first { $0.companion.objectID == companion.objectID },
                                isSelected: isSelected(companion),
                                onToggle: { toggleCompanion(companion) },
                                onDelete: { 
                                    companionToDelete = companion
                                    showingDeleteConfirmation = true
                                },
                                onConfigureSplit: {
                                    companionToConfigureSplit = companion
                                    showingSplitConfiguration = true
                                }
                            )
                        }
                        .onDelete(perform: deleteCompanions)
                        
                        // Add new companion option
                        Button(action: { showingAddCompanion = true }) {
                            HStack {
                                Image(systemName: "plus.circle.fill")
                                    .foregroundColor(.blue)
                                    .font(.title2)
                                Text("Add New Companion")
                                    .foregroundColor(.blue)
                                    .fontWeight(.medium)
                                Spacer()
                            }
                            .padding(.vertical, 4)
                        }
                        .listRowSeparator(.hidden)
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Select Companions")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    HStack {
                        Button("Cancel") {
                            dismiss()
                        }
                        
                        if !filteredCompanions.isEmpty {
                            Button(selectedCompanions.count == filteredCompanions.count ? "Clear All" : "Select All") {
                                toggleSelectAll()
                            }
                            .font(.caption)
                            .foregroundColor(.blue)
                        }
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    HStack {
                        // Quick split equally button
                        if !selectedCompanions.isEmpty {
                            Button("Split Equally") {
                                setAllToEqualSplit()
                            }
                            .font(.caption)
                            .foregroundColor(.blue)
                        }
                        
                        Button("Done") {
                            dismiss()
                        }
                        .fontWeight(.semibold)
                    }
                }
            }
            .alert("Delete Companion", isPresented: $showingDeleteConfirmation, presenting: companionToDelete) { companion in
                Button("Delete", role: .destructive) {
                    companionService.deleteCompanion(companion)
                }
                Button("Cancel", role: .cancel) { }
            } message: { companion in
                Text("Are you sure you want to delete '\(companion.nickname ?? companion.name ?? "this companion")'? This action cannot be undone.")
            }
            .sheet(isPresented: $showingAddCompanion) {
                AddCompanionView(companionService: companionService)
            }
            .sheet(isPresented: $showingSplitConfiguration) {
                if let companion = companionToConfigureSplit {
                    SplitConfigurationView(
                        companion: companion,
                        selectedCompanions: $selectedCompanions,
                        expenseAmount: expenseAmount
                    )
                }
            }
            .task {
                // Check current permission status
                contactPermissionStatus = CNContactStore.authorizationStatus(for: .contacts)
                
                // Load companions
                isLoading = true
                await companionService.loadContactsForCompanions()
                
                // Update permission status after loading
                contactPermissionStatus = CNContactStore.authorizationStatus(for: .contacts)
                isLoading = false
            }
        }
    }
    
    private func toggleSelectAll() {
        if selectedCompanions.count == filteredCompanions.count {
            // Clear all selections
            selectedCompanions.removeAll()
        } else {
            // Select all filtered companions
            selectedCompanions = Set(filteredCompanions.map { CompanionSelection(companion: $0) })
        }
    }
    
    private func deleteCompanions(at offsets: IndexSet) {
        for index in offsets {
            let companion = filteredCompanions[index]
            companionService.deleteCompanion(companion)
        }
    }
    
    private func requestContactPermission() {
        Task {
            isLoading = true
            contactPermissionStatus = .notDetermined
            
            let hasAccess = await companionService.requestContactAccess()
            
            await MainActor.run {
                contactPermissionStatus = CNContactStore.authorizationStatus(for: .contacts)
                
                if hasAccess {
                    // Reload companions with contact access
                    Task {
                        await companionService.loadContactsForCompanions(forceReload: true)
                        await MainActor.run {
                            isLoading = false
                        }
                    }
                } else {
                    isLoading = false
                }
            }
        }
    }
    
    private func isSelected(_ companion: Companion) -> Bool {
        selectedCompanions.contains { $0.companion.objectID == companion.objectID }
    }
    
    private func toggleCompanion(_ companion: Companion) {
        let companionSelection = CompanionSelection(companion: companion)
        
        if let existingSelection = selectedCompanions.first(where: { $0.companion.objectID == companion.objectID }) {
            selectedCompanions.remove(existingSelection)
        } else {
            selectedCompanions.insert(companionSelection)
        }
    }
    
    private func setAllToEqualSplit() {
        let updatedSelections = Set(selectedCompanions.map { selection in
            var updatedSelection = CompanionSelection(companion: selection.companion)
            updatedSelection.splitType = .equal
            return updatedSelection
        })
        selectedCompanions = updatedSelections
    }
}

struct CompanionRow: View {
    let companion: Companion
    let isSelected: Bool
    let onToggle: () -> Void
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(companion.nickname ?? companion.name ?? "Unknown")
                    .font(.headline)
                
                if let name = companion.name, name != companion.nickname {
                    Text(name)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                if companion.frequency > 0 {
                    Text("Used \(companion.frequency) times")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
            
            Spacer()
            
            Button(action: onToggle) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundColor(isSelected ? .blue : .secondary)
                    .font(.title2)
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .onTapGesture {
            onToggle()
        }
    }
}

struct EnhancedCompanionRow: View {
    let companion: Companion
    let companionSelection: CompanionSelection?
    let isSelected: Bool
    let onToggle: () -> Void
    let onDelete: () -> Void
    let onConfigureSplit: () -> Void
    
    var body: some View {
        HStack {
            // Avatar or Initial
            ZStack {
                Circle()
                    .fill(isSelected ? Color.blue : Color(.systemGray5))
                    .frame(width: 40, height: 40)
                
                if isSelected {
                    Image(systemName: "checkmark")
                        .foregroundColor(.white)
                        .fontWeight(.semibold)
                } else {
                    Text(String((companion.nickname ?? companion.name ?? "?").prefix(1)).uppercased())
                        .font(.headline)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                }
            }
            
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(companion.nickname ?? companion.name ?? "Unknown")
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    if companion.frequency > 0 {
                        Text("(\(companion.frequency))")
                            .font(.caption)
                            .foregroundColor(.blue)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.blue.opacity(0.1))
                            .cornerRadius(4)
                    }
                }
                
                if let name = companion.name, name != companion.nickname {
                    Text(name)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                // Show split configuration if selected
                if isSelected, let selection = companionSelection {
                    HStack(spacing: 4) {
                        Image(systemName: selection.splitType.icon)
                            .font(.caption2)
                            .foregroundColor(.blue)
                        
                        Text(splitDisplayText(for: selection))
                            .font(.caption2)
                            .foregroundColor(.blue)
                    }
                }
                
                if let createdAt = companion.createdAt {
                    Text("Added \(createdAt.formatted(.relative(presentation: .named)))")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
            
            Spacer()
            
            // Configure split button for selected companions
            if isSelected {
                Button(action: onConfigureSplit) {
                    Image(systemName: "slider.horizontal.3")
                        .foregroundColor(.blue)
                        .font(.title3)
                }
                .padding(.trailing, 8)
            }
            
            // Delete Button
            Button(action: onDelete) {
                Image(systemName: "minus.circle.fill")
                    .foregroundColor(.red)
                    .font(.title3)
            }
            .opacity(0.7)
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .onTapGesture {
            onToggle()
        }
        .contextMenu {
            Button(action: onToggle) {
                HStack {
                    Text(isSelected ? "Deselect" : "Select")
                    Image(systemName: isSelected ? "minus.circle" : "plus.circle")
                }
            }
            
            if isSelected {
                Button(action: onConfigureSplit) {
                    HStack {
                        Text("Configure Split")
                        Image(systemName: "slider.horizontal.3")
                    }
                }
            }
            
            Divider()
            
            Button(role: .destructive, action: onDelete) {
                HStack {
                    Text("Delete Companion")
                    Image(systemName: "trash")
                }
            }
        }
    }
    
    private func splitDisplayText(for selection: CompanionSelection) -> String {
        switch selection.splitType {
        case .equal:
            return "Equal split"
        case .percentage:
            return "\(Int(selection.percentage ?? 0))%"
        case .exact:
            return "₹\(selection.customAmount?.description ?? "0")"
        case .shares:
            return "\(selection.shares) share\(selection.shares == 1 ? "" : "s")"
        }
    }
}

struct AddCompanionView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var companionService: CompanionService
    
    @State private var name = ""
    @State private var nickname = ""
    
    var body: some View {
        NavigationView {
            Form {
                Section("Companion Details") {
                    TextField("Full Name", text: $name)
                        .autocapitalization(.words)
                    
                    TextField("Nickname", text: $nickname)
                        .autocapitalization(.words)
                }
                
                Section {
                    Text("Add people you frequently spend money with for quick selection.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle("Add Companion")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") {
                        saveCompanion()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
    
    private func saveCompanion() {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanNickname = nickname.trimmingCharacters(in: .whitespacesAndNewlines)
        
        companionService.createCompanion(
            name: cleanName,
            nickname: cleanNickname.isEmpty ? cleanName.components(separatedBy: " ").first : cleanNickname
        )
        
        dismiss()
    }
}

struct SplitConfigurationView: View {
    @Environment(\.dismiss) private var dismiss
    let companion: Companion
    @Binding var selectedCompanions: Set<CompanionSelection>
    let expenseAmount: Decimal
    
    @State private var selectedSplitType: SplitType = .equal
    @State private var customAmount: String = ""
    @State private var percentage: String = ""
    @State private var shares: Int = 1
    
    var currentSelection: CompanionSelection? {
        selectedCompanions.first { $0.companion.objectID == companion.objectID }
    }
    
    var body: some View {
        NavigationView {
            VStack(spacing: 24) {
                // Header
                VStack(spacing: 12) {
                    Circle()
                        .fill(Color.blue.opacity(0.2))
                        .frame(width: 60, height: 60)
                        .overlay(
                            Text(String((companion.nickname ?? companion.name ?? "?").prefix(1)).uppercased())
                                .font(.title)
                                .fontWeight(.bold)
                                .foregroundColor(.blue)
                        )
                    
                    Text(companion.nickname ?? companion.name ?? "Unknown")
                        .font(.title2)
                        .fontWeight(.bold)
                    
                    if expenseAmount > 0 {
                        Text("Total: ₹\(expenseAmount.description)")
                            .font(.headline)
                            .foregroundColor(.secondary)
                    }
                }
                .padding(.top)
                
                // Split Type Selection
                VStack(alignment: .leading, spacing: 16) {
                    Text("Split Method")
                        .font(.headline)
                        .fontWeight(.medium)
                    
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 2), spacing: 12) {
                        ForEach(SplitType.allCases, id: \.self) { splitType in
                            SplitTypeCard(
                                splitType: splitType,
                                isSelected: selectedSplitType == splitType,
                                onSelect: { selectedSplitType = splitType }
                            )
                        }
                    }
                }
                
                // Configuration based on selected type
                VStack(alignment: .leading, spacing: 16) {
                    switch selectedSplitType {
                    case .equal:
                        Text("Amount will be split equally among all participants")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                        
                    case .percentage:
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Percentage")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                            
                            HStack {
                                TextField("Enter percentage", text: $percentage)
                                    .keyboardType(.decimalPad)
                                    .textFieldStyle(.roundedBorder)
                                
                                Text("%")
                                    .foregroundColor(.secondary)
                            }
                        }
                        
                    case .exact:
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Exact Amount")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                            
                            HStack {
                                Text("₹")
                                    .foregroundColor(.secondary)
                                
                                TextField("Enter amount", text: $customAmount)
                                    .keyboardType(.decimalPad)
                                    .textFieldStyle(.roundedBorder)
                            }
                        }
                        
                    case .shares:
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Number of Shares")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                            
                            Stepper(value: $shares, in: 1...10) {
                                Text("\(shares) share\(shares == 1 ? "" : "s")")
                            }
                        }
                    }
                }
                .padding()
                .background(Color(.systemGray6))
                .cornerRadius(12)
                
                Spacer()
            }
            .padding()
            .navigationTitle("Configure Split")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") {
                        saveSplitConfiguration()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .onAppear {
            if let current = currentSelection {
                selectedSplitType = current.splitType
                customAmount = current.customAmount?.description ?? ""
                percentage = current.percentage?.description ?? ""
                shares = current.shares
            }
        }
    }
    
    private func saveSplitConfiguration() {
        // Remove existing selection if any
        if let existingSelection = selectedCompanions.first(where: { $0.companion.objectID == companion.objectID }) {
            selectedCompanions.remove(existingSelection)
        }
        
        // Create new selection with configured split
        var newSelection = CompanionSelection(companion: companion)
        newSelection.splitType = selectedSplitType
        
        switch selectedSplitType {
        case .equal:
            break // No additional configuration needed
        case .percentage:
            newSelection.percentage = Double(percentage) ?? 0
        case .exact:
            newSelection.customAmount = Decimal(string: customAmount) ?? 0
        case .shares:
            newSelection.shares = shares
        }
        
        selectedCompanions.insert(newSelection)
        dismiss()
    }
}

struct SplitTypeCard: View {
    let splitType: SplitType
    let isSelected: Bool
    let onSelect: () -> Void
    
    var body: some View {
        Button(action: onSelect) {
            VStack(spacing: 8) {
                Image(systemName: splitType.icon)
                    .font(.title2)
                    .foregroundColor(isSelected ? .white : .blue)
                
                Text(splitType.rawValue)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(isSelected ? .white : .primary)
            }
            .frame(maxWidth: .infinity)
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(isSelected ? Color.blue : Color(.systemGray6))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Color.blue, lineWidth: isSelected ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
    }
}