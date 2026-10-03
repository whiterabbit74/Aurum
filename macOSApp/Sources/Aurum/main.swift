import SwiftUI
import LightweightChartsNative
import UniformTypeIdentifiers
import Foundation
import Security

@main
struct AurumApp: App {
    @AppStorage("aurum.theme") private var theme = Theme.system.rawValue

    init() {
        if let index = CommandLine.arguments.firstIndex(of: "--import-path"), index + 1 < CommandLine.arguments.count {
            let path = CommandLine.arguments[index + 1]
            let store = FinanceStore()
            let files = (try? FileManager.default.contentsOfDirectory(at: URL(fileURLWithPath: path), includingPropertiesForKeys: nil))?.filter { ["json", "csv"].contains($0.pathExtension.lowercased()) } ?? []
            let imported = files.reduce(0) { total, file in
                total + ((try? file.pathExtension.lowercased() == "json" ? store.importJSON(from: file) : store.importCSV(from: file)) ?? 0)
            }
            print("Imported \(imported) transactions from \(files.count) files")
            Foundation.exit(EXIT_SUCCESS)
        }
        if CommandLine.arguments.contains("--self-test") {
            let records = JSONImporter.records(from: [["transaction_date": "2026-01-01", "transaction_amount": -12.5, "merchant_name": "Market"]])
            let normalized = records.compactMap(JSONImporter.normalize)
            precondition(normalized.count == 1 && normalized[0].type == .income && normalized[0].description == "Market")
            let nested: [String: Any] = ["accounts": [["name": "Chase", "transactions": [["date": "2026-01-02", "amount": 25, "direction": "debit"]]]]]
            precondition(JSONImporter.records(from: nested).count == 1)
            precondition(JSONImporter.normalize(["date": "2026-01-03", "amount": 500, "type": "credit_card_payment"])?.type == .transfer)
            precondition(JSONImporter.normalize(["date": "2026-01-05", "normalized_amount": 40, "name": "Pay"])?.type == .income)
            let full: [String: Any] = ["id": "bank-1", "date": "2026-01-04", "posted_at": "2026-01-04T18:30:00Z", "amount": 27.41, "currency": "USD", "direction": "debit", "merchant": "ARCO", "description": "ARCO 15531 SAN PABLO", "institution": "Citi", "last4": "6832", "category": ["primary": "transportation", "detailed": "transportation_fuel"], "pending": false, "location": ["city": "Richmond", "state": "CA"]]
            let fullItem = JSONImporter.normalize(full)!
            let stored = try! JSONEncoder().encode(fullItem)
            let restored = try! JSONDecoder().decode(TransactionItem.self, from: stored)
            precondition(restored.externalID == "bank-1" && restored.merchant == "ARCO" && restored.currency == "USD" && restored.categoryDetailed == "transportation_fuel" && restored.location?.city == "Richmond" && restored.sourceJSON != nil)
            let duplicateCategories = [RemoteCategory(id: 1, name: "Old", kind: "expense", parentID: nil), RemoteCategory(id: 1, name: "New", kind: "expense", parentID: nil)]
            precondition(FinanceStore.categoryNamesByID(duplicateCategories)[1] == "New")
            print("JSON importer self-test: passed")
            Foundation.exit(EXIT_SUCCESS)
        }
    }

    var body: some Scene {
        WindowGroup("Aurum") {
            ContentView(theme: Binding(
                get: { Theme(rawValue: theme) ?? .system },
                set: { theme = $0.rawValue }
            ))
            .frame(minWidth: 980, minHeight: 640)
        }
        .windowStyle(.hiddenTitleBar)
        WindowGroup("Settings", id: "settings") {
            SettingsWindow()
        }
        .commands {
            SidebarCommands()
        }
    }
}

enum Theme: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var label: String { rawValue.capitalized }
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

struct ContentView: View {
    @Environment(\.openWindow) private var openWindow
    @Binding var theme: Theme
    @State private var selection = "Dashboard"
    @State private var transactionCategory: String?
    @State private var transactionSubcategory: String?
    @State private var transactionAccount: String?
    @State private var transactionMonth: String?
    @StateObject private var store = FinanceStore()

    private let navigation = [
        ("Dashboard", "rectangle.grid.2x2"),
        ("Net Worth", "chart.line.uptrend.xyaxis"),
        ("Cash Flow", "arrow.up.arrow.down"),
        ("Transactions", "arrow.left.arrow.right"),
        ("Accounts", "building.columns"),
        ("Categories", "square.grid.2x2"),
        ("Budgets", "target"),
        ("Goals", "flag"),
        ("Reports", "chart.bar.xaxis"),
        ("Advice", "lightbulb"),
        ("ROI Calculator", "percent"),
        ("Recurring", "arrow.clockwise"),
    ]

    var body: some View {
        HSplitView {
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    LogoMark()
                    Text("Aurum")
                        .font(.system(size: 18, weight: .semibold, design: .rounded))
                    Spacer()
                }
                .padding(.horizontal, 18)
                .padding(.top, 18)
                .padding(.bottom, 20)

                List(selection: $selection) {
                    Section("Overview") {
                        ForEach(navigation, id: \.0) { item in
                            Label(item.0, systemImage: item.1).tag(item.0)
                        }
                    }
                    Section("Workspace") {
                        Button { openWindow(id: "settings") } label: {
                            Label("Settings", systemImage: "gearshape")
                        }
                        .buttonStyle(.plain)
                    }
                }
                .listStyle(.sidebar)

                Divider()
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Image(systemName: "person.crop.circle.fill")
                            .foregroundStyle(.secondary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Personal workspace").font(.caption.weight(.medium))
                            Text("Aurum").font(.caption2).foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    ConnectionBadge(status: store.connectionStatus, count: store.transactions.count)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(16)
            }
            .frame(minWidth: 210, idealWidth: 230, maxWidth: 280)
            .layoutPriority(1)

            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    themeMenu
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 10)
                .background(Color.surface0)
                Divider()
                pageView
                    .frame(minWidth: 680, maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.surface0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task { await store.refreshRemote() }
        .preferredColorScheme(theme.colorScheme)
    }

    private var themeMenu: some View {
        Menu {
            ForEach(Theme.allCases) { item in
                Button(item.label) { theme = item }
            }
        } label: {
            Label("Theme: \(theme.label)", systemImage: "circle.lefthalf.filled")
        }
        .menuStyle(.borderlessButton)
        .help("Choose the appearance for the whole app")
    }

    @ViewBuilder private var pageView: some View {
        switch selection {
        case "Dashboard": DashboardView(store: store) { category, month in
            transactionCategory = category
            transactionSubcategory = nil
            transactionAccount = nil
            transactionMonth = month
            selection = "Transactions"
        }
        case "Transactions": TransactionsView(store: store, initialCategory: transactionCategory, initialSubcategory: transactionSubcategory, initialAccount: transactionAccount, initialMonth: transactionMonth)
        default: WorkspaceView(title: selection, store: store, theme: $theme) { account in
            transactionAccount = account
            transactionCategory = nil
            transactionSubcategory = nil
            transactionMonth = nil
            selection = "Transactions"
        } onCategorySelected: { category, subcategory in
            transactionCategory = category
            transactionSubcategory = subcategory
            transactionAccount = nil
            transactionMonth = nil
            selection = "Transactions"
        } onMonthSelected: { month in
            transactionMonth = month
            transactionCategory = nil
            transactionSubcategory = nil
            transactionAccount = nil
            selection = "Transactions"
        }
        }
    }
}

struct SettingsWindow: View {
    @AppStorage("aurum.theme") private var themeRaw = Theme.system.rawValue
    @StateObject private var store = FinanceStore()

    private var theme: Binding<Theme> {
        Binding(
            get: { Theme(rawValue: themeRaw) ?? .system },
            set: { themeRaw = $0.rawValue }
        )
    }

    var body: some View {
        SettingsView(store: store)
            .frame(minWidth: 560, idealWidth: 620, minHeight: 520, idealHeight: 620)
            .task { await store.refreshRemote() }
            .preferredColorScheme(theme.wrappedValue.colorScheme)
    }
}

struct DashboardView: View {
    @ObservedObject var store: FinanceStore
    let onCategorySelected: (String, String) -> Void
    @State private var selectedMonth = FinanceStore.currentMonthKey
    @AppStorage("aurum.dashboard.capitalRange") private var capitalRange = "1y"

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Good morning, Dmitrii")
                            .font(.system(size: 28, weight: .semibold, design: .rounded))
                        Text("Here is your financial overview.")
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    HStack(spacing: 6) {
                        Text("Month").foregroundStyle(.secondary)
                        Menu {
                            ForEach(monthOptions, id: \.self) { month in
                                Button(monthLabel(month)) { selectedMonth = month }
                            }
                        } label: {
                            selectorLabel(monthLabel(selectedMonth))
                        }
                        .menuStyle(.borderlessButton)
                        .frame(width: 94)
                        Text("Year").foregroundStyle(.secondary)
                        Menu {
                            ForEach(yearOptions, id: \.self) { year in
                                Button(year) { selectYear(year) }
                            }
                        } label: {
                            selectorLabel(selectedYear)
                        }
                        .menuStyle(.borderlessButton)
                        .frame(width: 86)
                    }
                }

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                    MetricCard(title: "Real income", value: store.income(forMonth: selectedMonth).formatted(.currency(code: UserDefaults.standard.string(forKey: "aurum.displayCurrency") ?? "USD")), delta: "paychecks, refunds", tint: .green)
                    MetricCard(title: "Spent", value: store.expenses(forMonth: selectedMonth).formatted(.currency(code: UserDefaults.standard.string(forKey: "aurum.displayCurrency") ?? "USD")), delta: "excludes transfers", tint: .red)
                    MetricCard(title: "Net", value: store.net(forMonth: selectedMonth).formatted(.currency(code: UserDefaults.standard.string(forKey: "aurum.displayCurrency") ?? "USD")), delta: "income minus spending", tint: store.net(forMonth: selectedMonth) >= 0 ? .green : .red)
                    MetricCard(title: "Savings rate", value: store.savingsRate(forMonth: selectedMonth).formatted(.percent.precision(.fractionLength(1))), delta: "share left after spending", tint: .orange)
                }

                VStack(alignment: .leading, spacing: 14) {
                    Card {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Capital").font(.headline)
                                    Text(store.capitalValue.formatted(.currency(code: UserDefaults.standard.string(forKey: "aurum.displayCurrency") ?? "USD")))
                                        .font(.title2.weight(.semibold))
                                        .contentTransition(.numericText())
                                }
                                Spacer()
                                Picker("Capital period", selection: $capitalRange) {
                                    ForEach(["30d", "90d", "1y", "3y", "5y", "all"], id: \.self) { range in
                                        Text(range.uppercased()).tag(range)
                                    }
                                }
                                .pickerStyle(.segmented)
                                .frame(width: 300)
                            }
                            if store.connectionStatus.hasPrefix("Connecting") {
                                ProgressView().frame(maxWidth: .infinity, minHeight: 260)
                            } else {
                                NetWorthChart(values: store.capitalHistory)
                                    .frame(height: 260)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)

                    Card {
                        VStack(alignment: .leading, spacing: 14) {
                            Text("Spending by category").font(.headline)
                            let categoryTotals = store.categoryTotals(forMonth: selectedMonth)
                            ForEach(Array(categoryTotals.prefix(4).enumerated()), id: \.offset) { index, row in
                                CategoryRow(name: row.name, value: row.amount.formatted(.currency(code: UserDefaults.standard.string(forKey: "aurum.displayCurrency") ?? "USD")), share: store.categoryShare(row.amount, total: store.expenses(forMonth: selectedMonth)), color: [.blue, .orange, .green, .purple][index]) { onCategorySelected(row.name, selectedMonth) }
                            }
                            if categoryTotals.isEmpty { Text("No expense data loaded yet.").foregroundStyle(.secondary) }
                            Spacer(minLength: 0)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(30)
            .frame(maxWidth: 1180, alignment: .leading)
        }
        .task(id: capitalRange) { await store.refreshCapital(range: capitalRange) }
    }

    private var selectedYear: String { String(selectedMonth.prefix(4)) }

    private var yearOptions: [String] {
        Set(store.availableMonths.map { String($0.prefix(4)) } + [selectedYear]).sorted(by: >)
    }

    private var monthOptions: [String] {
        let options = store.availableMonths.filter { $0.hasPrefix(selectedYear) }.sorted()
        return options.isEmpty ? [selectedMonth] : options
    }

    private func monthLabel(_ key: String) -> String {
        guard let month = Int(key.suffix(2)), (1...12).contains(month) else { return key }
        return Calendar.current.shortMonthSymbols[month - 1]
    }

    private func selectYear(_ year: String) {
        let candidate = "\(year)-\(selectedMonth.suffix(2))"
        selectedMonth = store.availableMonths.contains(candidate)
            ? candidate
            : (store.availableMonths.first { $0.hasPrefix("\(year)-") } ?? candidate)
    }

    private func selectorLabel(_ text: String) -> some View {
        HStack(spacing: 4) {
            Text(text)
        }
        .foregroundStyle(.primary)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(Color.surface1, in: RoundedRectangle(cornerRadius: 6))
    }
}

struct TransactionsView: View {
    @ObservedObject var store: FinanceStore
    let initialCategory: String?
    let initialSubcategory: String?
    let initialAccount: String?
    let initialMonth: String?
    @State private var showingAdd = false
    @State private var showingImporter = false
    @State private var search = ""
    @State private var categoryFilter: String?
    @State private var subcategoryFilter: String?
    @State private var accountFilter: String?
    @State private var monthFilter: String?
    @State private var filterType: TransactionType? = nil
    @State private var page = 1
    @State private var importMessage: String?
    @State private var selectedTransaction: TransactionItem?
    @AppStorage("aurum.transactions.pageSize") private var pageSize = 50

    init(store: FinanceStore, initialCategory: String? = nil, initialSubcategory: String? = nil, initialAccount: String? = nil, initialMonth: String? = nil) {
        self.store = store
        self.initialCategory = initialCategory
        self.initialSubcategory = initialSubcategory
        self.initialAccount = initialAccount
        self.initialMonth = initialMonth
        _categoryFilter = State(initialValue: initialCategory)
        _subcategoryFilter = State(initialValue: initialSubcategory)
        _accountFilter = State(initialValue: initialAccount)
        _monthFilter = State(initialValue: initialMonth)
    }

    private var topLevelCategories: [RemoteCategory] {
        store.categories
            .filter { category in
                guard category.parentID == nil else { return false }
                switch filterType {
                case .expense: return category.kind == "expense"
                case .income: return category.kind == "income"
                case .transfer: return false
                case nil: return true
                }
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private var selectedCategoryID: Int? {
        topLevelCategories.first { $0.name == categoryFilter }?.id
    }

    private var subcategories: [RemoteCategory] {
        guard let selectedCategoryID else { return [] }
        return store.categories
            .filter { $0.parentID == selectedCategoryID }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private var filtered: [TransactionItem] {
        let items = store.transactions.filter { item in
            (filterType == nil || item.type == filterType) &&
            (monthFilter == nil || item.date.hasPrefix(monthFilter!)) &&
            (categoryFilter == nil || (store.categoryParents[item.categoryPrimary ?? ""] ?? item.categoryPrimary) == categoryFilter) &&
            (subcategoryFilter == nil || item.categoryPrimary == subcategoryFilter) &&
            (accountFilter == nil || item.account == accountFilter) &&
            (search.isEmpty || item.description.localizedCaseInsensitiveContains(search) || item.account.localizedCaseInsensitiveContains(search))
        }
        return items.sorted { lhs, rhs in
            lhs.date == rhs.date ? lhs.id.uuidString > rhs.id.uuidString : lhs.date > rhs.date
        }
    }

    private var pageCount: Int { max(1, Int(ceil(Double(filtered.count) / Double(pageSize)))) }
    private var visible: [TransactionItem] { Array(filtered.dropFirst((page - 1) * pageSize).prefix(pageSize)) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Transactions").font(.system(size: 28, weight: .semibold, design: .rounded))
                    Text("Add entries manually or import a bank CSV/JSON export.").foregroundStyle(.secondary)
                }
                Spacer()
                Button { showingImporter = true } label: { Label("Import CSV / JSON", systemImage: "arrow.up.doc") }
                    .buttonStyle(.bordered)
                Button { showingAdd = true } label: { Label("Add transaction", systemImage: "plus") }
                    .buttonStyle(.borderedProminent)
            }

            TextField("Search description or account", text: $search)
                .textFieldStyle(.roundedBorder)

            HStack {
                Picker("Type", selection: $filterType) {
                    Text("All").tag(nil as TransactionType?)
                    Text("Expenses").tag(TransactionType.expense as TransactionType?)
                    Text("Income").tag(TransactionType.income as TransactionType?)
                    Text("Transfers").tag(TransactionType.transfer as TransactionType?)
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 430)
                Picker("Month", selection: $monthFilter) {
                    Text("All months").tag(nil as String?)
                    ForEach(store.availableMonths, id: \.self) { month in Text(month).tag(Optional(month)) }
                }
                .frame(width: 125)
                Picker("Category", selection: $categoryFilter) {
                    Text("All categories").tag(nil as String?)
                    ForEach(topLevelCategories, id: \.id) { category in Text(category.name).tag(Optional(category.name)) }
                }
                .frame(width: 170)
                if !subcategories.isEmpty {
                    Picker("Subcategory", selection: $subcategoryFilter) {
                        Text("All subcategories").tag(nil as String?)
                        ForEach(subcategories, id: \.id) { category in Text(category.name).tag(Optional(category.name)) }
                    }
                    .frame(width: 190)
                }
                Picker("Account", selection: $accountFilter) {
                    Text("All accounts").tag(nil as String?)
                    ForEach(store.accounts, id: \.self) { account in Text(account).tag(Optional(account)) }
                }
                .frame(width: 190)
                Picker("Rows", selection: $pageSize) {
                    Text("20").tag(20)
                    Text("50").tag(50)
                    Text("100").tag(100)
                    Text("200").tag(200)
                }
                .frame(width: 90)
                Spacer()
                Text("\(filtered.count) transactions")
                    .font(.caption).foregroundStyle(.secondary)
            }
            .onChange(of: search) { _, _ in page = 1 }
            .onChange(of: filterType) { _, _ in categoryFilter = nil; subcategoryFilter = nil; page = 1 }
            .onChange(of: monthFilter) { _, _ in page = 1 }
            .onChange(of: categoryFilter) { _, _ in subcategoryFilter = nil; page = 1 }
            .onChange(of: subcategoryFilter) { _, _ in page = 1 }
            .onChange(of: accountFilter) { _, _ in page = 1 }
            .onChange(of: pageSize) { _, _ in page = 1 }

            Card {
                VStack(spacing: 0) {
                    HStack {
                        Text("").frame(width: 22)
                        Text("Date").frame(width: 100, alignment: .leading)
                        Text("Description").frame(maxWidth: .infinity, alignment: .leading)
                        Text("Type").frame(width: 90, alignment: .leading)
                        Text("Category").frame(width: 130, alignment: .leading)
                        Text("Account").frame(width: 150, alignment: .leading)
                        Text("Amount").frame(width: 110, alignment: .trailing)
                    }
                    .font(.caption.weight(.semibold)).foregroundStyle(.secondary).padding(.bottom, 10)
                    Divider()
                    ForEach(visible) { item in
                        Button { selectedTransaction = item } label: {
                            HStack {
                                Image(systemName: item.type == .income ? "arrow.down.left" : (item.type == .transfer ? "arrow.left.arrow.right" : "arrow.up.right"))
                                    .foregroundStyle(item.type == .income ? .green : (item.type == .transfer ? .secondary : .red))
                                    .frame(width: 22)
                                Text(item.date).frame(width: 100, alignment: .leading).foregroundStyle(.secondary)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.description)
                                    if let merchant = item.merchant, merchant != item.description {
                                        Text(merchant).font(.caption).foregroundStyle(.secondary)
                                    }
                                }.frame(maxWidth: .infinity, alignment: .leading)
                                Text(item.type == .income ? "Income" : (item.type == .transfer ? "Transfer" : "Expense"))
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(item.type == .income ? .green : (item.type == .transfer ? .secondary : .red))
                                    .frame(width: 90, alignment: .leading)
                                Text(store.categoryParents[item.categoryPrimary ?? ""].map { "\($0) · \(item.categoryPrimary ?? "")" } ?? item.categoryPrimary ?? "—")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .frame(width: 130, alignment: .leading)
                                Text(item.account).frame(width: 150, alignment: .leading).foregroundStyle(.secondary)
                                Text((item.type == .transfer ? item.amount : item.signedAmount).formatted(.currency(code: item.currency ?? "USD")))
                                    .foregroundStyle(item.type == .income ? .green : (item.type == .transfer ? .blue : .red))
                                    .frame(width: 110, alignment: .trailing)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .padding(.vertical, 9)
                        Divider()
                    }
                    if filtered.isEmpty {
                        Text("No transactions yet").foregroundStyle(.secondary).padding(28)
                    }
                }
            }
            if pageCount > 1 {
                HStack {
                    Button("Previous") { page = max(1, page - 1) }.disabled(page == 1)
                    Text("Page \(page) of \(pageCount)").font(.caption).foregroundStyle(.secondary)
                    Button("Next") { page = min(pageCount, page + 1) }.disabled(page == pageCount)
                }
            }
                if let importMessage { Text(importMessage).font(.caption).foregroundStyle(.secondary) }
            }
            .padding(30)
            .frame(maxWidth: 1180, alignment: .topLeading)
        }
        .sheet(isPresented: $showingAdd) { AddTransactionView(store: store) }
        .sheet(item: $selectedTransaction) { transaction in
            TransactionDetailView(transaction: transaction, parentCategory: store.categoryParents[transaction.categoryPrimary ?? ""])
        }
        .fileImporter(isPresented: $showingImporter, allowedContentTypes: [.json, .commaSeparatedText, .plainText]) { result in
            switch result {
            case .success(let url):
                do {
                    if url.pathExtension.lowercased() == "json" {
                        Task { @MainActor in
                            do { let result = try await store.importJSONAndSync(from: url); importMessage = "Imported \(result.count) transaction\(result.count == 1 ? "" : "s") \(result.synced ? "to the server" : "locally; account matching is required for server import")." }
                            catch { importMessage = "Import failed: \(error.localizedDescription)" }
                        }
                    } else {
                        let imported = try store.importCSV(from: url)
                        importMessage = "Imported \(imported) transaction\(imported == 1 ? "" : "s") locally from \(url.lastPathComponent)."
                    }
                } catch { importMessage = "Import failed: \(error.localizedDescription)" }
            case .failure(let error): importMessage = "Import cancelled or failed: \(error.localizedDescription)"
            }
        }
    }
}

struct TransactionDetailView: View {
    @Environment(\.dismiss) private var dismiss
    let transaction: TransactionItem
    let parentCategory: String?

    private var typeColor: Color { transaction.type == .income ? .green : (transaction.type == .transfer ? .blue : .red) }
    private var typeLabel: String { transaction.type == .income ? "Income" : (transaction.type == .transfer ? "Transfer" : "Expense") }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Label(typeLabel, systemImage: transaction.type == .income ? "arrow.down.left" : (transaction.type == .transfer ? "arrow.left.arrow.right" : "arrow.up.right"))
                    .foregroundStyle(typeColor)
                    .font(.headline)
                Spacer()
                Text((transaction.type == .transfer ? transaction.amount : transaction.signedAmount).formatted(.currency(code: transaction.currency ?? "USD")))
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(typeColor)
            }
            Text(transaction.description).font(.title3.weight(.medium))
            Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 10) {
                detail("Date", transaction.date)
                detail("Account", transaction.account)
                if let merchant = transaction.merchant { detail("Merchant", merchant) }
                if let category = transaction.categoryPrimary { detail("Category", parentCategory.map { "\($0) · \(category)" } ?? category) }
                if let detailed = transaction.categoryDetailed { detail("Subcategory", detailed) }
                if let institution = transaction.institution { detail("Institution", institution) }
                if let last4 = transaction.last4 { detail("Account ending", "•••• \(last4)") }
                if transaction.pending == true { detail("Status", "Pending") }
                if let location = transaction.location, let city = location.city { detail("Location", city) }
            }
            Spacer()
            HStack { Spacer(); Button("Close") { dismiss() }.keyboardShortcut(.cancelAction) }
        }
        .padding(24)
        .frame(width: 500)
        .frame(minHeight: 320)
    }

    private func detail(_ title: String, _ value: String) -> some View {
        GridRow {
            Text(title).foregroundStyle(.secondary)
            Text(value)
        }
    }
}

struct ImportView: View {
    @ObservedObject var store: FinanceStore
    @State private var showingImporter = false
    @State private var message: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Import transactions", systemImage: "square.and.arrow.down").font(.headline)
            Text("CSV and normalized JSON exports are supported. Required JSON fields are date and amount; other fields are preserved.")
                .foregroundStyle(.secondary)
            Button { showingImporter = true } label: {
                Label("Choose CSV or JSON", systemImage: "folder")
            }
            .buttonStyle(.borderedProminent)
            Text("\(store.transactions.count) transactions loaded from \(store.connectionStatus)")
                .font(.caption).foregroundStyle(.secondary)
            if let message { Text(message).font(.caption).foregroundStyle(.secondary) }
        }
        .padding(18)
        .background(Color.surface1, in: RoundedRectangle(cornerRadius: 12))
        .fileImporter(isPresented: $showingImporter, allowedContentTypes: [.json, .commaSeparatedText, .plainText]) { result in
            switch result {
            case .success(let url):
                do {
                    if url.pathExtension.lowercased() == "json" {
                        Task { @MainActor in
                            do { let result = try await store.importJSONAndSync(from: url); message = "Imported \(result.count) transaction\(result.count == 1 ? "" : "s") \(result.synced ? "to the server" : "locally; account matching is required for server import")." }
                            catch { message = "Import failed: \(error.localizedDescription)" }
                        }
                    } else {
                        let count = try store.importCSV(from: url)
                        message = "Imported \(count) transaction\(count == 1 ? "" : "s") locally."
                    }
                } catch { message = "Import failed: \(error.localizedDescription)" }
            case .failure(let error): message = error.localizedDescription
            }
        }
    }
}

struct AddTransactionView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: FinanceStore
    @State private var type: TransactionType = .expense
    @State private var amount = ""
    @State private var description = ""
    @State private var account = "Checking"
    @State private var transferAccount = ""
    @State private var categoryID: Int?
    @State private var date = Date()
    @State private var error: String?

    private var availableCategories: [RemoteCategory] {
        let kind = type == .income ? "income" : "expense"
        let categories = store.categories.filter { $0.kind == kind }
        return categories.filter { $0.parentID == nil }.sorted { $0.name < $1.name } +
            categories.filter { $0.parentID != nil }.sorted { $0.name < $1.name }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("New transaction").font(.title2.weight(.semibold))
            Picker("Type", selection: $type) {
                Text("Expense").tag(TransactionType.expense)
                Text("Income").tag(TransactionType.income)
                Text("Transfer").tag(TransactionType.transfer)
            }
            .pickerStyle(.segmented)
            .onChange(of: type) { _, _ in categoryID = nil }
            HStack {
                TextField("Amount", text: $amount).textFieldStyle(.roundedBorder)
                DatePicker("Date", selection: $date, displayedComponents: .date)
            }
            TextField("Description", text: $description).textFieldStyle(.roundedBorder)
            Picker("Account", selection: $account) { ForEach(store.accounts, id: \.self, content: Text.init) }
            if type == .transfer {
                Picker("To account", selection: $transferAccount) {
                    ForEach(store.accounts.filter { $0 != account }, id: \.self, content: Text.init)
                }
            } else if !availableCategories.isEmpty {
                Picker("Category", selection: $categoryID) {
                    Text("No category").tag(nil as Int?)
                    ForEach(availableCategories, id: \.id) { category in
                        Text(category.parentID == nil ? category.name : "  ↳ \(category.name)").tag(Optional(category.id))
                    }
                }
            }
            if let error { Text(error).font(.caption).foregroundStyle(.red) }
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Add") {
                    guard let value = Double(amount.replacingOccurrences(of: ",", with: ".")), value > 0, !description.trimmingCharacters(in: .whitespaces).isEmpty else {
                        error = "Enter a positive amount and description."; return
                    }
                    if type == .transfer && (transferAccount.isEmpty || transferAccount == account) {
                        error = "Choose a different destination account."; return
                    }
                    Task {
                        if await store.add(type: type, amount: value, description: description, account: account, transferAccount: type == .transfer ? transferAccount : nil, categoryID: type == .transfer ? nil : categoryID, date: date) {
                            dismiss()
                        } else {
                            error = "Could not save the transaction to the server. Nothing was added."
                        }
                    }
                }.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
            }
        }
        .padding(24).frame(width: 460)
        .onAppear {
            if !store.accounts.contains(account) {
                account = store.accounts.first ?? ""
            }
            if !store.accounts.contains(transferAccount) || transferAccount == account {
                transferAccount = store.accounts.first { $0 != account } ?? ""
            }
        }
        .onChange(of: account) { _, _ in
            if transferAccount == account { transferAccount = store.accounts.first { $0 != account } ?? "" }
        }
    }
}

struct WorkspaceView: View {
    let title: String
    @ObservedObject var store: FinanceStore
    @Binding var theme: Theme
    let onAccountSelected: (String) -> Void
    let onCategorySelected: (String, String?) -> Void
    let onMonthSelected: (String) -> Void
    @State private var reportMonth = FinanceStore.currentMonthKey
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                PageHeader(title: title, subtitle: pageSubtitle)
                pageContent
            }.padding(30).frame(maxWidth: 900, alignment: .leading)
        }
    }

    private var pageSubtitle: String {
        ["Net Worth": "Track total capital and asset allocation.", "Cash Flow": "See income and expenses month by month.", "Accounts": "Manage balances across your accounts.", "Categories": "Organize spending and income categories.", "Budgets": "Keep spending aligned with your monthly limits.", "Goals": "Track progress toward your savings goals.", "Reports": "Understand where your money goes.", "Advice": "Rules-based signals from your financial activity.", "ROI Calculator": "Estimate payback and annual return.", "Recurring": "Keep recurring bills and subscriptions visible.", "Settings": "Manage the remote connection and imports."][title] ?? "Aurum workspace"
    }

    @ViewBuilder private var pageContent: some View {
        switch title {
        case "Net Worth":
            NetWorthWorkspaceView(store: store, onAccountSelected: onAccountSelected)
        case "Cash Flow":
            Card { VStack(alignment: .leading, spacing: 14) { SummaryGrid(items: [("Income", money(store.totalIncome)), ("Expenses", money(store.totalExpenses)), ("Net", money(store.netCashFlow))]); Text("Monthly cash flow").font(.headline); ForEach(store.monthlyCashFlow, id: \.month) { row in Button { onMonthSelected(row.month) } label: { PageRow(label: row.month, value: money(row.net), detail: "income \(money(row.income)) · expenses \(money(row.expenses))", progress: nil, color: row.net >= 0 ? .green : .orange) }.buttonStyle(.plain) }; if store.monthlyCashFlow.isEmpty { Text("No transactions loaded yet.").foregroundStyle(.secondary) } } }
        case "Accounts":
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(store.accountGroups, id: \.type) { group in
                        VStack(alignment: .leading, spacing: 0) {
                            Text(group.title).font(.headline).padding(.bottom, 4)
                            ForEach(group.accounts, id: \.self) { account in
                                Button { onAccountSelected(account) } label: {
                                    PageRow(label: account, value: money(store.balance(for: account)), detail: UserDefaults.standard.string(forKey: "aurum.displayCurrency") ?? "USD", progress: nil, color: group.type == "credit_card" ? .red : .blue)
                                }.buttonStyle(.plain)
                            }
                        }
                    }
                    if !store.assets.isEmpty {
                        Divider().padding(.vertical, 4)
                        Text("Investment assets").font(.headline)
                        ForEach(store.assets, id: \.id) { asset in
                            PageRow(label: asset.name, value: money(asset.value), detail: "\(asset.assetClass) · as of \(asset.asOfDate)", progress: nil, color: .orange)
                        }
                    }
                    if store.accountGroups.isEmpty && store.assets.isEmpty {
                        Text("No accounts loaded yet.").foregroundStyle(.secondary)
                    }
                }
            }
        case "Categories":
            Card { VStack(alignment: .leading, spacing: 0) { Text("Expense categories").font(.headline).padding(.bottom, 10); ForEach(store.categories.filter { $0.kind == "expense" && $0.parentID == nil }, id: \.id) { parent in Button { onCategorySelected(parent.name, nil) } label: { PageRow(label: parent.name, value: money(store.categoryTotals.first(where: { $0.name == parent.name })?.amount ?? 0), detail: "loaded expenses", progress: store.categoryShare(store.categoryTotals.first(where: { $0.name == parent.name })?.amount ?? 0), color: .orange) }.buttonStyle(.plain); ForEach(store.categories.filter { $0.kind == "expense" && $0.parentID == parent.id }, id: \.id) { child in Button { onCategorySelected(parent.name, child.name) } label: { PageRow(label: "  ↳ \(child.name)", value: money(store.categoryAmount(child.name)), detail: "subcategory", progress: nil, color: .blue) }.buttonStyle(.plain) } }; if store.categoryTotals.isEmpty { Text("No categorized expenses loaded yet.").foregroundStyle(.secondary) } } }
        case "Budgets":
            BudgetsView(store: store)
        case "Goals":
            GoalsView(store: store)
        case "Reports":
            Card { VStack(alignment: .leading, spacing: 0) { HStack { Text("Spending ranking").font(.headline); Spacer(); Picker("Month", selection: $reportMonth) { ForEach(store.availableMonths, id: \.self) { month in Text(month).tag(month) } }.frame(width: 120) }; ForEach(store.categoryTotals(forMonth: reportMonth), id: \.name) { row in Button { onCategorySelected(row.name, nil) } label: { PageRow(label: row.name, value: money(row.amount), detail: "loaded expenses", progress: nil, color: .blue) }.buttonStyle(.plain) }; if store.categoryTotals(forMonth: reportMonth).isEmpty { Text("No report data loaded yet.").foregroundStyle(.secondary) } } }
        case "Advice":
            if let largest = store.categoryTotals.first {
                VStack(alignment: .leading, spacing: 12) {
                    Button { onCategorySelected(largest.name, nil) } label: {
                        AdviceCard(icon: "chart.line.downtrend.xyaxis", title: "Largest expense: \(largest.name)", message: "This category accounts for \(money(largest.amount)) of loaded expenses.")
                    }.buttonStyle(.plain)
                    AdviceCard(icon: "percent", title: "Savings rate", message: "Current loaded cash flow leaves a savings rate of \(store.savingsRate.formatted(.percent.precision(.fractionLength(1)))).")
                }
            } else {
                EmptyWorkspaceCard(title: "Advice will use your data", message: "Load transactions to generate signals.")
            }
        case "Recurring":
            RecurringView(store: store)
        case "ROI Calculator": ROIView()
        default: EmptyView()
        }
    }

    private func money(_ value: Double) -> String { value.formatted(.currency(code: UserDefaults.standard.string(forKey: "aurum.displayCurrency") ?? "USD")) }
}

struct NetWorthWorkspaceView: View {
    @ObservedObject var store: FinanceStore
    let onAccountSelected: (String) -> Void
    @AppStorage("aurum.netWorth.capitalRange") private var range = "1y"

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Card {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Capital").font(.headline)
                            Text(store.capitalValue.formatted(.currency(code: UserDefaults.standard.string(forKey: "aurum.displayCurrency") ?? "USD"))).font(.title2.weight(.semibold))
                        }
                        Spacer()
                        Picker("Capital period", selection: $range) {
                            ForEach(["30d", "90d", "1y", "3y", "5y", "all"], id: \.self) { Text($0.uppercased()).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 300)
                    }
                    if store.connectionStatus.hasPrefix("Connecting") {
                        ProgressView().frame(maxWidth: .infinity, minHeight: 240)
                    } else {
                        NetWorthChart(values: store.capitalHistory).frame(height: 240)
                    }
                }
            }
            Card {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Capital overview").font(.headline)
                    SummaryGrid(items: [("Capital", money(store.capitalValue)), ("Accounts", money(store.totalAccountBalance)), ("Assets", money(store.totalAssetValue))])
                    Text("Accounts").font(.headline).padding(.top, 4)
                    ForEach(store.accountGroups, id: \.type) { group in
                        ForEach(group.accounts, id: \.self) { account in
                            Button { onAccountSelected(account) } label: {
                                PageRow(label: account, value: money(store.balance(for: account)), detail: group.title, progress: nil, color: group.type == "credit_card" ? .red : .blue)
                            }.buttonStyle(.plain)
                        }
                    }
                    if !store.assets.isEmpty {
                        Text("Investment assets").font(.headline).padding(.top, 4)
                        ForEach(store.assets, id: \.id) { asset in
                            PageRow(label: asset.name, value: money(asset.value), detail: "\(asset.assetClass) · \(asset.asOfDate)", progress: nil, color: .orange)
                            ForEach(store.assetValuations[asset.id] ?? [], id: \.date) { point in
                                PageRow(label: "  \(point.date)", value: money(point.value), detail: "valuation", progress: nil, color: .orange)
                            }
                        }
                    }
                }
            }
        }
        .task(id: range) { await store.refreshCapital(range: range) }
    }

    private func money(_ value: Double) -> String { value.formatted(.currency(code: UserDefaults.standard.string(forKey: "aurum.displayCurrency") ?? "USD")) }
}

struct PageHeader: View { let title: String; let subtitle: String; var body: some View { VStack(alignment: .leading, spacing: 5) { Text(title).font(.system(size: 28, weight: .semibold, design: .rounded)); Text(subtitle).foregroundStyle(.secondary) } } }

struct SummaryGrid: View {
    let items: [(String, String)]
    var body: some View {
        HStack {
            ForEach(items.indices, id: \.self) { index in
                VStack(alignment: .leading, spacing: 5) {
                    Text(items[index].0).font(.caption).foregroundStyle(.secondary)
                    Text(items[index].1).font(.title3.weight(.semibold))
                }
                if index < items.count - 1 { Spacer() }
            }
        }
    }
}

struct PageRow: View {
    let label: String
    let value: String
    let detail: String
    let progress: Double?
    let color: Color
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack { Text(label).font(.subheadline.weight(.medium)); Spacer(); Text(value).font(.subheadline); Text(detail).font(.caption).foregroundStyle(.secondary) }
            if let progress { ProgressView(value: progress).tint(color) }
            Divider()
        }
        .padding(.vertical, 9)
    }
}

struct AdviceCard: View { let icon: String; let title: String; let message: String; var body: some View { Card { Label(title, systemImage: icon).font(.headline); Text(message).foregroundStyle(.secondary).padding(.top, 4) } } }

struct EmptyWorkspaceCard: View {
    let title: String
    let message: String
    var body: some View { Card { Label(title, systemImage: "info.circle").font(.headline); Text(message).foregroundStyle(.secondary) } }
}

struct SettingsView: View {
    @ObservedObject var store: FinanceStore
    @AppStorage("aurum.apiBase") private var apiBase = "https://mktorder.com/moneysjdnfksdjn/api"
    @AppStorage("aurum.apiUser") private var apiUser = "aurum"
    @State private var password = ""
    @State private var message: String?

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                Label("Remote FastAPI server", systemImage: "server.rack").font(.headline)
                TextField("API URL", text: $apiBase).textFieldStyle(.roundedBorder)
                TextField("Username", text: $apiUser).textFieldStyle(.roundedBorder)
                SecureField("Password (leave empty to keep current)", text: $password).textFieldStyle(.roundedBorder)
                HStack {
                    Text(store.connectionStatus).font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Button("Save and check") { saveAndRefresh() }.buttonStyle(.borderedProminent)
                }
                if let message { Text(message).font(.caption).foregroundStyle(.secondary) }

                ImportView(store: store)
            }
        }
    }

    private func saveAndRefresh() {
        guard URL(string: apiBase.trimmingCharacters(in: CharacterSet(charactersIn: "/"))) != nil,
              !apiUser.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            message = "Enter a valid API URL and username."
            return
        }
        if !password.isEmpty { KeychainPassword.save(password) }
        message = "Settings saved. Checking connection…"
        Task {
            await store.refreshRemote()
            message = store.connectionStatus == "PostgreSQL server" ? "Connected." : "Connection failed. Check the URL and credentials."
        }
    }
}

struct GoalsView: View {
    @ObservedObject var store: FinanceStore
    @State private var showingAdd = false
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack { Text("Savings goals").font(.headline); Spacer(); Button("Add goal") { showingAdd = true }.buttonStyle(.borderedProminent) }
            ForEach(store.goals, id: \.id) { row in PageRow(label: row.name, value: "\(money(row.current)) of \(money(row.target))", detail: row.percent >= 100 ? "Reached" : "Remaining \(money(row.remainingValue))", progress: min(row.percent / 100, 1), color: .green) }
            if store.goals.isEmpty { Text("No goals configured on the server yet.").foregroundStyle(.secondary) }
        }
        .padding(18)
        .background(Color.surface1, in: RoundedRectangle(cornerRadius: 14))
        .sheet(isPresented: $showingAdd) { AddGoalView(store: store) }
    }
    private func money(_ value: Double) -> String { value.formatted(.currency(code: UserDefaults.standard.string(forKey: "aurum.displayCurrency") ?? "USD")) }
}

struct AddGoalView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: FinanceStore
    @State private var name = ""
    @State private var target = ""
    @State private var error: String?
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("New savings goal").font(.title2.weight(.semibold))
            TextField("Name", text: $name).textFieldStyle(.roundedBorder)
            TextField("Target amount", text: $target).textFieldStyle(.roundedBorder)
            if let error { Text(error).font(.caption).foregroundStyle(.red) }
            HStack { Spacer(); Button("Cancel") { dismiss() }; Button("Create") { create() }.buttonStyle(.borderedProminent) }
        }
        .padding(24).frame(width: 400)
    }
    private func create() {
        guard let amount = Double(target.replacingOccurrences(of: ",", with: ".")), amount > 0, !name.trimmingCharacters(in: .whitespaces).isEmpty else { error = "Enter a name and a positive target."; return }
        Task { if await store.addGoal(name: name, target: amount) { dismiss() } else { error = "Server did not save the goal. Check the connection and try again." } }
    }
}

struct BudgetsView: View {
    @ObservedObject var store: FinanceStore
    @State private var showingAdd = false
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack { Text("Monthly budgets").font(.headline); Spacer(); Button("Add budget") { showingAdd = true }.buttonStyle(.borderedProminent) }
            ForEach(store.budgets, id: \.budgetID) { row in PageRow(label: row.categoryName, value: "\(money(row.spentValue)) of \(money(row.limit))", detail: row.percent >= 100 ? "Over budget" : "On track", progress: min(row.percent / 100, 1), color: row.percent >= 100 ? .orange : .green) }
            if store.budgets.isEmpty { Text("No budgets configured on the server yet.").foregroundStyle(.secondary) }
        }
        .padding(18)
        .background(Color.surface1, in: RoundedRectangle(cornerRadius: 14))
        .sheet(isPresented: $showingAdd) { AddBudgetView(store: store) }
    }
    private func money(_ value: Double) -> String { value.formatted(.currency(code: UserDefaults.standard.string(forKey: "aurum.displayCurrency") ?? "USD")) }
}

struct RecurringView: View {
    @ObservedObject var store: FinanceStore
    @State private var showingAdd = false
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack { Text("Recurring transactions").font(.headline); Spacer(); Button("Add recurring") { showingAdd = true }.buttonStyle(.borderedProminent) }
            ForEach(store.recurring, id: \.id) { row in PageRow(label: row.description, value: money(row.amountValue), detail: row.isDue ? "Due now · \(row.frequency)" : "\(row.frequency) · next \(row.nextDue)", progress: nil, color: .purple) }
            if store.recurring.isEmpty { Text("No recurring transactions configured on the server yet.").foregroundStyle(.secondary) }
        }
        .padding(18)
        .background(Color.surface1, in: RoundedRectangle(cornerRadius: 14))
        .sheet(isPresented: $showingAdd) { AddRecurringView(store: store) }
    }
    private func money(_ value: Double) -> String { value.formatted(.currency(code: UserDefaults.standard.string(forKey: "aurum.displayCurrency") ?? "USD")) }
}

struct AddRecurringView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: FinanceStore
    @State private var type: TransactionType = .expense
    @State private var amount = ""
    @State private var description = ""
    @State private var account = ""
    @State private var frequency = "monthly"
    @State private var anchorDate = Date()
    @State private var error: String?
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("New recurring transaction").font(.title2.weight(.semibold))
            Picker("Type", selection: $type) { Text("Expense").tag(TransactionType.expense); Text("Income").tag(TransactionType.income) }.pickerStyle(.segmented)
            TextField("Description", text: $description).textFieldStyle(.roundedBorder)
            TextField("Amount", text: $amount).textFieldStyle(.roundedBorder)
            Picker("Account", selection: $account) { ForEach(store.accounts, id: \.self) { Text($0).tag($0) } }
            Picker("Frequency", selection: $frequency) { Text("Weekly").tag("weekly"); Text("Monthly").tag("monthly"); Text("Yearly").tag("yearly") }
            DatePicker("Anchor date", selection: $anchorDate, displayedComponents: .date)
            if let error { Text(error).font(.caption).foregroundStyle(.red) }
            HStack { Spacer(); Button("Cancel") { dismiss() }; Button("Create") { create() }.buttonStyle(.borderedProminent) }
        }
        .padding(24).frame(width: 430)
        .onAppear { if account.isEmpty { account = store.accounts.first ?? "" } }
    }
    private func create() {
        guard let value = Double(amount.replacingOccurrences(of: ",", with: ".")), value > 0, !description.trimmingCharacters(in: .whitespaces).isEmpty, !account.isEmpty else { error = "Enter a description, positive amount and account."; return }
        Task { if await store.addRecurring(type: type, amount: value, description: description, account: account, frequency: frequency, anchorDate: anchorDate) { dismiss() } else { error = "Server did not save the recurring transaction. Check the connection and try again." } }
    }
}

struct AddBudgetView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: FinanceStore
    @State private var categoryID: Int?
    @State private var limit = ""
    @State private var error: String?
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("New monthly budget").font(.title2.weight(.semibold))
            Picker("Category", selection: $categoryID) { Text("Choose category").tag(nil as Int?); ForEach(store.categories.filter { $0.kind == "expense" }, id: \.id) { category in Text(category.name).tag(Optional(category.id)) } }
            TextField("Monthly limit", text: $limit).textFieldStyle(.roundedBorder)
            if let error { Text(error).font(.caption).foregroundStyle(.red) }
            HStack { Spacer(); Button("Cancel") { dismiss() }; Button("Create") { create() }.buttonStyle(.borderedProminent) }
        }
        .padding(24).frame(width: 400)
    }
    private func create() {
        guard let categoryID, let amount = Double(limit.replacingOccurrences(of: ",", with: ".")), amount > 0 else { error = "Choose a category and enter a positive limit."; return }
        Task { if await store.addBudget(categoryID: categoryID, limit: amount) { dismiss() } else { error = "Server did not save the budget. Check the connection and try again." } }
    }
}

struct ROIView: View { @State private var investment = "10000"; @State private var monthly = "300"; private var annual: Double { (Double(monthly) ?? 0) * 12 }; var body: some View { Card { VStack(alignment: .leading, spacing: 14) { Text("Return calculator").font(.headline); TextField("Investment", text: $investment).textFieldStyle(.roundedBorder); TextField("Monthly return", text: $monthly).textFieldStyle(.roundedBorder); SummaryGrid(items: [("Annual return", annual.formatted(.currency(code: UserDefaults.standard.string(forKey: "aurum.displayCurrency") ?? "USD"))), ("ROI", "\(investment.isEmpty ? "0" : ((annual / (Double(investment) ?? 1)) * 100).formatted(.number.precision(.fractionLength(1))))%"), ("Payback", "\(annual > 0 ? Int((Double(investment) ?? 0) / annual * 12) : 0) months")]) } } } }

enum TransactionType: String, Codable { case expense, income, transfer }

struct LocationInfo: Codable, Equatable {
    let address: String?
    let city: String?
    let state: String?
    let postalCode: String?
    let country: String?
}

struct TransactionItem: Identifiable, Codable {
    let id: UUID
    let type: TransactionType
    let amount: Double
    let description: String
    let account: String
    let date: String
    let accountID: String?
    let accountType: String?
    let externalID: String?
    let postedAt: String?
    let currency: String?
    let merchant: String?
    let direction: String?
    let institution: String?
    let last4: String?
    let categoryPrimary: String?
    let categoryDetailed: String?
    let pending: Bool?
    let location: LocationInfo?
    let sourceJSON: String?
    let serverID: Int?
    /// Not on the server. refreshRemote keeps these rows; everything else is replaced.
    var localOnly: Bool
    var signedAmount: Double {
        if type == .income { return amount }
        if type == .transfer { return direction == "in" ? amount : (direction == "out" ? -amount : 0) }
        return -amount
    }

    init(id: UUID, type: TransactionType, amount: Double, description: String, account: String, date: String,
         accountID: String? = nil, accountType: String? = nil,
         externalID: String? = nil, postedAt: String? = nil, currency: String? = nil, merchant: String? = nil,
         direction: String? = nil, institution: String? = nil, last4: String? = nil,
         categoryPrimary: String? = nil, categoryDetailed: String? = nil, pending: Bool? = nil,
         location: LocationInfo? = nil, sourceJSON: String? = nil, serverID: Int? = nil, localOnly: Bool = false) {
        self.id = id; self.type = type; self.amount = amount; self.description = description; self.account = account; self.date = date
        self.accountID = accountID; self.accountType = accountType
        self.externalID = externalID; self.postedAt = postedAt; self.currency = currency; self.merchant = merchant
        self.direction = direction; self.institution = institution; self.last4 = last4
        self.categoryPrimary = categoryPrimary; self.categoryDetailed = categoryDetailed; self.pending = pending
        self.location = location
        self.sourceJSON = sourceJSON
        self.serverID = serverID
        self.localOnly = localOnly
    }

    private enum CodingKeys: String, CodingKey {
        case id, type, amount, description, account, date, accountID, accountType, externalID, postedAt, currency, merchant, direction
        case institution, last4, categoryPrimary, categoryDetailed, pending, location, sourceJSON, serverID, localOnly
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        type = try values.decodeIfPresent(TransactionType.self, forKey: .type) ?? .expense
        amount = try values.decodeIfPresent(Double.self, forKey: .amount) ?? 0
        description = try values.decodeIfPresent(String.self, forKey: .description) ?? "Imported transaction"
        account = try values.decodeIfPresent(String.self, forKey: .account) ?? "Imported"
        date = try values.decodeIfPresent(String.self, forKey: .date) ?? ""
        accountID = try values.decodeIfPresent(String.self, forKey: .accountID)
        accountType = try values.decodeIfPresent(String.self, forKey: .accountType)
        externalID = try values.decodeIfPresent(String.self, forKey: .externalID)
        postedAt = try values.decodeIfPresent(String.self, forKey: .postedAt)
        currency = try values.decodeIfPresent(String.self, forKey: .currency)
        merchant = try values.decodeIfPresent(String.self, forKey: .merchant)
        direction = try values.decodeIfPresent(String.self, forKey: .direction)
        institution = try values.decodeIfPresent(String.self, forKey: .institution)
        last4 = try values.decodeIfPresent(String.self, forKey: .last4)
        categoryPrimary = try values.decodeIfPresent(String.self, forKey: .categoryPrimary)
        categoryDetailed = try values.decodeIfPresent(String.self, forKey: .categoryDetailed)
        pending = try values.decodeIfPresent(Bool.self, forKey: .pending)
        location = try values.decodeIfPresent(LocationInfo.self, forKey: .location)
        sourceJSON = try values.decodeIfPresent(String.self, forKey: .sourceJSON)
        serverID = try values.decodeIfPresent(Int.self, forKey: .serverID)
        localOnly = try values.decodeIfPresent(Bool.self, forKey: .localOnly) ?? false
    }
}

struct RemoteAccount: Decodable {
    let id: Int
    let name: String
    let type: String
    let currency: String
    let balance: String?
}
struct RemoteNetWorthPoint: Decodable { let date: String; let value: String }
struct RemoteAssetValuation: Decodable { let value: String; let asOfDate: String; private enum CodingKeys: String, CodingKey { case value, asOfDate = "as_of_date" } }
struct RemoteNetWorthSummary: Decodable { let current: String; let series: [RemoteNetWorthPoint] }
struct RemoteAsset: Decodable { let id: Int; let name: String; let assetClass: String; let currentValue: String; let asOfDate: String; private enum CodingKeys: String, CodingKey { case id, name, assetClass = "asset_class", currentValue = "current_value", asOfDate = "as_of_date" }; var value: Double { Double(currentValue) ?? 0 } }
struct RemoteCategory: Decodable { let id: Int; let name: String; let kind: String; let parentID: Int?; private enum CodingKeys: String, CodingKey { case id, name, kind, parentID = "parent_id" } }

struct RemoteTransaction: Decodable {
    struct Account: Decodable { let id: Int; let name: String; let type: String; let currency: String }
    struct Category: Decodable { let name: String; let kind: String }
    let id: Int
    let account: Account
    let category: Category?
    let type: TransactionType
    let amount: String
    let description: String
    let merchant: String?
    let notes: String?
    let date: String
}

struct RemoteTransactionPage: Decodable {
    let items: [RemoteTransaction]
    let total: Int
    let page: Int
    let pageSize: Int
    private enum CodingKeys: String, CodingKey { case items, total, page, pageSize = "page_size" }
}

struct RemoteBulkResult: Decodable { let created: Int }
struct RemoteBudgetStatus: Decodable { let budgetID: Int; let categoryName: String; let monthlyLimit: String; let spent: String; let percent: Double; var limit: Double { Double(monthlyLimit) ?? 0 }; var spentValue: Double { Double(spent) ?? 0 }; private enum CodingKeys: String, CodingKey { case budgetID = "budget_id", categoryName = "category_name", monthlyLimit = "monthly_limit", spent, percent } }
struct RemoteBudgetStatusResponse: Decodable { let items: [RemoteBudgetStatus] }
struct RemoteBudgetPayload: Encodable, Sendable { let categoryID: Int; let monthlyLimit: String; private enum CodingKeys: String, CodingKey { case categoryID = "category_id", monthlyLimit = "monthly_limit" } }
struct RemoteBudgetRead: Decodable { let id: Int }
struct RemoteRecurringPayload: Encodable, Sendable { let accountID: Int; let categoryID: Int?; let transferAccountID: Int?; let type: TransactionType; let amount: String; let description: String; let frequency: String; let anchorDate: String; private enum CodingKeys: String, CodingKey { case accountID = "account_id", categoryID = "category_id", transferAccountID = "transfer_account_id", type, amount, description, frequency, anchorDate = "anchor_date" } }
struct RemoteGoal: Decodable { let id: Int; let name: String; let targetAmount: String; let currentAmount: String; let remaining: String; let percent: Double; var target: Double { Double(targetAmount) ?? 0 }; var current: Double { Double(currentAmount) ?? 0 }; var remainingValue: Double { Double(remaining) ?? 0 }; private enum CodingKeys: String, CodingKey { case id, name, targetAmount = "target_amount", currentAmount = "current_amount", remaining, percent } }
struct RemoteRecurring: Decodable { let id: Int; let description: String; let amount: String; let frequency: String; let nextDueDate: String; let isDue: Bool; var amountValue: Double { Double(amount) ?? 0 }; var nextDue: String { String(nextDueDate.prefix(10)) }; private enum CodingKeys: String, CodingKey { case id, description, amount, frequency, nextDueDate = "next_due_date", isDue = "is_due" } }
struct RemoteCreatePayload: Encodable, Sendable {
    let accountID: Int
    let categoryID: Int?
    let transferAccountID: Int?
    let type: TransactionType
    let amount: String
    let description: String
    let merchant: String?
    let notes: String?
    let date: String
    private enum CodingKeys: String, CodingKey { case accountID = "account_id", categoryID = "category_id", transferAccountID = "transfer_account_id", type, amount, description, merchant, notes, date }
}

enum KeychainPassword {
    private static let service = "com.rabbitmade.aurum.remote-api"
    private static let legacyService = "com.rdsinteractive.aurum.remote-api"
    static func read() -> String? {
        read(service: service) ?? read(service: legacyService)
    }

    private static func read(service: String) -> String? {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func save(_ password: String) {
        let data = Data(password.utf8)
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service]
        let attributes: [String: Any] = [kSecValueData as String: data]
        if SecItemUpdate(query as CFDictionary, attributes as CFDictionary) != errSecSuccess {
            var item = query
            item[kSecValueData as String] = data
            SecItemAdd(item as CFDictionary, nil)
        }
    }
}

struct RemoteAPIClient {
    let baseURL: URL
    let username: String
    let password: String

    init?() {
        let raw = UserDefaults.standard.string(forKey: "aurum.apiBase") ?? "https://mktorder.com/moneysjdnfksdjn/api"
        guard let url = URL(string: raw.trimmingCharacters(in: CharacterSet(charactersIn: "/"))) else { return nil }
        guard let password = KeychainPassword.read(), !password.isEmpty else { return nil }
        baseURL = url; username = UserDefaults.standard.string(forKey: "aurum.apiUser") ?? "aurum"; self.password = password
    }

    private func request<T: Decodable>(_ path: String, method: String = "GET", body: Data? = nil) async throws -> T {
        let parts = path.split(separator: "?", maxSplits: 1, omittingEmptySubsequences: false)
        var url = baseURL.appendingPathComponent(String(parts[0]))
        if parts.count == 2 {
            var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
            components?.percentEncodedQuery = String(parts[1])
            url = components?.url ?? url
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.httpBody = body
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Basic \(Data("\(username):\(password)".utf8).base64EncodedString())", forHTTPHeaderField: "Authorization")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        guard (200..<300).contains(http.statusCode) else {
            if http.statusCode == 401 || http.statusCode == 403 { throw URLError(.userAuthenticationRequired) }
            throw NSError(domain: "AurumAPI", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: "HTTP \(http.statusCode)"])
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    func accounts() async throws -> [RemoteAccount] { try await request("accounts?include_archived=false") }
    func netWorth(range: String) async throws -> RemoteNetWorthSummary { try await request("net-worth/summary?range=\(range)") }
    func assets() async throws -> [RemoteAsset] { try await request("assets") }
    func valuations(assetID: Int) async throws -> [RemoteAssetValuation] { try await request("assets/\(assetID)/valuations") }

    func transactions() async throws -> [RemoteTransaction] {
        var result: [RemoteTransaction] = []
        var page = 1
        repeat {
            let response: RemoteTransactionPage = try await request("transactions?page=\(page)&page_size=200&sort=date_desc")
            result.append(contentsOf: response.items)
            page += 1
            if response.items.isEmpty || result.count >= response.total { break }
        } while true
        return result
    }

    func budgetStatus() async throws -> [RemoteBudgetStatus] { let response: RemoteBudgetStatusResponse = try await request("budgets/status"); return response.items }
    func categories() async throws -> [RemoteCategory] { try await request("categories") }
    func goals() async throws -> [RemoteGoal] { try await request("goals") }
    func recurring() async throws -> [RemoteRecurring] { try await request("recurring") }

    func createGoal(name: String, target: Double) async throws {
        let body = try JSONEncoder().encode(["name": name, "target_amount": FinanceStore.posixDecimal(target)])
        let _: RemoteGoal = try await request("goals", method: "POST", body: body)
    }

    func createBudget(categoryID: Int, limit: Double) async throws {
        let body = try JSONEncoder().encode(RemoteBudgetPayload(categoryID: categoryID, monthlyLimit: FinanceStore.posixDecimal(limit)))
        let _: RemoteBudgetRead = try await request("budgets", method: "POST", body: body)
    }

    func createRecurring(accountID: Int, type: TransactionType, amount: Double, description: String, frequency: String, anchorDate: String) async throws {
        let payload = RemoteRecurringPayload(accountID: accountID, categoryID: nil, transferAccountID: nil, type: type, amount: FinanceStore.posixDecimal(amount), description: description, frequency: frequency, anchorDate: anchorDate)
        let body = try JSONEncoder().encode(payload)
        let _: RemoteRecurring = try await request("recurring", method: "POST", body: body)
    }

    func create(accountID: Int, transferAccountID: Int?, categoryID: Int?, type: TransactionType, amount: Double, description: String, date: String) async throws {
        let payload: [String: Any] = ["account_id": accountID, "category_id": categoryID ?? NSNull(), "transfer_account_id": transferAccountID ?? NSNull(), "type": type.rawValue, "amount": FinanceStore.posixDecimal(amount), "description": description, "date": date]
        let body = try JSONSerialization.data(withJSONObject: payload)
        let _: RemoteTransaction = try await request("transactions", method: "POST", body: body)
    }

    func bulkCreate(_ items: [RemoteCreatePayload]) async throws -> Int {
        let body = try JSONEncoder().encode(["items": items])
        let result: RemoteBulkResult = try await request("transactions/bulk", method: "POST", body: body)
        return result.created
    }
}

@MainActor final class FinanceStore: ObservableObject {
    @Published var transactions: [TransactionItem] { didSet { save() } }
    private static let storageKey = "aurum.transactions"
    private static let accountNamesKey = "aurum.accountNames"
    private static let accountTypesKey = "aurum.accountTypes"
    private static let accountBalancesKey = "aurum.accountBalances"
    private static let seed: [TransactionItem] = []
    static var currentMonthKey: String { String(isoDate.string(from: Date()).prefix(7)) }
    @Published var accounts: [String]
    @Published var connectionStatus = "Connecting to server…"
    @Published var budgets: [RemoteBudgetStatus] = []
    @Published var categories: [RemoteCategory] = []
    @Published private(set) var categoryParents: [String: String] = [:]
    @Published var goals: [RemoteGoal] = []
    @Published var recurring: [RemoteRecurring] = []
    @Published private(set) var remoteCapitalHistory: [(date: String, value: Double)] = []
    @Published private(set) var accountTypes: [String: String] = [:]
    @Published private(set) var assets: [RemoteAsset] = []
    @Published private(set) var assetValuations: [Int: [(date: String, value: Double)]] = [:]
    private var remoteAccountIDs: [String: Int] = [:]
    private var remoteAccountBalances: [String: Double] = [:]
    private var remoteClient: RemoteAPIClient? { RemoteAPIClient() }
    init() {
        if let data = UserDefaults.standard.data(forKey: Self.storageKey), let saved = try? JSONDecoder().decode([TransactionItem].self, from: data) {
            transactions = saved.sorted { $0.date > $1.date }
        } else {
            transactions = Self.seed
        }
        if let names = UserDefaults.standard.stringArray(forKey: Self.accountNamesKey), !names.isEmpty {
            accounts = names
        } else {
            accounts = ["Checking", "Savings", "Credit Card"]
        }
        if let types = UserDefaults.standard.dictionary(forKey: Self.accountTypesKey) {
            accountTypes = types.compactMapValues { ($0 as? String) }
        }
        if let balances = UserDefaults.standard.dictionary(forKey: Self.accountBalancesKey) {
            remoteAccountBalances = balances.compactMapValues { ($0 as? NSNumber)?.doubleValue }
        }
    }
    var availableMonths: [String] {
        Set(transactions.map { String($0.date.prefix(7)) } + [Self.currentMonthKey]).sorted(by: >)
    }
    var accountGroups: [(type: String, title: String, accounts: [String])] {
        let titles = ["checking": "Checking", "savings": "Savings", "cash": "Cash", "credit_card": "Credit cards", "investment": "Investments", "other": "Other"]
        let grouped = Dictionary(grouping: accounts) { accountTypes[$0] ?? "other" }
        return grouped.keys.sorted().map { type in (type, titles[type] ?? type.capitalized, grouped[type, default: []].sorted()) }
    }
    static func categoryNamesByID(_ categories: [RemoteCategory]) -> [Int: String] {
        categories.reduce(into: [Int: String]()) { result, category in
            result[category.id] = category.name
        }
    }
    private func transactions(forMonth month: String) -> [TransactionItem] { transactions.filter { $0.date.hasPrefix(month) } }
    func income(forMonth month: String) -> Double { transactions(forMonth: month).filter { $0.type == .income }.reduce(0) { $0 + $1.amount } }
    func expenses(forMonth month: String) -> Double { transactions(forMonth: month).filter { $0.type == .expense }.reduce(0) { $0 + $1.amount } }
    func net(forMonth month: String) -> Double { income(forMonth: month) - expenses(forMonth: month) }
    func savingsRate(forMonth month: String) -> Double { let income = income(forMonth: month); return income > 0 ? net(forMonth: month) / income : 0 }
    func categoryTotals(forMonth month: String) -> [(name: String, amount: Double)] {
        Dictionary(grouping: transactions(forMonth: month).filter { $0.type == .expense }, by: { categoryParents[$0.categoryPrimary ?? ""] ?? $0.categoryPrimary ?? "Uncategorized" })
            .map { ($0.key, $0.value.reduce(0) { $0 + $1.amount }) }
            .sorted { $0.amount > $1.amount }
    }
    func categoryAmount(_ name: String) -> Double { transactions.filter { $0.type == .expense && $0.categoryPrimary == name }.reduce(0) { $0 + $1.amount } }
    var monthlySpend: Double { transactions.filter { $0.type == .expense }.reduce(0) { $0 + $1.amount } }
    var totalIncome: Double { transactions.filter { $0.type == .income }.reduce(0) { $0 + $1.amount } }
    var totalExpenses: Double { transactions.filter { $0.type == .expense }.reduce(0) { $0 + $1.amount } }
    var netCashFlow: Double { totalIncome - totalExpenses }
    var currentMonthExpenses: Double {
        transactionsForCurrentMonth.filter { $0.type == .expense }.reduce(0) { $0 + $1.amount }
    }
    private var transactionsForCurrentMonth: [TransactionItem] {
        let month = String(Self.isoDate.string(from: Date()).prefix(7))
        return transactions.filter { $0.date.hasPrefix(month) }
    }
    var currentMonthIncome: Double { transactionsForCurrentMonth.filter { $0.type == .income }.reduce(0) { $0 + $1.amount } }
    var currentMonthNet: Double { currentMonthIncome - currentMonthExpenses }
    var currentMonthSavingsRate: Double { currentMonthIncome > 0 ? currentMonthNet / currentMonthIncome : 0 }
    var currentMonthCategoryTotals: [(name: String, amount: Double)] {
        categoryTotals(forMonth: Self.currentMonthKey)
    }
    func currentMonthCategoryShare(_ amount: Double) -> Double { currentMonthExpenses > 0 ? amount / currentMonthExpenses : 0 }
    var savingsRate: Double { totalIncome > 0 ? netCashFlow / totalIncome : 0 }
    var categoryTotals: [(name: String, amount: Double)] {
        Dictionary(grouping: transactions.filter { $0.type == .expense }, by: { categoryParents[$0.categoryPrimary ?? ""] ?? $0.categoryPrimary ?? "Uncategorized" })
            .map { ($0.key, $0.value.reduce(0) { $0 + $1.amount }) }
            .sorted { $0.amount > $1.amount }
    }
    var monthlyCashFlow: [(month: String, income: Double, expenses: Double, net: Double)] {
        let groups = Dictionary(grouping: transactions, by: { String($0.date.prefix(7)) })
        return groups.map { month, items in
            let income = items.filter { $0.type == .income }.reduce(0) { $0 + $1.amount }
            let expenses = items.filter { $0.type == .expense }.reduce(0) { $0 + $1.amount }
            return (month, income, expenses, income - expenses)
        }.sorted { $0.month > $1.month }
    }
    var cumulativeCashFlow: [(date: String, value: Double)] {
        var total = 0.0
        return monthlyCashFlow.reversed().map { row in
            total += row.net
            return (row.month + "-01", total)
        }
    }
    var capitalHistory: [(date: String, value: Double)] {
        if !remoteCapitalHistory.isEmpty { return remoteCapitalHistory }
        let currentCapital = totalAccountBalance + totalAssetValue
        let openingCapital = currentCapital - netCashFlow
        var history = cumulativeCashFlow.map { ($0.date, openingCapital + $0.value) }
        let today = Self.isoDate.string(from: Date())
        if history.last?.0 != today { history.append((today, currentCapital)) }
        return history
    }
    var totalAssetValue: Double { assets.reduce(0) { $0 + $1.value } }
    var capitalValue: Double { remoteCapitalHistory.last?.value ?? (totalAccountBalance + totalAssetValue) }
    func categoryShare(_ amount: Double) -> Double { totalExpenses > 0 ? amount / totalExpenses : 0 }
    func categoryShare(_ amount: Double, total: Double) -> Double { total > 0 ? amount / total : 0 }
    // Keep account cash separate from investment assets, matching the web
    // net-worth service and avoiding a double count when a broker is exposed
    // as both an account and an asset.
    var totalAccountBalance: Double { accounts.filter { accountTypes[$0] != "investment" }.reduce(0) { $0 + balance(for: $1) } }
    func balance(for account: String) -> Double { remoteAccountBalances[account] ?? transactions.filter { $0.account == account }.reduce(0) { $0 + $1.signedAmount } }

    func refreshCapital(range: String) async {
        guard let client = remoteClient else { return }
        do {
            let netWorth = try await client.netWorth(range: range)
            var history = netWorth.series.map { ($0.date, Double($0.value) ?? 0) }
            let current = Double(netWorth.current) ?? 0
            if history.isEmpty || abs((history.last?.1 ?? 0) - current) > 0.005 {
                history.append((Self.isoDate.string(from: Date()), current))
            }
            remoteCapitalHistory = history
        } catch {
            remoteCapitalHistory = []
        }
    }

    func refreshRemote() async {
        guard let client = remoteClient else { connectionStatus = "Server unavailable — local data"; return }
        do {
            let remoteAccounts = try await client.accounts()
            remoteAccountIDs = remoteAccounts.reduce(into: [:]) { $0[$1.name] = $1.id }
            remoteAccountBalances = remoteAccounts.reduce(into: [:]) { $0[$1.name] = Double($1.balance ?? "") ?? 0 }
            accountTypes = remoteAccounts.reduce(into: [:]) { $0[$1.name] = $1.type }
            accounts = remoteAccounts.map(\.name)
            UserDefaults.standard.set(accounts, forKey: Self.accountNamesKey)
            UserDefaults.standard.set(accountTypes, forKey: Self.accountTypesKey)
            UserDefaults.standard.set(remoteAccountBalances, forKey: Self.accountBalancesKey)
            let currencyCodes = Set(remoteAccounts.map(\.currency))
            if currencyCodes.count == 1, let code = currencyCodes.first, !code.isEmpty {
                UserDefaults.standard.set(code, forKey: "aurum.displayCurrency")
            }
            let stored = UserDefaults.standard.data(forKey: Self.storageKey).flatMap { try? JSONDecoder().decode([TransactionItem].self, from: $0) } ?? []
            var keptByKey: [String: TransactionItem] = [:]
            for item in stored where item.localOnly { keptByKey[Self.dedupeKey(item)] = item }
            for item in transactions where item.localOnly { keptByKey[Self.dedupeKey(item)] = item }
            let keptLocal = Array(keptByKey.values)
            let remoteItems = try await client.transactions().map { item in
                TransactionItem(id: UUID(), type: item.type, amount: abs(Double(item.amount) ?? 0), description: item.description, account: item.account.name, date: item.date, currency: item.account.currency, merchant: item.merchant, categoryPrimary: item.category?.name, sourceJSON: nil, serverID: item.id)
            }
            transactions = (remoteItems + keptLocal).sorted { $0.date == $1.date ? $0.id.uuidString > $1.id.uuidString : $0.date > $1.date }
            if let nextBudgets = try? await client.budgetStatus() { budgets = nextBudgets }
            categories = (try? await client.categories()) ?? categories
            let namesByID = Self.categoryNamesByID(categories)
            categoryParents = categories.reduce(into: [:]) { result, child in
                guard let parentID = child.parentID, let parentName = namesByID[parentID] else { return }
                result[child.name] = parentName
            }
            if let nextGoals = try? await client.goals() { goals = nextGoals }
            if let nextRecurring = try? await client.recurring() { recurring = nextRecurring }
            assets = (try? await client.assets()) ?? assets
            let assetIDs = Set(assets.map(\.id))
            var valuationMap = assetValuations.filter { assetIDs.contains($0.key) }
            for asset in assets {
                if let values = try? await client.valuations(assetID: asset.id) {
                    valuationMap[asset.id] = values.map { ($0.asOfDate, Double($0.value) ?? 0) }
                }
            }
            assetValuations = valuationMap
            connectionStatus = "PostgreSQL server"
        } catch { connectionStatus = "Server unavailable — local data" }
    }

    func add(type: TransactionType, amount: Double, description: String, account: String, transferAccount: String?, categoryID: Int?, date: Date) async -> Bool {
        let dateString = Self.isoDate.string(from: date)
        if let client = remoteClient {
            guard let accountID = remoteAccountIDs[account] else { return false }
            if type == .transfer && transferAccount == nil { return false }
            do {
                let transferID = transferAccount.flatMap { remoteAccountIDs[$0] }
                try await client.create(accountID: accountID, transferAccountID: transferID, categoryID: categoryID, type: type, amount: amount, description: description, date: dateString)
                await refreshRemote(); return true
            } catch { connectionStatus = "Server unavailable — local data"; return false }
        }
        guard type != .transfer else { return false }
        transactions.append(TransactionItem(id: UUID(), type: type, amount: amount, description: description, account: account, date: dateString, localOnly: true))
        transactions.sort { $0.date > $1.date }
        return true
    }

    func addGoal(name: String, target: Double) async -> Bool {
        guard let client = remoteClient else { return false }
        do { try await client.createGoal(name: name, target: target); goals = (try? await client.goals()) ?? goals; return true }
        catch { connectionStatus = "Server unavailable — local data"; return false }
    }

    func addBudget(categoryID: Int, limit: Double) async -> Bool {
        guard let client = remoteClient else { return false }
        do { try await client.createBudget(categoryID: categoryID, limit: limit); budgets = (try? await client.budgetStatus()) ?? budgets; return true }
        catch { connectionStatus = "Server unavailable — local data"; return false }
    }

    func addRecurring(type: TransactionType, amount: Double, description: String, account: String, frequency: String, anchorDate: Date) async -> Bool {
        guard let client = remoteClient, let accountID = remoteAccountIDs[account] else { return false }
        do { try await client.createRecurring(accountID: accountID, type: type, amount: amount, description: description, frequency: frequency, anchorDate: Self.isoDate.string(from: anchorDate)); recurring = (try? await client.recurring()) ?? recurring; return true }
        catch { connectionStatus = "Server unavailable — local data"; return false }
    }

    func importCSV(from url: URL) throws -> Int {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let rows = try CSVParser.parse(String(decoding: Data(contentsOf: url), as: UTF8.self))
        guard rows.count > 1 else { return 0 }
        let headers = rows[0].map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
        guard let dateIndex = headers.firstIndex(of: "date"), let descriptionIndex = headers.firstIndex(of: "description"), let amountIndex = headers.firstIndex(of: "amount") else { throw CSVError.missingHeaders }
        let accountIndex = headers.firstIndex(of: "account")
        let typeIndex = headers.firstIndex(of: "type")
        var imported: [TransactionItem] = []
        var existingKeys = Set(transactions.map(Self.dedupeKey))
        for row in rows.dropFirst() where row.count >= headers.count {
            let rawAmount = row[amountIndex].trimmingCharacters(in: .whitespacesAndNewlines)
            let amount = Self.parseAmount(rawAmount)
            guard let value = amount, value != 0 else { continue }
            let type = typeIndex.flatMap { TransactionType(rawValue: row[$0].lowercased()) } ?? (value >= 0 ? .income : .expense)
            let item = TransactionItem(id: UUID(), type: type, amount: abs(value), description: row[descriptionIndex], account: accountIndex.map { row[$0] } ?? "Imported", date: row[dateIndex], currency: UserDefaults.standard.string(forKey: "aurum.displayCurrency") ?? "USD", localOnly: true)
            let key = Self.dedupeKey(item)
            if existingKeys.contains(key) { continue }
            existingKeys.insert(key)
            imported.append(item)
        }
        transactions.insert(contentsOf: imported, at: 0)
        return imported.count
    }

    func importJSON(from url: URL) throws -> Int {
        let fresh = withoutDuplicates(try parseJSON(from: url).map { item in
            var copy = item
            copy.localOnly = true
            return copy
        })
        transactions.insert(contentsOf: fresh, at: 0)
        return fresh.count
    }

    func importJSONAndSync(from url: URL) async throws -> (count: Int, synced: Bool) {
        let imported = try parseJSON(from: url)
        if remoteAccountIDs.isEmpty { await refreshRemote() }
        guard let client = remoteClient, !remoteAccountIDs.isEmpty else {
            let fresh = withoutDuplicates(imported.map { item in
                var copy = item
                copy.localOnly = true
                return copy
            })
            transactions.insert(contentsOf: fresh, at: 0)
            return (fresh.count, false)
        }
        let sendable = imported.filter { item in
            item.amount > 0 && String(item.date.prefix(10)).range(of: #"^\d{4}-\d{2}-\d{2}$"#, options: .regularExpression) != nil
        }
        let payload = sendable.compactMap { item -> RemoteCreatePayload? in
            guard let accountID = remoteAccountIDs[item.account] else { return nil }
            let markerID = item.externalID ?? "\(item.date)|\(item.amount)|\(item.description)|\(item.account)"
            var notes = "[import:\(markerID)]"
            if item.type == .transfer { notes += " · transfer_direction=\(item.direction == "in" ? "in" : "out")" }
            if let sourceJSON = item.sourceJSON { notes += " · \(sourceJSON)" }
            let merchant = item.merchant.map { String($0.prefix(150)) }
            return RemoteCreatePayload(accountID: accountID, categoryID: nil, transferAccountID: nil, type: item.type, amount: Self.posixDecimal(item.amount), description: String(item.description.prefix(255)), merchant: merchant, notes: notes, date: String(item.date.prefix(10)))
        }
        // Keep the import all-or-nothing from the user's point of view. A
        // transfer needs its destination account, and an unknown account must
        // never be silently reassigned to another server account. Zero amounts
        // and non-ISO dates are dropped first so one bad row does not 422 the batch.
        guard !sendable.isEmpty else { return (0, true) }
        guard payload.count == sendable.count else {
            let fresh = withoutDuplicates(imported.map { item in
                var copy = item
                copy.localOnly = true
                return copy
            })
            transactions.insert(contentsOf: fresh, at: 0)
            return (fresh.count, false)
        }
        _ = try await client.bulkCreate(payload)
        await refreshRemote()
        return (sendable.count, true)
    }

    private func parseJSON(from url: URL) throws -> [TransactionItem] {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let object = try JSONSerialization.jsonObject(with: Data(contentsOf: url))
        let records = JSONImporter.records(from: object)
        guard !records.isEmpty else { throw JSONImportError.noTransactions }
        return records.compactMap(JSONImporter.normalize)
    }

    private func save() {
        if let data = try? JSONEncoder().encode(transactions) { UserDefaults.standard.set(data, forKey: Self.storageKey) }
    }

    nonisolated static func posixDecimal(_ value: Double) -> String {
        String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), value)
    }

    nonisolated static func parseAmount(_ raw: String) -> Double? {
        var value = raw.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: " ", with: "").replacingOccurrences(of: "\u{00A0}", with: "")
        guard !value.isEmpty else { return nil }
        let negative = value.hasPrefix("-")
        if negative { value.removeFirst() }
        guard !value.isEmpty else { return nil }
        let hasComma = value.contains(",")
        let hasDot = value.contains(".")
        if hasComma && hasDot {
            if let comma = value.lastIndex(of: ","), let dot = value.lastIndex(of: "."), comma > dot {
                value = value.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
            } else {
                value = value.replacingOccurrences(of: ",", with: "")
            }
        } else if hasComma {
            if value.range(of: #"^\d{1,3}(,\d{3})+$"#, options: .regularExpression) != nil {
                value = value.replacingOccurrences(of: ",", with: "")
            } else {
                value = value.replacingOccurrences(of: ",", with: ".")
            }
        } else if value.range(of: #"^\d{1,3}(\.\d{3})+$"#, options: .regularExpression) != nil {
            value = value.replacingOccurrences(of: ".", with: "")
        }
        guard let number = Double(value), number.isFinite else { return nil }
        return negative ? -number : number
    }

    private static func dedupeKey(_ item: TransactionItem) -> String {
        "\(item.date)|\(posixDecimal(item.amount))|\(item.description)|\(item.account)"
    }

    private func withoutDuplicates(_ items: [TransactionItem]) -> [TransactionItem] {
        var seen = Set(transactions.map(Self.dedupeKey))
        return items.filter { item in
            let key = Self.dedupeKey(item)
            if seen.contains(key) { return false }
            seen.insert(key)
            return true
        }
    }

    private static let isoDate: DateFormatter = { let formatter = DateFormatter(); formatter.dateFormat = "yyyy-MM-dd"; return formatter }()
}

enum CSVError: LocalizedError { case missingHeaders; var errorDescription: String? { "CSV must contain date, description and amount columns." } }
enum JSONImportError: LocalizedError { case noTransactions; var errorDescription: String? { "JSON does not contain usable transactions." } }

enum JSONImporter {
    typealias Record = [String: Any]

    static func records(from object: Any) -> [Record] {
        if let array = object as? [Record] { return array }
        guard let dictionary = object as? Record else { return [] }
        if let transactions = dictionary["transactions"] as? [Record] { return transactions }
        guard let accounts = dictionary["accounts"] as? [Record] else { return [] }
        return accounts.flatMap { account in
            (account["transactions"] as? [Record] ?? []).map { transaction in
                var merged = transaction
                if let name = account["name"] { merged["account_name"] = name }
                if let institution = account["institution"] ?? account["bank"] { merged["institution"] = institution }
                if let last4 = account["last4"] ?? account["last_4"] { merged["last4"] = last4 }
                return merged
            }
        }
    }

    static func normalize(_ record: Record) -> TransactionItem? {
        guard let rawDate = value(record, keys: ["date", "transaction_date", "posted_date", "posting_date", "authorized_date", "datetime", "posted_datetime", "timestamp"]),
              let amount = number(value(record, keys: ["normalized_amount", "amount", "transaction_amount", "value", "total"])) else { return nil }
        let rawType = string(value(record, keys: ["direction", "type"]))?.lowercased()
        let detailedCategory = string(value(record, keys: ["corrected_detailed", "personal_finance_category_detailed"]))?.lowercased()
        let primaryCategory = string(value(record, keys: ["corrected_primary", "personal_finance_category_primary"]))?.lowercased()
        let name = string(value(record, keys: ["name", "merchant_name"]))?.lowercased() ?? ""
        let isCardPayment = rawType == "credit_card_payment" || rawType == "card_payment" || (detailedCategory?.contains("credit_card_payment") ?? false) || name.contains("credit card payment")
        let hasNormalized = record["normalized_amount"] != nil
        let income = ["credit", "income", "refund", "inflow", "deposit"].contains(rawType ?? "")
            || (hasNormalized && amount >= 0 && !["debit", "expense", "outflow", "withdrawal"].contains(rawType ?? ""))
            || (!hasNormalized && rawType == nil && amount < 0)
        let accountObject = record["account"] as? Record
        let categoryObject = record["category"] as? Record ?? record["personal_finance_category"] as? Record
        let locationObject = record["location"] as? Record
        let description = string(value(record, keys: ["description", "memo", "details", "original_description", "raw_description", "transaction_description"]))
            ?? string(value(record, keys: ["merchant", "merchant_name", "payee", "counterparty", "vendor", "store", "name"]))
            ?? "Imported transaction"
        let account = string(value(record, keys: ["account_name", "card_name", "card"]))
            ?? accountObject.flatMap { string(value($0, keys: ["name", "id"])) }
            ?? "Imported"
        let resolvedType: TransactionType = isCardPayment || rawType == "transfer" || primaryCategory == "transfers" ? .transfer : (income ? .income : .expense)
        let sourceJSON = (try? JSONSerialization.data(withJSONObject: record)).flatMap { String(data: $0, encoding: .utf8) }
        let location = locationObject.map {
            LocationInfo(address: string(value($0, keys: ["address"])), city: string(value($0, keys: ["city"])), state: string(value($0, keys: ["state"])), postalCode: string(value($0, keys: ["postal_code", "postalCode"])), country: string(value($0, keys: ["country"])))
        } ?? ((record["location_address"] != nil || record["location_city"] != nil) ? LocationInfo(address: string(record["location_address"]), city: string(record["location_city"]), state: string(record["location_region"]), postalCode: string(record["location_postal_code"]), country: string(record["location_country"])) : nil)
        return TransactionItem(
            id: UUID(), type: resolvedType, amount: abs(amount), description: description,
            account: account, date: String(string(rawDate) ?? "").prefix(10).description,
            accountID: string(value(record, keys: ["account_id"])) ?? accountObject.flatMap { string(value($0, keys: ["id"])) },
            accountType: string(value(record, keys: ["account_type"])) ?? accountObject.flatMap { string(value($0, keys: ["type"])) },
            externalID: string(value(record, keys: ["id", "transaction_id", "transactionId", "external_id", "reference", "reference_number"])),
            postedAt: string(value(record, keys: ["posted_at", "posted_datetime", "posting_date"])),
            currency: string(value(record, keys: ["currency", "currency_code", "iso_currency_code"])) ?? accountObject.flatMap { string(value($0, keys: ["currency"])) },
            merchant: string(value(record, keys: ["merchant", "merchant_name", "payee", "counterparty", "vendor", "store"])),
            direction: resolvedType == .transfer ? (income ? "in" : "out") : rawType,
            institution: string(value(record, keys: ["bank", "institution", "institution_name", "provider"])) ?? accountObject.flatMap { string(value($0, keys: ["institution", "bank"])) },
            last4: string(value(record, keys: ["last4", "last_4", "mask", "account_mask", "card_last4"])) ?? accountObject.flatMap { string(value($0, keys: ["last4", "last_4"])) },
            categoryPrimary: string(value(categoryObject ?? [:], keys: ["primary", "personal_finance_category_primary", "name"])) ?? string(value(record, keys: ["category_name", "personal_finance_category_primary"])),
            categoryDetailed: string(value(categoryObject ?? [:], keys: ["detailed", "personal_finance_category_detailed"])) ?? detailedCategory,
            pending: (value(record, keys: ["pending"]) as? NSNumber)?.boolValue,
            location: location,
            sourceJSON: sourceJSON
        )
    }

    private static func value(_ record: Record, keys: [String]) -> Any? {
        for key in keys where record[key] != nil { return record[key] }
        return nil
    }

    private static func string(_ value: Any?) -> String? {
        if let value = value as? String { return value }
        if let value = value as? NSNumber { return value.stringValue }
        return nil
    }

    private static func number(_ value: Any?) -> Double? {
        if let value = value as? NSNumber { return value.doubleValue }
        guard let raw = string(value) else { return nil }
        return FinanceStore.parseAmount(raw)
    }
}

enum CSVParser {
    static func parse(_ text: String) -> [[String]] {
        let firstLine = text.split(whereSeparator: \.isNewline).first.map(String.init) ?? ""
        let delimiter: Character = firstLine.filter { $0 == ";" }.count > firstLine.filter { $0 == "," }.count ? ";" : ","
        var rows = [[String]](), row = [String](), field = "", quoted = false
        var iterator = text.makeIterator()
        while let character = iterator.next() {
            if character == "\"" { quoted.toggle() }
            else if character == delimiter && !quoted { row.append(field); field = "" }
            else if character.isNewline && !quoted { row.append(field.trimmingCharacters(in: .whitespacesAndNewlines)); rows.append(row); row = []; field = "" }
            else { field.append(character) }
        }
        if !field.isEmpty || !row.isEmpty { row.append(field); rows.append(row) }
        return rows.filter { !$0.allSatisfy(\.isEmpty) }
    }
}

struct NetWorthChart: View {
    let values: [(date: String, value: Double)]
    private var dataSignature: String { values.map { "\($0.date):\($0.value)" }.joined(separator: "|") }

    var body: some View {
        NetWorthChartContent(values: values).id(dataSignature)
    }
}

private struct NetWorthChartContent: View {
    let values: [(date: String, value: Double)]
    @StateObject private var controller = ChartController()

    var body: some View {
        NativeChart(controller: controller)
            .task {
                let series = controller.chart.addSeries(LineSeries.self, options: LineSeriesOptions())
                let chartValues = values.isEmpty ? [("2000-01-01", 0)] : values
                let data = chartValues.map { point in
                    let parts = point.date.split(separator: "-").compactMap { Int($0) }
                    let year = parts.count > 0 ? parts[0] : 2000
                    let month = parts.count > 1 ? parts[1] : 1
                    let day = parts.count > 2 ? parts[2] : 1
                    return LineData(time: .businessDay(year: year, month: month, day: day), value: point.value)
                }
                series.setData(data)
                controller.chart.timeScale.fitContent()
            }
    }
}

struct MetricCard: View {
    let title: String
    let value: String
    let delta: String
    let tint: Color

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Text(title).font(.subheadline).foregroundStyle(.secondary)
                Text(value).font(.system(size: 25, weight: .semibold, design: .rounded))
                Label(delta, systemImage: "arrow.up.right")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(tint)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct ConnectionBadge: View {
    let status: String
    let count: Int
    private var color: Color {
        if status == "PostgreSQL server" { return .green }
        if status.hasPrefix("Connecting") { return .orange }
        return .red
    }
    var body: some View {
        Label("\(status) · \(count)", systemImage: "circle.fill")
            .font(.caption)
            .foregroundStyle(color)
            .help("Data source and loaded transaction count")
    }
}

struct CategoryRow: View {
    let name: String
    let value: String
    let share: Double
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
          VStack(alignment: .leading, spacing: 6) {
            HStack {
                Circle().fill(color).frame(width: 8, height: 8)
                Text(name).font(.subheadline)
                Spacer()
                Text(value).font(.subheadline.weight(.medium))
            }
            GeometryReader { proxy in
                Capsule().fill(Color.primary.opacity(0.08)).overlay(alignment: .leading) {
                    Capsule().fill(color).frame(width: proxy.size.width * share)
                }
            }
            .frame(height: 5)
          }
        }
        .buttonStyle(.plain)
    }
}

struct Card<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        content()
            .padding(18)
            .background(Color.surface1, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.primary.opacity(0.09)))
    }
}

struct LogoMark: View {
    var body: some View {
        Image(systemName: "circle.hexagongrid.fill")
            .font(.system(size: 25))
            .foregroundStyle(.blue)
    }
}

struct EmptySectionView: View {
    let title: String
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "square.stack.3d.up")
                .font(.system(size: 32))
                .foregroundStyle(.secondary)
            Text(title).font(.title2.weight(.semibold))
            Text("This workspace is ready for live Aurum data.")
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

extension Color {
    static let surface0 = Color(nsColor: .windowBackgroundColor)
    static let surface1 = Color(nsColor: .controlBackgroundColor)
}
