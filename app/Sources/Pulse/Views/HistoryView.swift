import SwiftUI

struct HistoryView: View {
    static let refreshButtonSymbolName = "arrow.clockwise"
    static let refreshButtonHelpText = "Refresh history"
    static let namePickerWidth: CGFloat = 220
    static let searchFieldWidth: CGFloat = 180
    static let exportButtonWidth: CGFloat = 96
    static let clearButtonWidth: CGFloat = 60

    @StateObject private var historyVM: HistoryViewModel
    @EnvironmentObject var appVM: AppViewModel

    init(
        selectedName: String? = nil,
        timeFilter: HistoryViewModel.TimeFilter? = nil,
        graphSite: String? = nil,
        graphRange: HistoryViewModel.GraphRange? = nil,
        dateRange: ClosedRange<Date>? = nil
    ) {
        let viewModel = HistoryViewModel()
        if let selectedName {
            viewModel.selectedName = selectedName
        }
        if let timeFilter {
            viewModel.timeFilter = timeFilter
        }
        if let graphSite {
            viewModel.graphSite = graphSite
        }
        if let graphRange {
            viewModel.graphRange = graphRange
        }
        viewModel.dateRange = dateRange
        self._historyVM = StateObject(wrappedValue: viewModel)
    }

    var body: some View {
        VStack {
            HStack(spacing: 12) {
                Picker("Time", selection: $historyVM.timeFilter) {
                    ForEach(HistoryViewModel.TimeFilter.allCases) { Text($0.rawValue).tag($0) }
                }
                .frame(width: 140)
                Picker("Name", selection: $historyVM.selectedName) {
                    ForEach(historyVM.availableNames, id: \.self) { name in
                        Text(name).tag(name)
                    }
                }
                .frame(width: Self.namePickerWidth)
                Picker("Status", selection: $historyVM.statusFilter) {
                    ForEach(HistoryViewModel.StatusFilter.allCases) { status in
                        Text(status.rawValue).tag(status)
                    }
                }
                .frame(width: 100)
                TextField("Search", text: $historyVM.search)
                    .frame(minWidth: Self.searchFieldWidth, maxWidth: .infinity)
                    .layoutPriority(1)
                HStack(spacing: 8) {
                    Button("Export CSV") {
                        let panel = NSSavePanel()
                        panel.nameFieldStringValue = defaultCSVFileName()
                        if panel.runModal() == .OK, let url = panel.url {
                            try? historyVM.exportCSV().write(to: url, atomically: true, encoding: .utf8)
                        }
                    }
                    .frame(width: Self.exportButtonWidth)
                    Button("Clear") { historyVM.clear() }
                        .frame(width: Self.clearButtonWidth)
                    Button {
                        historyVM.reload()
                    } label: {
                        Image(systemName: Self.refreshButtonSymbolName)
                    }
                    .help(Self.refreshButtonHelpText)
                }
                .fixedSize(horizontal: true, vertical: false)
            }
            .frame(maxWidth: .infinity)
            .padding()

            if let dateRange = historyVM.dateRange {
                Text("Showing \(Self.dateRangeSummary(for: dateRange))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal)
            }

            Table(historyVM.filteredEvents) {
                TableColumn("Timestamp") { Text($0.timestamp.formatted()) }
                    .width(120)
                TableColumn("Site") { Text($0.monitorName) }
                    .width(min: 120, ideal: 180)
                TableColumn("Trigger") { Text($0.trigger.rawValue.capitalized) }
                    .width(70)
                TableColumn("Method") { Text($0.method) }
                    .width(50)
                TableColumn("URL") { Text($0.url) }
                TableColumn("Status") { event in
                    Text(event.statusCode.map { "\(event.status) (\($0))" } ?? event.status)
                        .foregroundStyle(statusColor(for: event))
                }
                .width(80)
                TableColumn("Duration") { Text($0.durationMs.map { "\($0) ms" } ?? "-") }
                    .width(80)
                TableColumn("Tracked Value") { event in
                    Text(Self.metadataText(for: event))
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                .width(min: 120, ideal: 180)
                TableColumn("") { event in
                    Button {
                        historyVM.delete(eventID: event.id)
                    } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(.plain)
                    .help("Delete this history item")
                }
                .width(32)
            }
        }
        .onAppear { historyVM.reload() }
        .onChange(of: historyVM.timeFilter) { _, _ in
            historyVM.dateRange = nil
        }
    }

    private func statusColor(for event: HistoryEvent) -> Color {
        if event.status == "OK" {
            return appVM.settings.statusColorUp.color
        }
        return appVM.settings.statusColorFailure.color
    }

    private func defaultCSVFileName() -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd"
        return "pulse-history-\(formatter.string(from: Date())).csv"
    }

    static func metadataText(for event: HistoryEvent) -> String {
        let label = event.metadataLabel?.trimmingCharacters(in: .whitespacesAndNewlines)
        let value = event.metadataValue?.trimmingCharacters(in: .whitespacesAndNewlines)

        guard let value, !value.isEmpty else { return "-" }
        if let label, !label.isEmpty {
            return "\(label): \(value)"
        }
        return value
    }

    static func dateRangeSummary(for range: ClosedRange<Date>) -> String {
        let dateFormatter = DateFormatter()
        dateFormatter.calendar = Calendar(identifier: .gregorian)
        dateFormatter.locale = .current
        dateFormatter.timeZone = .current
        dateFormatter.dateFormat = "d MMM yyyy"

        let timeFormatter = DateFormatter()
        timeFormatter.calendar = Calendar(identifier: .gregorian)
        timeFormatter.locale = .current
        timeFormatter.timeZone = .current
        timeFormatter.timeStyle = .short

        func formatted(_ date: Date) -> String {
            "\(dateFormatter.string(from: date)) \(timeFormatter.string(from: date))"
        }

        return "\(formatted(range.lowerBound)) - \(formatted(range.upperBound))"
    }
}
