//
//  CompanionService.swift
//  SplitLogger
//

import Foundation
import Contacts
import CoreData

class CompanionService: ObservableObject {
    @Published var companions: [Companion] = []
    private let contactStore = CNContactStore()
    private let viewContext: NSManagedObjectContext
    
    init(viewContext: NSManagedObjectContext) {
        self.viewContext = viewContext
        loadCompanions()
    }
    
    func requestContactAccess() async -> Bool {
        let status = CNContactStore.authorizationStatus(for: .contacts)
        
        switch status {
        case .authorized:
            return true
        case .notDetermined:
            do {
                return try await contactStore.requestAccess(for: .contacts)
            } catch {
                print("Error requesting contact access: \(error)")
                return false
            }
        default:
            return false
        }
    }
    
    func loadContactsForCompanions(forceReload: Bool = false) async {
        // If we already have companions and it's not a forced reload, check if we should still try to load contacts
        if !companions.isEmpty && !forceReload {
            // Only skip if we have non-default companions (indicating we've loaded from contacts before)
            let hasNonDefaultCompanions = companions.contains { companion in
                let name = companion.name ?? ""
                return !["Friend", "Family Member", "Colleague", "Partner"].contains(name)
            }
            
            if hasNonDefaultCompanions {
                print("Non-default companions exist, skipping contact loading")
                return
            }
        }
        
        guard await requestContactAccess() else {
            print("Contact access denied - creating default companions")
            await MainActor.run {
                createDefaultCompanions()
            }
            return
        }
        
        let keys = [CNContactGivenNameKey, CNContactFamilyNameKey, CNContactPhoneNumbersKey] as [CNKeyDescriptor]
        let request = CNContactFetchRequest(keysToFetch: keys)
        
        do {
            var fetchedContacts: [CNContact] = []
            try contactStore.enumerateContacts(with: request) { contact, _ in
                fetchedContacts.append(contact)
            }
            
            // Capture contacts before entering async context
            let contactsToProcess = Array(fetchedContacts.prefix(20))
            
            await MainActor.run {
                createCompanionsFromContacts(contactsToProcess)
            }
        } catch {
            print("Error fetching contacts: \(error)")
            await MainActor.run {
                createDefaultCompanions()
            }
        }
    }
    
    private func createDefaultCompanions() {
        let defaultCompanions = [
            ("Friend", "Friend"),
            ("Family Member", "Family"),
            ("Colleague", "Colleague"),
            ("Partner", "Partner")
        ]
        
        for (name, nickname) in defaultCompanions {
            if !companionExists(name: name) {
                createCompanion(name: name, nickname: nickname)
            }
        }
    }
    
    private func createCompanionsFromContacts(_ contacts: [CNContact]) {
        for contact in contacts {
            let fullName = "\(contact.givenName) \(contact.familyName)".trimmingCharacters(in: .whitespaces)
            if !fullName.isEmpty && !companionExists(name: fullName) {
                createCompanion(name: fullName, nickname: contact.givenName)
            }
        }
        
        saveContext()
        loadCompanions()
    }
    
    func createCompanion(name: String, nickname: String? = nil) {
        let companion = Companion(context: viewContext)
        companion.id = UUID()
        companion.name = name
        companion.nickname = nickname ?? name.components(separatedBy: " ").first ?? name
        companion.createdAt = Date()
        companion.isActive = true
        companion.frequency = 0
        
        saveContext()
        loadCompanions()
    }
    
    func updateCompanion(_ companion: Companion, name: String, nickname: String) {
        companion.name = name
        companion.nickname = nickname
        
        saveContext()
        loadCompanions()
    }
    
    func deleteCompanion(_ companion: Companion) {
        viewContext.delete(companion)
        saveContext()
        loadCompanions()
    }
    
    func incrementCompanionFrequency(_ companion: Companion) {
        companion.frequency += 1
        saveContext()
    }
    
    private func companionExists(name: String) -> Bool {
        let request: NSFetchRequest<Companion> = Companion.fetchRequest()
        request.predicate = NSPredicate(format: "name == %@", name)
        request.fetchLimit = 1
        
        do {
            let results = try viewContext.fetch(request)
            return !results.isEmpty
        } catch {
            print("Error checking companion existence: \(error)")
            return false
        }
    }
    
    private func loadCompanions() {
        let request: NSFetchRequest<Companion> = Companion.fetchRequest()
        request.sortDescriptors = [
            NSSortDescriptor(keyPath: \Companion.frequency, ascending: false),
            NSSortDescriptor(keyPath: \Companion.nickname, ascending: true)
        ]
        request.predicate = NSPredicate(format: "isActive == YES")
        
        do {
            companions = try viewContext.fetch(request)
        } catch {
            print("Error loading companions: \(error)")
            companions = []
        }
    }
    
    private func saveContext() {
        if viewContext.hasChanges {
            do {
                try viewContext.save()
            } catch {
                print("Error saving companions: \(error)")
            }
        }
    }
}

// MARK: - Split Types and Companion Data Structure
enum SplitType: String, CaseIterable {
    case equal = "Equal"
    case percentage = "Percentage"
    case exact = "Exact Amount"
    case shares = "Shares"
    
    var icon: String {
        switch self {
        case .equal: return "equal.square"
        case .percentage: return "percent"
        case .exact: return "dollarsign.circle"
        case .shares: return "chart.pie"
        }
    }
}

struct CompanionSelection: Identifiable, Hashable {
    let id = UUID()
    let companion: Companion
    var splitType: SplitType = .equal
    var customAmount: Decimal? = nil
    var percentage: Double? = nil
    var shares: Int = 1
    
    var displayName: String {
        companion.nickname ?? companion.name ?? "Unknown"
    }
    
    // Calculate the amount this companion owes based on split type and total amount
    func calculateAmount(totalAmount: Decimal, totalPeople: Int) -> Decimal {
        switch splitType {
        case .equal:
            return totalAmount / Decimal(totalPeople)
        case .exact:
            return customAmount ?? 0
        case .percentage:
            return totalAmount * Decimal(percentage ?? 0) / 100
        case .shares:
            // This would need total shares calculation
            return totalAmount * Decimal(shares) / Decimal(totalPeople)
        }
    }
    
    static func == (lhs: CompanionSelection, rhs: CompanionSelection) -> Bool {
        lhs.companion.id == rhs.companion.id
    }
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(companion.id)
    }
}