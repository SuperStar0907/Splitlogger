//
//  ExportView.swift
//  SplitLogger
//

import SwiftUI
import CoreData

struct ExportView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var appEnvironment: AppEnvironment
    
    @State private var selectedTimeframe: ExportTimeframe = .lastMonth
    @State private var selectedFormat: ExportFormat = .csv
    @State private var isExporting = false
    @State private var exportedURL: URL?
    @State private var showingShareSheet = false
    @State private var expenseReport: ExpenseReport?
    
    private var exportService: ExportService {
        ExportService(viewContext: viewContext)
    }
    
    enum ExportFormat: String, CaseIterable {
        case csv = "CSV"
        case json = "JSON"
    }
    
    var body: some View {
        NavigationView {
            VStack(spacing: 24) {
                // Export Options
                VStack(alignment: .leading, spacing: 16) {
                    Text("Export Options")
                        .font(.headline)
                    
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Time Period")
                            .font(.subheadline)
                            .fontWeight(.medium)
                        
                        Picker("Time Period", selection: $selectedTimeframe) {
                            ForEach(ExportTimeframe.allCases, id: \.self) { timeframe in
                                Text(timeframe.rawValue).tag(timeframe)
                            }
                        }
                        .pickerStyle(MenuPickerStyle())
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Format")
                            .font(.subheadline)
                            .fontWeight(.medium)
                        
                        Picker("Format", selection: $selectedFormat) {
                            ForEach(ExportFormat.allCases, id: \.self) { format in
                                Text(format.rawValue).tag(format)
                            }
                        }
                        .pickerStyle(SegmentedPickerStyle())
                    }
                }
                .padding()
                .background(Color(.systemGray6))
                .cornerRadius(16)
                
                // Report Preview
                if let report = expenseReport {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Export Preview")
                            .font(.headline)
                        
                        VStack(spacing: 12) {
                            HStack {
                                Text("Total Expenses:")
                                    .fontWeight(.medium)
                                Spacer()
                                Text("\(report.totalExpenses)")
                            }
                            
                            HStack {
                                Text("Total Amount:")
                                    .fontWeight(.medium)
                                Spacer()
                                Text("₹\(report.totalAmount.description)")
                            }
                            
                            HStack {
                                Text("Average Expense:")
                                    .fontWeight(.medium)
                                Spacer()
                                Text("₹\(report.averageExpense.description)")
                            }
                            
                            HStack {
                                Text("Top Category:")
                                    .fontWeight(.medium)
                                Spacer()
                                if let topCategory = report.categoryBreakdown.max(by: { $0.value < $1.value }) {
                                    Text("\(topCategory.key) (₹\(topCategory.value.description))")
                                }
                            }
                        }
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    }
                    .padding()
                    .background(Color(.systemGray6))
                    .cornerRadius(16)
                }
                
                // Export Button
                Button(action: performExport) {
                    HStack {
                        if isExporting {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                .scaleEffect(0.8)
                        } else {
                            Image(systemName: "square.and.arrow.up")
                        }
                        
                        Text(isExporting ? "Exporting..." : "Export Data")
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.blue)
                    .foregroundColor(.white)
                    .cornerRadius(12)
                }
                .disabled(isExporting)
                
                if exportedURL != nil {
                    Button("Share Exported File") {
                        showingShareSheet = true
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.green)
                    .foregroundColor(.white)
                    .cornerRadius(12)
                }
                
                Spacer()
            }
            .padding()
            .navigationTitle("Export Data")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .onAppear {
                generatePreview()
            }
            .onChange(of: selectedTimeframe) {
                generatePreview()
            }
            .sheet(isPresented: $showingShareSheet) {
                if let url = exportedURL {
                    ShareSheet(items: [url])
                }
            }
        }
    }
    
    private func generatePreview() {
        expenseReport = exportService.generateExpenseReport(timeframe: selectedTimeframe)
    }
    
    private func performExport() {
        isExporting = true
        
        DispatchQueue.global(qos: .userInitiated).async {
            let url: URL?
            
            switch selectedFormat {
            case .csv:
                url = exportService.exportExpensesToCSV(timeframe: selectedTimeframe)
            case .json:
                url = exportService.exportExpensesToJSON(timeframe: selectedTimeframe)
            }
            
            DispatchQueue.main.async {
                isExporting = false
                exportedURL = url
                
                if url != nil {
                    // Automatically show share sheet
                    showingShareSheet = true
                }
            }
        }
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}