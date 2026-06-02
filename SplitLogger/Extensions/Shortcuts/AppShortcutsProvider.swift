//
//  AppShortcutsProvider.swift
//  SplitLogger
//

import AppIntents

@available(iOS 16.0, *)
struct SplitLoggerShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        return [
            AppShortcut(
                intent: ProcessExpenseTextIntent(),
                phrases: [
                    "Log expense from text in \(.applicationName)",
                    "Parse expense message in \(.applicationName)",
                    "Add expense from SMS in \(.applicationName)"
                ],
                shortTitle: "Log from Text",
                systemImageName: "doc.text"
            )
        ]
    }
}