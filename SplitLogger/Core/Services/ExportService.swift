//
//  ExportService.swift
//  SplitLogger
//

import Foundation
import CoreData
import UIKit

class ExportService {
    private let viewContext: NSManagedObjectContext
    
    init(viewContext: NSManagedObjectContext) {
        self.viewContext = viewContext
    }
    
    func exportExpensesToCSV(timeframe: ExportTimeframe) -> URL? {
        let expenses = getFilteredExpenses(timeframe: timeframe)
        let csvContent = generateCSVContent(from: expenses)
        
        let fileName = "SplitLogger_Expenses_\(timeframe.filenameSuffix).csv"
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        
        do {
            try csvContent.write(to: tempURL, atomically: true, encoding: .utf8)
            return tempURL
        } catch {
            print("Error writing CSV: \(error)")
            return nil
        }
    }
    
    func exportExpensesToJSON(timeframe: ExportTimeframe) -> URL? {
        let expenses = getFilteredExpenses(timeframe: timeframe)
        let jsonData = generateJSONData(from: expenses)
        
        let fileName = "SplitLogger_Expenses_\(timeframe.filenameSuffix).json"
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        
        do {
            try jsonData.write(to: tempURL)
            return tempURL
        } catch {
            print("Error writing JSON: \(error)")
            return nil
        }
    }
    
    func generateExpenseReport(timeframe: ExportTimeframe) -> ExpenseReport {
        let expenses = getFilteredExpenses(timeframe: timeframe)
        let totalAmount = expenses.reduce(Decimal.zero) { $0 + ($1.amount?.decimalValue ?? 0) }
        
        // Category breakdown
        let categoryBreakdown = Dictionary(grouping: expenses) { expense in
            expense.category?.name ?? "Uncategorized"
        }.mapValues { expenses in
            expenses.reduce(Decimal.zero) { $0 + ($1.amount?.decimalValue ?? 0) }
        }
        
        // Monthly breakdown
        let calendar = Calendar.current
        let monthlyBreakdown = Dictionary(grouping: expenses) { expense in
            guard let date = expense.createdAt else { return Date() }
            return calendar.dateInterval(of: .month, for: date)?.start ?? date
        }.mapValues { expenses in
            expenses.reduce(Decimal.zero) { $0 + ($1.amount?.decimalValue ?? 0) }
        }
        
        // Source breakdown
        let sourceBreakdown = Dictionary(grouping: expenses) { expense in
            expense.source ?? "unknown"
        }.mapValues { $0.count }
        
        return ExpenseReport(
            timeframe: timeframe,
            totalExpenses: expenses.count,
            totalAmount: totalAmount,
            averageExpense: expenses.count > 0 ? totalAmount / Decimal(expenses.count) : 0,
            categoryBreakdown: categoryBreakdown,
            monthlyBreakdown: monthlyBreakdown,
            sourceBreakdown: sourceBreakdown,
            topMerchants: getTopMerchants(from: expenses),
            generatedAt: Date()
        )
    }
    
    private func getFilteredExpenses(timeframe: ExportTimeframe) -> [Expense] {
        let request: NSFetchRequest<Expense> = Expense.fetchRequest()
        let calendar = Calendar.current
        let now = Date()
        
        var predicates: [NSPredicate] = [NSPredicate(format: "isPersonal == YES")]
        
        switch timeframe {
        case .lastWeek:
            if let startDate = calendar.date(byAdding: .weekOfYear, value: -1, to: now) {
                predicates.append(NSPredicate(format: "createdAt >= %@", startDate as NSDate))
            }
        case .lastMonth:
            if let startDate = calendar.date(byAdding: .month, value: -1, to: now) {
                predicates.append(NSPredicate(format: "createdAt >= %@", startDate as NSDate))
            }
        case .last3Months:
            if let startDate = calendar.date(byAdding: .month, value: -3, to: now) {
                predicates.append(NSPredicate(format: "createdAt >= %@", startDate as NSDate))
            }
        case .lastYear:
            if let startDate = calendar.date(byAdding: .year, value: -1, to: now) {
                predicates.append(NSPredicate(format: "createdAt >= %@", startDate as NSDate))
            }
        case .allTime:
            break // No additional filter
        }
        
        request.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: predicates)
        request.sortDescriptors = [NSSortDescriptor(keyPath: \Expense.createdAt, ascending: false)]
        
        do {
            return try viewContext.fetch(request)
        } catch {
            print("Error fetching expenses for export: \(error)")
            return []
        }
    }
    
    private func generateCSVContent(from expenses: [Expense]) -> String {
        var csvContent = "Date,Amount,Currency,Merchant,Category,Note,Source,Card Last 4\n"
        
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        
        for expense in expenses {
            let date = expense.createdAt.map { formatter.string(from: $0) } ?? ""
            let amount = expense.amount?.description ?? "0"
            let currency = expense.currency ?? "INR"
            let merchant = cleanCSVField(expense.merchant ?? "")
            let category = cleanCSVField(expense.category?.name ?? "Uncategorized")
            let note = cleanCSVField(expense.note ?? "")
            let source = expense.source ?? "manual"
            let last4 = expense.rawText?.contains("xx") == true ? extractLast4(from: expense.rawText ?? "") : ""
            
            csvContent += "\(date),\(amount),\(currency),\(merchant),\(category),\(note),\(source),\(last4)\n"
        }
        
        return csvContent
    }
    
    private func generateJSONData(from expenses: [Expense]) -> Data {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss'Z'"
        
        let expenseData = expenses.compactMap { expense -> [String: Any]? in
            let id = expense.id?.uuidString ?? ""
            let date = expense.createdAt.map { formatter.string(from: $0) } ?? ""
            let amount = expense.amount?.description ?? "0"
            let currency = expense.currency ?? "INR"
            let merchant = expense.merchant ?? ""
            let category = expense.category?.name ?? "Uncategorized"
            let note = expense.note ?? ""
            let source = expense.source ?? "manual"
            let status = expense.status ?? "posted"
            let createdAt = expense.createdAt.map { formatter.string(from: $0) } ?? ""
            let updatedAt = expense.updatedAt.map { formatter.string(from: $0) } ?? ""
            
            return [
                "id": id,
                "date": date,
                "amount": amount,
                "currency": currency,
                "merchant": merchant,
                "category": category,
                "note": note,
                "source": source,
                "status": status,
                "createdAt": createdAt,
                "updatedAt": updatedAt
            ]
        }
        
        let jsonObject: [String: Any] = [
            "exportedAt": formatter.string(from: Date()),
            "totalExpenses": expenses.count,
            "expenses": expenseData
        ]
        
        do {
            return try JSONSerialization.data(withJSONObject: jsonObject, options: .prettyPrinted)
        } catch {
            print("Error generating JSON: \(error)")
            return Data()
        }
    }
    
    private func getTopMerchants(from expenses: [Expense]) -> [(String, Int)] {
        let merchantCounts = Dictionary(grouping: expenses) { expense in
            expense.merchant ?? "Unknown"
        }.mapValues { $0.count }
        
        return merchantCounts.sorted { $0.value > $1.value }.prefix(10).map { ($0.key, $0.value) }
    }
    
    private func cleanCSVField(_ field: String) -> String {
        let cleaned = field.replacingOccurrences(of: "\"", with: "\"\"")
        return field.contains(",") || field.contains("\"") || field.contains("\n") ? "\"\(cleaned)\"" : cleaned
    }
    
    private func extractLast4(from text: String) -> String {
        let pattern = #"(?i)\b(?:xx|x|ending|last\s4)\D*([0-9]{4})\b"#
        
        if let regex = try? NSRegularExpression(pattern: pattern),
           let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
           let range = Range(match.range(at: 1), in: text) {
            return String(text[range])
        }
        
        return ""
    }
}

struct ExpenseReport {
    let timeframe: ExportTimeframe
    let totalExpenses: Int
    let totalAmount: Decimal
    let averageExpense: Decimal
    let categoryBreakdown: [String: Decimal]
    let monthlyBreakdown: [Date: Decimal]
    let sourceBreakdown: [String: Int]
    let topMerchants: [(String, Int)]
    let generatedAt: Date
}

enum ExportTimeframe: String, CaseIterable {
    case lastWeek = "Last Week"
    case lastMonth = "Last Month"
    case last3Months = "Last 3 Months"
    case lastYear = "Last Year"
    case allTime = "All Time"
    
    var filenameSuffix: String {
        switch self {
        case .lastWeek: return "LastWeek"
        case .lastMonth: return "LastMonth"
        case .last3Months: return "Last3Months"
        case .lastYear: return "LastYear"
        case .allTime: return "AllTime"
        }
    }
}