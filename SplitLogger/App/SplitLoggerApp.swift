//
//  SplitLoggerApp.swift
//  SplitLogger
//
//  Created on 24/08/25.
//

import SwiftUI
import AppIntents

@main
struct SplitLoggerApp: App {
    let persistenceController = PersistenceController.shared
    @AppStorage("appearanceMode") private var appearanceMode = "system"

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.managedObjectContext, persistenceController.container.viewContext)
                .onOpenURL { url in
                    AppEnvironment.shared.deepLinkService.handleDeepLink(url)
                }
                .onAppear {
                    updateAppearance(appearanceMode)
                }
        }
    }
    
    init() {
        if #available(iOS 16.0, *) {
            SplitLoggerShortcuts.updateAppShortcutParameters()
        }
    }
    
    private func updateAppearance(_ mode: String) {
        DispatchQueue.main.async {
            guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene else { return }
            
            switch mode {
            case "light":
                windowScene.windows.forEach { window in
                    window.overrideUserInterfaceStyle = .light
                }
            case "dark":
                windowScene.windows.forEach { window in
                    window.overrideUserInterfaceStyle = .dark
                }
            default:
                windowScene.windows.forEach { window in
                    window.overrideUserInterfaceStyle = .unspecified
                }
            }
        }
    }
}
