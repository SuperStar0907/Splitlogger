//
//  LogExpenseIntent.swift
//  SplitLogger
//

import AppIntents
import CoreData
import Foundation

@available(iOS 16.0, *)
struct ProcessExpenseTextIntent: AppIntent {
    static var title: LocalizedStringResource = "Process Expense Text"
    static var description = IntentDescription("Parse text from SMS or message and open app to review expense")
    
    @Parameter(title: "Text to Parse", description: "SMS or text containing expense information")
    var textInput: String
    
    func perform() async throws -> some IntentResult & ProvidesDialog {
        // Store the text in UserDefaults so the app can access it
        UserDefaults.standard.set(textInput, forKey: "shortcutExpenseText")
        
        // Return success message
        return .result(dialog: "Expense text processed. Opening SplitLogger to review and save.")
    }
}