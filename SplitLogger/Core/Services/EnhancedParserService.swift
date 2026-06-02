//
//  EnhancedParserService.swift
//  SplitLogger
//

import Foundation

// MARK: - Enhanced ParserService
class EnhancedParserService {
    
    // Bank-specific patterns for better parsing
    private let bankPatterns = [
        "sbi": BankPattern(
            amountPattern: #"(?i)debited by ([0-9,]+(?:\.[0-9]{1,2})?)"#,
            merchantPattern: #"(?i)trf to ([A-Z0-9 .&-]{2,30})(?:\s+(?:Refno|on date|If not))"#,
            cardPattern: #"(?i)A/C ([A-Z0-9]{4})"#
        ),
        "au": BankPattern(
            amountPattern: #"(?i)INR ([0-9,]+(?:\.[0-9]{1,2})?) spent"#,
            merchantPattern: #"(?i)spent at (?:UPI/)?([A-Z0-9 .&*/-]{2,40}) on"#,
            cardPattern: #"(?i)Card x([0-9]{4})"#
        ),
        "hdfc": BankPattern(
            amountPattern: #"(?i)Spent Rs\.([0-9,]+(?:\.[0-9]{1,2})?)"#,
            merchantPattern: #"(?i)At ([A-Z0-9 .&*/-]{2,40}) On"#,
            cardPattern: #"(?i)Card ([0-9]{4})"#
        ),
        "icici": BankPattern(
            amountPattern: #"(?i)INR ([0-9,]+(?:\.[0-9]{1,2})?) spent"#,
            merchantPattern: #"(?i)on [0-9-]{5,11} on ([A-Z0-9 .&/-]+)(?:\.|$)"#,
            cardPattern: #"(?i)Card XX([0-9]{4})"#
        )
    ]
    
    func parse(text: String) -> ExpenseDraft {
        let detectedBank = detectBank(from: text)
        let amount = extractAmount(from: text, bank: detectedBank)
        let currency = extractCurrency(from: text) ?? "INR"
        let merchant = extractMerchant(from: text, bank: detectedBank)
        let last4 = extractLast4(from: text, bank: detectedBank)
        let date = extractDate(from: text) ?? Date()
        let transactionType = detectTransactionType(from: text)
        let paymentMethod = mapBankToPaymentMethod(detectedBank)
        let category = classifyExpenseCategory(merchant: merchant, note: cleanNote(from: text))
        
        return ExpenseDraft(
            amount: amount,
            currency: currency,
            merchant: merchant,
            note: cleanNote(from: text),
            last4: last4,
            date: date,
            source: detectedBank ?? "parser",
            rawText: text,
            transactionType: transactionType,
            category: category,
            paymentMethod: paymentMethod
        )
    }
    
    private func detectBank(from text: String) -> String? {
        let lowercaseText = text.lowercased()
        
        // Check for specific bank signatures in the SMS
        if lowercaseText.contains("-sbi") || lowercaseText.contains("sbi") {
            return "sbi"
        }
        if lowercaseText.contains("au bank") || lowercaseText.contains("aubank") {
            return "au"
        }
        if lowercaseText.contains("hdfc") {
            return "hdfc"
        }
        if lowercaseText.contains("icici") {
            return "icici"
        }
        if lowercaseText.contains("axis") { return "axis" }
        if lowercaseText.contains("kotak") { return "kotak" }
        if lowercaseText.contains("paytm") { return "paytm" }
        if lowercaseText.contains("gpay") || lowercaseText.contains("google pay") { return "gpay" }
        if lowercaseText.contains("phonepe") { return "phonepe" }
        
        return nil
    }
    
    private func mapBankToPaymentMethod(_ bank: String?) -> String? {
        guard let bank = bank else { return nil }

        switch bank.lowercased() {
        case "hdfc":
            return "Credit Card"
        case "sbi":
            return "Bank Account"
        case "au":
            return "Credit Card"
        case "icici":
            return "Credit Card"
        default:
            return nil
        }
    }
    
    private func classifyExpenseCategory(merchant: String?, note: String?) -> String? {
        let text = [(merchant ?? ""), (note ?? "")].joined(separator: " ").lowercased()
        
        // Food categories
        if text.contains("swiggy") || text.contains("zomato") || text.contains("domino") || 
           text.contains("mcdonald") || text.contains("kfc") || text.contains("burger") ||
           text.contains("pizza") || text.contains("restaurant") {
            return "Fast Food"
        }
        
        if text.contains("grocery") || text.contains("supermarket") || text.contains("vegetables") ||
           text.contains("fruits") || text.contains("market") || text.contains("fresh") {
            return "Groceries"
        }
        
        if text.contains("juice") || text.contains("coffee") || text.contains("tea") || 
           text.contains("starbucks") || text.contains("cafe") || text.contains("bar") {
            return "Drinks"
        }
        
        if text.contains("salad") || text.contains("organic") || text.contains("healthy") ||
           text.contains("fitness") || text.contains("protein") {
            return "Healthy"
        }
        
        // Other categories
        if text.contains("uber") || text.contains("ola") || text.contains("taxi") || 
           text.contains("metro") || text.contains("bus") || text.contains("train") ||
           text.contains("flight") || text.contains("petrol") || text.contains("gas") {
            return "Transportation"
        }
        
        if text.contains("amazon") || text.contains("flipkart") || text.contains("mall") ||
           text.contains("store") || text.contains("shop") || text.contains("myntra") {
            return "Shopping"
        }
        
        if text.contains("movie") || text.contains("netflix") || text.contains("spotify") ||
           text.contains("game") || text.contains("theatre") || text.contains("cinema") ||
           text.contains("bookmyshow") {
            return "Entertainment"
        }
        
        if text.contains("electricity") || text.contains("water") || text.contains("internet") ||
           text.contains("phone") || text.contains("mobile") || text.contains("broadband") {
            return "Utilities"
        }
        
        if text.contains("hospital") || text.contains("doctor") || text.contains("medicine") ||
           text.contains("pharmacy") || text.contains("medical") {
            return "Healthcare"
        }
        
        return "Other"
    }
    
    private func extractAmount(from text: String, bank: String?) -> Decimal? {
        // Bank-specific patterns first
        if let bank = bank, let pattern = bankPatterns[bank] {
            if let amount = extractAmountWithPattern(pattern.amountPattern, from: text) {
                return amount
            }
        }

        // Generic patterns
        let patterns = [
            #"(?i)\b(?:INR|Rs\.?)\s*([0-9]{1,3}(?:,[0-9]{3})*(?:\.[0-9]{1,2})?)\b"#,
            #"(?i)₹\s*([0-9]{1,3}(?:,[0-9]{3})*(?:\.[0-9]{1,2})?)\b"#,
            #"(?i)\$\s*([0-9]{1,3}(?:,[0-9]{3})*(?:\.[0-9]{1,2})?)\b"#,
            #"(?i)amount[:\s]+([0-9]{1,3}(?:,[0-9]{3})*(?:\.[0-9]{1,2})?)\b"#,
            #"(?i)debited[:\s]+(?:rs\.?|inr|₹)?\s*([0-9]{1,3}(?:,[0-9]{3})*(?:\.[0-9]{1,2})?)\b"#,
            #"\b([0-9]{1,3}(?:,[0-9]{3})*(?:\.[0-9]{1,2})?)\b"#
        ]

        for pattern in patterns {
            if let amount = extractAmountWithPattern(pattern, from: text) {
                return amount
            }
        }

        return nil
    }
    
    private func extractAmountWithPattern(_ pattern: String, from text: String) -> Decimal? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let range = Range(match.range(at: 1), in: text) else {
            return nil
        }
        
        let amountString = String(text[range]).replacingOccurrences(of: ",", with: "")
        if let decimal = Decimal(string: amountString), decimal > 0 {
            return decimal
        }
        
        return nil
    }
    
    private func extractCurrency(from text: String) -> String? {
        if text.localizedCaseInsensitiveContains("INR") || text.localizedCaseInsensitiveContains("Rs") || text.contains("₹") {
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
    
    private func extractMerchant(from text: String, bank: String?) -> String? {
        // Bank-specific patterns first
        if let bank = bank, let pattern = bankPatterns[bank] {
            if let merchant = extractWithPattern(pattern.merchantPattern, from: text) {
                return cleanMerchantName(merchant)
            }
        }

        let patterns = [
            #"(?i)(?:at|to)\s+([A-Z0-9 .&*/-]{2,50})"#,
            #"(?i)merchant[:\s]+([A-Z0-9 .&*/-]{2,50})"#,
            #"(?i)spent\s+at\s+([A-Z0-9 .&*/-]{2,50})"#,
            #"(?i)payment\s+to\s+([A-Z0-9 .&*/-]{2,50})"#,
            #"(?i)transaction\s+at\s+([A-Z0-9 .&*/-]{2,50})"#
        ]

        for pattern in patterns {
            if let merchant = extractWithPattern(pattern, from: text) {
                return cleanMerchantName(merchant)
            }
        }

        return nil
    }
    
    private func extractLast4(from text: String, bank: String?) -> String? {
        // Bank-specific patterns first
        if let bank = bank, let pattern = bankPatterns[bank] {
            if let last4 = extractWithPattern(pattern.cardPattern, from: text) {
                return last4
            }
        }
        
        let patterns = [
            #"(?i)\b(?:xx|x|ending|last\s4)\D*([0-9]{4})\b"#,
            #"(?i)card\s*(?:no\.?|number)?\s*(?:xx|x)*([0-9]{4})\b"#,
            #"(?i)\*{4}([0-9]{4})\b"#
        ]
        
        for pattern in patterns {
            if let last4 = extractWithPattern(pattern, from: text) {
                return last4
            }
        }
        
        return nil
    }
    
    private func extractDate(from text: String) -> Date? {
        let patterns = [
            #"(?i)\b([0-3]?[0-9])[-/.]([01]?[0-9])[-/.]([0-9]{2,4})\b"#,
            #"(?i)\b([0-9]{1,2})\s+(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)\s+([0-9]{2,4})\b"#,
            #"(?i)on\s+([0-9]{1,2}[-/][0-9]{1,2}[-/][0-9]{2,4})"#
        ]
        
        let formatter = DateFormatter()
        
        for pattern in patterns {
            if let dateString = extractWithPattern(pattern, from: text) {
                // Try different date formats
                let formats = ["dd/MM/yyyy", "dd-MM-yyyy", "dd.MM.yyyy", "d MMM yyyy"]
                
                for format in formats {
                    formatter.dateFormat = format
                    if let date = formatter.date(from: dateString) {
                        return date
                    }
                }
            }
        }
        
        return Date() // Default to current date
    }
    
    private func detectTransactionType(from text: String) -> String {
        let lowercaseText = text.lowercased()
        
        if lowercaseText.contains("debit") || lowercaseText.contains("spent") || lowercaseText.contains("payment") {
            return "debit"
        }
        if lowercaseText.contains("credit") || lowercaseText.contains("refund") || lowercaseText.contains("cashback") {
            return "credit"
        }
        if lowercaseText.contains("transfer") || lowercaseText.contains("upi") {
            return "transfer"
        }
        
        return "expense"
    }
    
    private func cleanNote(from text: String) -> String? {
        var cleanedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        
        // Remove common SMS prefixes/suffixes
        let prefixesToRemove = ["Dear Customer,", "Hi,", "Alert:", "SMS:", "Notification:"]
        let suffixesToRemove = ["Thank you", "Regards", "Team", "Do not reply"]
        
        for prefix in prefixesToRemove {
            if cleanedText.hasPrefix(prefix) {
                cleanedText = String(cleanedText.dropFirst(prefix.count)).trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }
        
        for suffix in suffixesToRemove {
            if cleanedText.hasSuffix(suffix) {
                cleanedText = String(cleanedText.dropLast(suffix.count)).trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }
        
        return cleanedText.isEmpty ? nil : cleanedText
    }
    
    private func cleanMerchantName(_ merchant: String) -> String {
        var cleaned = merchant
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        
        // Remove common noise words but preserve merchant-specific formatting
        let noisePatterns = [
            #"\s+(?:on|at|from|via)\s+[0-9-]+$"#, // Remove trailing date references
            #"\s+(?:refno|ref)\s*:?\s*[A-Z0-9]+$"#, // Remove reference numbers
            #"\s+(?:if not|not you|call|sms)\s+.*$"#, // Remove security instructions
        ]
        
        for pattern in noisePatterns {
            if let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) {
                cleaned = regex.stringByReplacingMatches(
                    in: cleaned,
                    range: NSRange(cleaned.startIndex..., in: cleaned),
                    withTemplate: ""
                )
            }
        }
        
        return cleaned.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    }
    
    private func extractWithPattern(_ pattern: String, from text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let range = Range(match.range(at: 1), in: text) else {
            return nil
        }
        
        return String(text[range]).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

struct BankPattern {
    let amountPattern: String
    let merchantPattern: String
    let cardPattern: String
}