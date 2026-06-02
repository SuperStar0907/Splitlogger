//
//  Services.swift
//  SplitLogger
//

import Foundation
import CoreData
import Combine
import CryptoKit

// MARK: - ExpenseDraft
struct ExpenseDraft {
    let amount: Decimal?
    let currency: String?
    let merchant: String?
    let note: String?
    let last4: String?
    let date: Date
    let source: String
    let rawText: String
    let transactionType: String?
    let category: String?
    let paymentMethod: String?
    
    init(amount: Decimal? = nil,
         currency: String? = nil,
         merchant: String? = nil,
         note: String? = nil,
         last4: String? = nil,
         date: Date = Date(),
         source: String,
         rawText: String,
         transactionType: String? = nil,
         category: String? = nil,
         paymentMethod: String? = nil) {
        self.amount = amount
        self.currency = currency
        self.merchant = merchant
        self.note = note
        self.last4 = last4
        self.date = date
        self.source = source
        self.rawText = rawText
        self.transactionType = transactionType
        self.category = category
        self.paymentMethod = paymentMethod
    }
}

// MARK: - ParserService
class ParserService {
    
    func parse(text: String) -> ExpenseDraft {
        let amount = extractAmount(from: text)
        let currency = extractCurrency(from: text) ?? "INR"
        let merchant = extractMerchant(from: text)
        let last4 = extractLast4(from: text)
        let date = extractDate(from: text) ?? Date()
        
        return ExpenseDraft(
            amount: amount,
            currency: currency,
            merchant: merchant,
            note: text.trimmingCharacters(in: .whitespacesAndNewlines),
            last4: last4,
            date: date,
            source: "parser",
            rawText: text
        )
    }
    
    private func extractAmount(from text: String) -> Decimal? {
        // Multiple patterns for different amount formats
        let patterns = [
            #"(?i)\b(?:INR|Rs\.?)\s*([0-9]{1,3}(?:,[0-9]{3})*(?:\.[0-9]{1,2})?)\b"#,
            #"(?i)\$\s*([0-9]{1,3}(?:,[0-9]{3})*(?:\.[0-9]{1,2})?)\b"#,
            #"\b([0-9]{1,3}(?:,[0-9]{3})*(?:\.[0-9]{1,2})?)\b"#
        ]
        
        for pattern in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern),
               let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
               let range = Range(match.range(at: 1), in: text) {
                let amountString = String(text[range]).replacingOccurrences(of: ",", with: "")
                if let decimal = Decimal(string: amountString), decimal > 0 {
                    return decimal
                }
            }
        }
        
        return nil
    }
    
    private func extractCurrency(from text: String) -> String? {
        if text.localizedCaseInsensitiveContains("INR") || text.localizedCaseInsensitiveContains("Rs") {
            return "INR"
        }
        if text.localizedCaseInsensitiveContains("USD") || text.localizedCaseInsensitiveContains("$") {
            return "USD"
        }
        if text.localizedCaseInsensitiveContains("EUR") || text.localizedCaseInsensitiveContains("€") {
            return "EUR"
        }
        return nil
    }
    
    private func extractMerchant(from text: String) -> String? {
        let patterns = [
            #"(?i)(?:at|on|to)\s+([A-Z0-9 .&-]{2,40})"#,
            #"(?i)merchant[:\s]+([A-Z0-9 .&-]{2,40})"#
        ]
        
        for pattern in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern),
               let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
               let range = Range(match.range(at: 1), in: text) {
                return String(text[range]).trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }
        
        return nil
    }
    
    private func extractLast4(from text: String) -> String? {
        let pattern = #"(?i)\b(?:xx|x|ending|last\s4)\D*([0-9]{4})\b"#
        
        if let regex = try? NSRegularExpression(pattern: pattern),
           let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
           let range = Range(match.range(at: 1), in: text) {
            return String(text[range])
        }
        
        return nil
    }
    
    private func extractDate(from text: String) -> Date? {
        // Simple date extraction - can be enhanced
        return Date()
    }
}

// MARK: - CategoryClassifier
class CategoryClassifier {
    private let categories = [
        "Food & Dining": ["restaurant", "food", "swiggy", "zomato", "dominos", "mcdonald", "kfc", "cafe", "pizza"],
        "Transportation": ["uber", "ola", "taxi", "metro", "bus", "train", "flight", "petrol", "gas"],
        "Shopping": ["amazon", "flipkart", "mall", "store", "shop", "myntra", "ajio"],
        "Entertainment": ["movie", "netflix", "spotify", "game", "theatre", "cinema"],
        "Utilities": ["electricity", "water", "internet", "phone", "mobile", "broadband"],
        "Healthcare": ["hospital", "doctor", "medicine", "pharmacy", "medical"],
        "Groceries": ["grocery", "supermarket", "vegetables", "fruits", "market"]
    ]
    
    func classifyExpense(merchant: String?, note: String?) -> String {
        let text = [(merchant ?? ""), (note ?? "")].joined(separator: " ").lowercased()
        
        for (category, keywords) in categories {
            for keyword in keywords {
                if text.contains(keyword) {
                    return category
                }
            }
        }
        
        return "Other"
    }
}

// MARK: - DedupService
class DedupService {
    private let recentWindow: TimeInterval = 60 * 5 // 5 minutes
    
    func computeHash(amount: Decimal, merchant: String?, last4: String?, date: Date) -> String {
        let dateBucket = Int(date.timeIntervalSince1970 / 300) // 5-minute buckets
        let components = [
            amount.description,
            merchant ?? "",
            last4 ?? "",
            "\(dateBucket)"
        ].joined(separator: "|")
        
        let data = Data(components.utf8)
        let hash = SHA256.hash(data: data)
        return hash.compactMap { String(format: "%02x", $0) }.joined()
    }
    
    func isDuplicate(hash: String, in context: NSManagedObjectContext) -> Bool {
        let request: NSFetchRequest<Expense> = Expense.fetchRequest()
        request.predicate = NSPredicate(format: "uniqueHash == %@", hash)
        request.fetchLimit = 1
        
        do {
            let results = try context.fetch(request)
            return !results.isEmpty
        } catch {
            print("Error checking for duplicate: \(error)")
            return false
        }
    }
    
    func checkAndMarkDuplicate(_ draft: ExpenseDraft, in context: NSManagedObjectContext) -> Bool {
        guard let amount = draft.amount else { return false }
        
        let hash = computeHash(
            amount: amount,
            merchant: draft.merchant,
            last4: draft.last4,
            date: draft.date
        )
        
        return isDuplicate(hash: hash, in: context)
    }
}

// MARK: - DeepLinkService
class DeepLinkService: ObservableObject {
    private let coreDataStack: PersistenceController
    private let draftExpenseSubject = PassthroughSubject<ExpenseDraft?, Never>()
    
    var draftExpensePublisher: AnyPublisher<ExpenseDraft?, Never> {
        draftExpenseSubject.eraseToAnyPublisher()
    }
    
    init(coreDataStack: PersistenceController) {
        self.coreDataStack = coreDataStack
    }
    
    func handleDeepLink(_ url: URL) {
        guard url.scheme == "splitlogger" else { return }
        
        switch url.host {
        case "add":
            handleAddExpenseLink(url)
        default:
            break
        }
    }
    
    private func handleAddExpenseLink(_ url: URL) {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let queryItems = components.queryItems else { return }
        
        let draft = parseQueryItemsToExpenseDraft(queryItems)
        draftExpenseSubject.send(draft)
    }
    
    private func parseQueryItemsToExpenseDraft(_ queryItems: [URLQueryItem]) -> ExpenseDraft {
        var amount: Decimal?
        var currency: String?
        var merchant: String?
        var note: String?
        
        for item in queryItems {
            switch item.name {
            case "amount":
                if let value = item.value {
                    amount = Decimal(string: value)
                }
            case "currency":
                currency = item.value
            case "merchant":
                merchant = item.value
            case "note":
                note = item.value
            default:
                break
            }
        }
        
        return ExpenseDraft(
            amount: amount,
            currency: currency,
            merchant: merchant,
            note: note,
            source: "deeplink",
            rawText: queryItems.compactMap { "\($0.name)=\($0.value ?? "")" }.joined(separator: "&")
        )
    }
}

// MARK: - AppEnvironment
class AppEnvironment: ObservableObject {
    static let shared = AppEnvironment()
    
    let persistenceController: PersistenceController
    let parserService: EnhancedParserService
    let categoryClassifier: CategoryClassifier
    let dedupService: DedupService
    let deepLinkService: DeepLinkService
    
    private init() {
        self.persistenceController = PersistenceController.shared
        self.parserService = EnhancedParserService()
        self.categoryClassifier = CategoryClassifier()
        self.dedupService = DedupService()
        self.deepLinkService = DeepLinkService(coreDataStack: persistenceController)
    }
}