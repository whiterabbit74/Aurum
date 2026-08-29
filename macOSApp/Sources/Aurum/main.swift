import SwiftUI
import LightweightChartsNative

@main
struct AurumApp: App {
    @AppStorage("aurum.theme") private var theme = Theme.system.rawValue

    var body: some Scene {
        WindowGroup("Aurum") {
            ContentView(theme: Binding(
                get: { Theme(rawValue: theme) ?? .system },
                set: { theme = $0.rawValue }
            ))
            .frame(minWidth: 980, minHeight: 640)
        }
        .windowStyle(.hiddenTitleBar)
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
    @Binding var theme: Theme
    @State private var selection = "Dashboard"

    private let navigation = [
        ("Dashboard", "rectangle.grid.2x2"),
        ("Net Worth", "chart.line.uptrend.xyaxis"),
        ("Transactions", "arrow.left.arrow.right"),
        ("Accounts", "building.columns"),
        ("Budgets", "target"),
        ("Goals", "flag"),
        ("Reports", "chart.bar.xaxis"),
    ]

    var body: some View {
        NavigationSplitView {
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
                        Label("Settings", systemImage: "gearshape")
                            .tag("Settings")
                    }
                }
                .listStyle(.sidebar)

                Divider()
                HStack {
                    Image(systemName: "person.crop.circle.fill")
                        .foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Personal workspace").font(.caption.weight(.medium))
                        Text("Local data").font(.caption2).foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding(16)
            }
            .navigationSplitViewColumnWidth(min: 210, ideal: 230)
        } detail: {
            Group {
                if selection == "Dashboard" {
                    DashboardView(theme: $theme)
                } else {
                    EmptySectionView(title: selection)
                }
            }
            .background(Color.surface0)
            .preferredColorScheme(theme.colorScheme)
        }
        .preferredColorScheme(theme.colorScheme)
    }
}

struct DashboardView: View {
    @Binding var theme: Theme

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
                    Picker("Theme", selection: $theme) {
                        ForEach(Theme.allCases) { item in
                            Text(item.label).tag(item)
                        }
                    }
                    .frame(width: 120)
                }

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                    MetricCard(title: "Net worth", value: "$124,580", delta: "+8.4%", tint: .blue)
                    MetricCard(title: "This month", value: "$8,240", delta: "+12.1%", tint: .green)
                    MetricCard(title: "Savings rate", value: "32.6%", delta: "+4.8%", tint: .orange)
                }

                HStack(alignment: .top, spacing: 14) {
                    Card {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text("Net worth").font(.headline)
                                Spacer()
                                Text("Last 12 months").font(.caption).foregroundStyle(.secondary)
                            }
                            NetWorthChart()
                                .frame(height: 260)
                        }
                    }
                    .frame(maxWidth: .infinity)

                    Card {
                        VStack(alignment: .leading, spacing: 14) {
                            Text("Spending by category").font(.headline)
                            CategoryRow(name: "Housing", value: "$2,100", share: 0.68, color: .blue)
                            CategoryRow(name: "Food & dining", value: "$840", share: 0.42, color: .orange)
                            CategoryRow(name: "Transport", value: "$520", share: 0.26, color: .green)
                            CategoryRow(name: "Subscriptions", value: "$180", share: 0.12, color: .purple)
                            Spacer(minLength: 0)
                        }
                    }
                    .frame(width: 280, height: 320)
                }
            }
            .padding(30)
            .frame(maxWidth: 1180, alignment: .leading)
        }
    }
}

struct NetWorthChart: View {
    @StateObject private var controller = ChartController()

    var body: some View {
        NativeChart(controller: controller)
            .task {
                let series = controller.chart.addSeries(LineSeries.self, options: LineSeriesOptions())
                let values = [96_200.0, 98_400, 101_100, 99_800, 104_600, 108_900, 110_200, 113_400, 116_800, 119_300, 121_900, 124_580]
                let data = values.enumerated().map { index, value in
                    LineData(time: .businessDay(year: 2026, month: 1 + index / 28, day: 1 + index % 28), value: value)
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

struct CategoryRow: View {
    let name: String
    let value: String
    let share: Double
    let color: Color

    var body: some View {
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
