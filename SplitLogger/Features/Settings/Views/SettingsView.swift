//
//  SettingsView.swift
//  SplitLogger
//

import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var featureFlags: FeatureFlags
    @AppStorage("defaultCurrency") private var defaultCurrency = "INR"
    @AppStorage("enableNotifications") private var enableNotifications = false
    @AppStorage("enableFaceID") private var enableFaceID = false
    @AppStorage("syncEnabled") private var syncEnabled = false
    @AppStorage("appearanceMode") private var appearanceMode = "system"
    
    private let currencies = ["INR", "USD", "EUR", "GBP", "JPY"]
    private let appearanceModes = [
        ("system", "System"),
        ("light", "Light"),
        ("dark", "Dark")
    ]
    
    var body: some View {
        NavigationView {
            ScrollView {
                LazyVStack(spacing: 24) {
                    // Header Card
                    VStack(spacing: 16) {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Settings")
                                    .font(.title2)
                                    .fontWeight(.bold)
                                
                                Text("Customize your experience")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            }
                            
                            Spacer()
                            
                            Circle()
                                .fill(LinearGradient(
                                    colors: [Color(red: 0.4, green: 0.8, blue: 0.2), Color(red: 0.2, green: 0.7, blue: 0.4)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ))
                                .frame(width: 50, height: 50)
                                .overlay(
                                    Image(systemName: "gearshape.fill")
                                        .font(.title3)
                                        .foregroundColor(.white)
                                )
                        }
                    }
                    .padding(20)
                    .background(
                        RoundedRectangle(cornerRadius: 20)
                            .fill(Color(.systemBackground))
                            .shadow(color: .black.opacity(0.1), radius: 10, x: 0, y: 5)
                    )
                    .padding(.horizontal)
                    
                    // General Settings Card
                    ModernSettingsCard(
                        title: "General",
                        icon: "slider.horizontal.3",
                        iconColor: Color(red: 0.4, green: 0.8, blue: 0.2)
                    ) {
                        VStack(spacing: 16) {
                            ModernSettingsRow(
                                title: "Default Currency",
                                icon: "dollarsign.circle",
                                iconColor: Color(red: 0.4, green: 0.8, blue: 0.2)
                            ) {
                                Picker("Default Currency", selection: $defaultCurrency) {
                                    ForEach(currencies, id: \.self) { currency in
                                        Text(currency).tag(currency)
                                    }
                                }
                                .pickerStyle(.menu)
                            }
                            
                            ModernSettingsRow(
                                title: "Appearance",
                                icon: "paintbrush",
                                iconColor: .purple
                            ) {
                                Picker("Appearance", selection: $appearanceMode) {
                                    ForEach(appearanceModes, id: \.0) { (value, label) in
                                        Text(label).tag(value)
                                    }
                                }
                                .pickerStyle(.menu)
                                .onChange(of: appearanceMode) { _, newValue in
                                    updateAppearance(newValue)
                                }
                            }
                        }
                    }
                    
                    // Features Card
                    ModernSettingsCard(
                        title: "Features",
                        icon: "star.fill",
                        iconColor: .orange
                    ) {
                        VStack(spacing: 16) {
                            ModernToggleRow(
                                title: "Group Expenses",
                                subtitle: "Create groups and split expenses with friends",
                                icon: "person.3.fill",
                                iconColor: .blue,
                                isOn: $featureFlags.enableGroupExpenses
                            )
                            
                            ModernToggleRow(
                                title: "Advanced Analytics",
                                subtitle: "Detailed spending insights and trends",
                                icon: "chart.bar.fill",
                                iconColor: .indigo,
                                isOn: $featureFlags.enableAdvancedAnalytics
                            )
                            
                            ModernToggleRow(
                                title: "Budget Tracking",
                                subtitle: "Set and monitor spending limits",
                                icon: "target",
                                iconColor: Color(red: 0.4, green: 0.8, blue: 0.2),
                                isOn: $featureFlags.enableBudgetTracking
                            )
                            
                            ModernToggleRow(
                                title: "Export Features",
                                subtitle: "Export your data to various formats",
                                icon: "square.and.arrow.up",
                                iconColor: .teal,
                                isOn: $featureFlags.enableExportFeatures
                            )
                            
                            ModernToggleRow(
                                title: "Receipt Scanning",
                                subtitle: "Scan receipts to automatically extract expense details",
                                icon: "camera.viewfinder",
                                iconColor: .pink,
                                isOn: $featureFlags.enableReceiptScanning
                            )
                        }
                    }
                    
                    // Privacy & Security Card
                    ModernSettingsCard(
                        title: "Privacy & Security",
                        icon: "lock.shield.fill",
                        iconColor: .red
                    ) {
                        ModernToggleRow(
                            title: "Face ID/Touch ID",
                            subtitle: "Use biometric authentication to secure your data",
                            icon: "faceid",
                            iconColor: .red,
                            isOn: $enableFaceID
                        )
                    }
                    
                    // Notifications Card
                    ModernSettingsCard(
                        title: "Notifications",
                        icon: "bell.fill",
                        iconColor: .yellow
                    ) {
                        ModernToggleRow(
                            title: "Enable Notifications",
                            subtitle: "Get reminders to log expenses and spending insights",
                            icon: "bell.badge",
                            iconColor: .yellow,
                            isOn: $enableNotifications
                        )
                    }
                    
                    // Data & Sync Card
                    ModernSettingsCard(
                        title: "Data & Sync",
                        icon: "icloud.fill",
                        iconColor: .cyan
                    ) {
                        ModernToggleRow(
                            title: "Cloud Sync",
                            subtitle: "Sync your expenses across all your devices",
                            icon: "icloud.and.arrow.up",
                            iconColor: .cyan,
                            isOn: $syncEnabled
                        )
                    }
                    
                    // About Card
                    ModernSettingsCard(
                        title: "About",
                        icon: "info.circle.fill",
                        iconColor: .gray
                    ) {
                        VStack(spacing: 16) {
                            ModernInfoRow(title: "Version", value: "1.0.0", icon: "number.circle")
                            ModernInfoRow(title: "Build", value: "1", icon: "hammer.circle")
                        }
                    }
                    
                    // Support Card
                    ModernSettingsCard(
                        title: "Support",
                        icon: "questionmark.circle.fill",
                        iconColor: .mint
                    ) {
                        VStack(spacing: 12) {
                            ModernActionRow(
                                title: "Rate App",
                                icon: "star.circle",
                                iconColor: .yellow
                            ) {
                                // Add App Store rating functionality
                            }
                            
                            ModernActionRow(
                                title: "Contact Support",
                                icon: "envelope.circle",
                                iconColor: .blue
                            ) {
                                // Add support functionality
                            }
                            
                            ModernActionRow(
                                title: "Privacy Policy",
                                icon: "doc.text.circle",
                                iconColor: .indigo
                            ) {
                                // Add privacy policy
                            }
                        }
                    }
                    
                    // Data Management Card
                    ModernSettingsCard(
                        title: "Data Management",
                        icon: "externaldrive.fill",
                        iconColor: .orange
                    ) {
                        VStack(spacing: 12) {
                            ModernActionRow(
                                title: "Export Data",
                                icon: "square.and.arrow.up.circle",
                                iconColor: Color(red: 0.4, green: 0.8, blue: 0.2)
                            ) {
                                // Add export functionality
                            }
                            
                            ModernActionRow(
                                title: "Clear All Data",
                                icon: "trash.circle",
                                iconColor: .red,
                                isDestructive: true
                            ) {
                                // Add clear data functionality
                            }
                        }
                    }
                }
                .padding(.vertical)
            }
            .background(
                LinearGradient(
                    colors: [Color(.systemBackground), Color(.systemGray6).opacity(0.3)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .navigationTitle("")
            .navigationBarHidden(true)
            .onAppear {
                updateAppearance(appearanceMode)
            }
        }
    }
    
    private func updateAppearance(_ mode: String) {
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

struct ModernSettingsCard<Content: View>: View {
    let title: String
    let icon: String
    let iconColor: Color
    let content: Content
    
    init(title: String, icon: String, iconColor: Color, @ViewBuilder content: () -> Content) {
        self.title = title
        self.icon = icon
        self.iconColor = iconColor
        self.content = content()
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Image(systemName: icon)
                    .foregroundColor(iconColor)
                    .font(.title3)
                
                Text(title)
                    .font(.headline)
                    .fontWeight(.bold)
            }
            
            content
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

struct ModernSettingsRow<Content: View>: View {
    let title: String
    let icon: String
    let iconColor: Color
    let content: Content
    
    init(title: String, icon: String, iconColor: Color, @ViewBuilder content: () -> Content) {
        self.title = title
        self.icon = icon
        self.iconColor = iconColor
        self.content = content()
    }
    
    var body: some View {
        HStack {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .foregroundColor(iconColor)
                    .frame(width: 20)
                
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.medium)
            }
            
            Spacer()
            
            content
        }
        .padding(.vertical, 4)
    }
}

struct ModernToggleRow: View {
    let title: String
    let subtitle: String
    let icon: String
    let iconColor: Color
    @Binding var isOn: Bool
    
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .foregroundColor(iconColor)
                .font(.title3)
                .frame(width: 24)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                Text(subtitle)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.leading)
            }
            
            Spacer()
            
            Toggle("", isOn: $isOn)
                .toggleStyle(SwitchToggleStyle(tint: Color(red: 0.4, green: 0.8, blue: 0.2)))
        }
        .padding(.vertical, 4)
    }
}

struct ModernInfoRow: View {
    let title: String
    let value: String
    let icon: String
    
    var body: some View {
        HStack {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .foregroundColor(.gray)
                    .frame(width: 20)
                
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.medium)
            }
            
            Spacer()
            
            Text(value)
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .padding(.vertical, 4)
    }
}

struct ModernActionRow: View {
    let title: String
    let icon: String
    let iconColor: Color
    var isDestructive: Bool = false
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .foregroundColor(isDestructive ? .red : iconColor)
                    .frame(width: 20)
                
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(isDestructive ? .red : .primary)
                
                Spacer()
                
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}