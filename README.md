# SplitLogger

A SwiftUI expense tracker for iOS that turns a line of text into a saved expense. Paste or dictate something like *"Spent Rs. 450 at Swiggy"* — via Siri, a Shortcut, or the share sheet — and SplitLogger parses the amount, currency, merchant, and card, auto-categorizes it, de-duplicates against recent entries, and opens pre-filled for a one-tap save.

Built with SwiftUI + Core Data, organized in a clean feature-based architecture, with optional group splitting, budgets, insights, and CSV export gated behind feature flags.

---

## Highlights

- **Text → expense parsing** — `EnhancedParserService` extracts amount, currency (INR / USD / EUR), merchant, card last-4, and date from free-form text using regex patterns.
- **Smart categorization** — `CategoryClassifier` keyword-matches merchants/notes into Food & Dining, Transportation, Shopping, Entertainment, Utilities, Healthcare, and Groceries.
- **Duplicate protection** — `DedupService` hashes each expense (SHA-256 over amount + merchant + last-4 + a 5-minute time bucket) so the same charge captured twice isn't logged twice.
- **Siri & Shortcuts** — `ProcessExpenseTextIntent` + `AppShortcutsProvider` let you hand text to the app by voice; it's staged and the app opens to review.
- **Deep linking** — A `splitlogger://add?amount=&currency=&merchant=&note=` URL scheme drives the same add-expense flow from external automations.
- **Insights & budgets** — Spending breakdowns and budget tracking (`InsightsView`, `BudgetTrackingView`).
- **Export** — CSV/data export via `ExportService` and `ExportView`.
- **Appearance** — System / Light / Dark, persisted via `@AppStorage`.

---

## Screenshots

| Expenses Home | Add Expense | Insights — Categories |
|:---:|:---:|:---:|
| ![Personal home dashboard](screenshots/2.png) | ![Add expense form](screenshots/1.png) | ![Category insights](screenshots/3.png) |
| Totals, quick actions (Add / Parse SMS / Search), and recent expenses. | Manual entry — amount, currency, merchant, category, payment method. | Spend-by-category donut with timeframe filter. |

| Insights — Companions | Settings |
|:---:|:---:|
| ![Companion spending](screenshots/4.png) | ![Settings & feature flags](screenshots/5.png) |
| Split totals per companion with a contribution breakdown. | Preferences plus the feature-flag toggles (Groups, Analytics, Budget, Export, Receipt Scanning). |

---

## Architecture

```
SplitLogger/
├── SplitLogger.xcodeproj
└── SplitLogger/
    ├── App/
    │   ├── SplitLoggerApp.swift          # @main — wires Core Data, deep links, shortcuts, appearance
    │   └── Assets.xcassets
    ├── Core/
    │   ├── Models/
    │   │   ├── Data/
    │   │   │   ├── Persistence.swift              # PersistenceController (Core Data stack)
    │   │   │   └── SplitLogger.xcdatamodeld       # Core Data model (Expense, …)
    │   │   └── Domain/InsightsModels.swift
    │   ├── Services/
    │   │   ├── Services.swift             # AppEnvironment, ParserService, CategoryClassifier,
    │   │   │                              #   DedupService, DeepLinkService, ExpenseDraft
    │   │   ├── EnhancedParserService.swift
    │   │   ├── BudgetService.swift
    │   │   ├── CompanionService.swift
    │   │   └── ExportService.swift
    │   └── Utilities/
    │       ├── DesignSystem.swift         # Colors, spacing, shared style
    │       └── FeatureFlags.swift         # Toggles for Groups, Analytics, Export, Budget, Receipts
    ├── Extensions/
    │   └── Shortcuts/
    │       ├── AppShortcutsProvider.swift
    │       └── LogExpenseIntent.swift     # ProcessExpenseTextIntent (App Intent)
    └── Features/
        ├── Dashboard/   → ContentView, ModernDashboardView
        ├── Expenses/    → Add / Edit / Detail / Search expense views
        ├── Insights/    → InsightsView, ModernInsightsView
        ├── Personal/    → ModernPersonalView
        ├── Budget/      → BudgetTrackingView
        ├── Companion/   → CompanionSelectionView
        ├── Settings/    → SettingsView
        └── Export/      → ExportView
```

### Dependency wiring

`AppEnvironment.shared` (in `Services.swift`) is the composition root — it owns the `PersistenceController`, parser, classifier, dedup, and deep-link services. `SplitLoggerApp` injects the Core Data `managedObjectContext` into the environment and routes incoming URLs to `DeepLinkService`.

### The capture flow

```
Siri / Shortcut text ──► ProcessExpenseTextIntent
                              │ stores text in UserDefaults("shortcutExpenseText")
                              ▼
                         App opens ──► parse ──► classify ──► dedup check
                              │
                              ▼
                    AddExpenseView (pre-filled) ──► save to Core Data
```

The same `ExpenseDraft` is also producible from a `splitlogger://add?...` deep link.

---

## Feature flags

Several features ship behind flags in `FeatureFlags.swift` (persisted in `UserDefaults`):

| Flag | Default |
|------|---------|
| `enableGroupExpenses` | **off** |
| `enableAdvancedAnalytics` | on |
| `enableExportFeatures` | on |
| `enableBudgetTracking` | on |
| `enableReceiptScanning` | **off** |

Group splitting and receipt scanning are works-in-progress, hence off by default.

---

## Requirements

- **Xcode 16** or later
- **iOS 18.5+** deployment target
- Swift 5.0
- App Intents / Shortcuts features require a **physical device** (Siri & Shortcuts don't run in the Simulator)

---

## Build & Run

1. Open `SplitLogger.xcodeproj` in Xcode.
2. In **Signing & Capabilities**, select your development team and set a unique bundle identifier (the project ships with `com.example.SplitLogger` and a blank team — you must set your own).
3. Select an iOS 18.5+ simulator or device.
4. `Cmd + R` to build and run.
5. To exercise the voice flow, run on a device, launch once so the shortcut registers, then say *"Hey Siri, Process Expense Text"* or run the shortcut from the Shortcuts app.

### Testing the deep link

With the app installed, open this URL on the device (e.g. from Notes or Safari):

```
splitlogger://add?amount=450&currency=INR&merchant=Swiggy&note=Lunch
```

The app opens to a pre-filled add-expense screen.

---

## Roadmap

- Finish group expense splitting and settle-up (currently flag-gated)
- Receipt scanning (Vision / DataScanner) to populate drafts from photos
- iCloud sync for the Core Data store
- Richer date parsing in the text parser (currently defaults to "now")
- Home-screen widgets for quick capture and spend summary

---

## License

MIT.
