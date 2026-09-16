import SwiftUI
import Charts

struct HistoryReportsView: View {
    enum ChartXAxisLabelStyle: Equatable {
        case hourMinute
        case monthDay
    }

    enum UptimeBucketLabelStyle: Equatable {
        case time
        case dateTime
        case date
    }

    static let metadataMarkersEnabledByDefault = true
    static let metadataMarkerAnnotationYOffset: CGFloat = 32
    static let metadataMarkerBackgroundOpacity: Double = 0.78
    static let rangePickerWidth: CGFloat = 120

    @StateObject private var historyVM = HistoryViewModel()
    @State private var showsMetadataMarkers = Self.metadataMarkersEnabledByDefault
    @EnvironmentObject var appVM: AppViewModel

    init(graphSite: String? = nil) {
        let viewModel = HistoryViewModel()
        if let graphSite {
            viewModel.graphSite = graphSite
        }
        _historyVM = StateObject(wrappedValue: viewModel)
    }

    var body: some View {
        let graphDateDomain = historyVM.graphDateDomain()
        let metadataMarkerToggleEnabled = Self.shouldShowMetadataMarkers(for: historyVM.graphSite)

        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Dashboard")
                    .font(.title3)
                    .fontWeight(.semibold)
                Spacer()
                Picker("Site", selection: $historyVM.graphSite) {
                    ForEach(historyVM.availableGraphSites, id: \.self) { site in
                        Text(site).tag(site)
                    }
                }
                .frame(width: 190)
                Picker("Range", selection: $historyVM.graphRange) {
                    ForEach(HistoryViewModel.GraphRange.allCases) { range in
                        Text(range.rawValue).tag(range)
                    }
                }
                .frame(width: Self.rangePickerWidth)
                Toggle("Markers", isOn: $showsMetadataMarkers)
                    .toggleStyle(.switch)
                    .disabled(!metadataMarkerToggleEnabled)
                Button("Refresh") { historyVM.reload() }
            }
            .padding(.horizontal, 14)
            .padding(.top, 14)

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    metricCard(title: "Uptime", value: formattedPercentage(historyVM.uptimePercentage) + "%", tint: appVM.settings.statusColorUp.color)
                    metricCard(title: "Avg Latency", value: historyVM.averageLatencyMs > 0 ? "\(historyVM.averageLatencyMs) ms" : "-", tint: .secondary)
                    metricCard(title: "P95 Latency", value: historyVM.p95LatencyMs > 0 ? "\(historyVM.p95LatencyMs) ms" : "-", tint: .secondary)
                    metricCard(title: "Samples", value: "\(historyVM.graphEvents.count)", tint: .secondary)
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("Performance Trend (ms)")
                        .font(.headline)
                        .foregroundStyle(.primary)

                    GroupBox {
                        VStack(alignment: .leading, spacing: 10) {
                            let visibility = appVM.settings.performanceTrendMetricVisibility

                            if visibility.hasVisibleMetric {
                                HStack(spacing: 0) {
                                    if visibility.showHighest {
                                        compactMetric(title: "HIGHEST", value: historyVM.peakLatencyMs, tint: Color.red)
                                    }
                                    if visibility.showLowest {
                                        compactMetric(title: "LOWEST", value: historyVM.performanceSamples.map(\.minMs).min() ?? 0, tint: Color.green)
                                    }
                                    if visibility.showAverage {
                                        compactMetric(title: "AVERAGE", value: historyVM.averageLatencyMs, tint: Color.purple)
                                    }
                                    if visibility.showP95 {
                                        compactMetric(title: "P95", value: historyVM.p95LatencyMs, tint: Color.teal)
                                    }
                                    if visibility.showP99 {
                                        compactMetric(title: "P99", value: historyVM.p99LatencyMs, tint: Color.blue)
                                    }
                                }
                                .background(
                                    RoundedRectangle(cornerRadius: 10)
                                        .fill(Color.secondary.opacity(0.08))
                                )
                            }

                            Chart {
                                ForEach(historyVM.performanceSamples) { sample in
                            AreaMark(
                                x: .value("Time", sample.timestamp),
                                y: .value("Average ms", sample.avgMs)
                            )
                            .interpolationMethod(.monotone)
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [Color.blue.opacity(0.28), Color.blue.opacity(0.06)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )

                            LineMark(
                                x: .value("Time", sample.timestamp),
                                y: .value("Average ms", sample.avgMs)
                            )
                            .lineStyle(StrokeStyle(lineWidth: 2.2))
                            .interpolationMethod(.monotone)
                            .foregroundStyle(Color.blue.opacity(0.9))

                            PointMark(
                                x: .value("Time", sample.timestamp),
                                y: .value("Average ms", sample.avgMs)
                            )
                            .symbolSize(14)
                            .foregroundStyle(Color.blue.opacity(0.85))
                                }

                                if Self.shouldRenderMetadataMarkers(
                                    for: historyVM.graphSite,
                                    isEnabled: showsMetadataMarkers
                                ) {
                                    ForEach(historyVM.metadataMarkers) { marker in
                                RuleMark(x: .value("Metadata Change", marker.timestamp))
                                    .foregroundStyle(Color.orange.opacity(0.9))
                                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                                    .annotation(
                                        position: .top,
                                        alignment: Self.metadataMarkerAnnotationAlignment(for: marker, in: graphDateDomain),
                                        spacing: 6
                                    ) {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(Self.metadataMarkerTitle(for: marker))
                                                .font(.caption.weight(.semibold))
                                            Text(marker.timestamp.formatted(date: .abbreviated, time: .shortened))
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                        }
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 6)
                                        .background(
                                            RoundedRectangle(cornerRadius: 8)
                                                .fill(Color(NSColor.windowBackgroundColor).opacity(Self.metadataMarkerBackgroundOpacity))
                                        )
                                        .offset(y: Self.metadataMarkerAnnotationYOffset)
                                    }
                                    }
                                }
                            }
                            .chartYAxis {
                                AxisMarks(position: .leading) { value in
                                    AxisGridLine(stroke: StrokeStyle(lineWidth: 1))
                                        .foregroundStyle(.quaternary)
                                    AxisValueLabel {
                                        if let ms = value.as(Int.self) {
                                            Text("\(ms)ms")
                                        }
                                    }
                                }
                            }
                            .chartXAxis {
                                AxisMarks(values: .automatic(desiredCount: 6)) { value in
                                    AxisGridLine(stroke: StrokeStyle(lineWidth: 1))
                                        .foregroundStyle(.quaternary)
                                    switch Self.chartXAxisLabelStyle(for: historyVM.graphRange) {
                                    case .hourMinute:
                                        AxisValueLabel(format: .dateTime.hour().minute())
                                    case .monthDay:
                                        AxisValueLabel(format: .dateTime.day().month(.abbreviated))
                                    }
                                }
                            }
                            .chartXScale(domain: graphDateDomain)
                            .chartLegend(.hidden)
                            .frame(height: 260)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("Uptime Timeline")
                        .font(.headline)
                        .foregroundStyle(.primary)

                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(Array(Self.orderedTimelines(
                            historyVM.uptimeTimelines(thresholdMs: appVM.settings.defaultThresholdMs),
                            using: appVM.monitors
                        ).enumerated()), id: \.element.id) { index, timeline in
                            let siteStatus = latestStatus(for: timeline.siteName)
                            let buckets = historyVM.uptimeBuckets(
                                for: timeline.siteName,
                                thresholdMs: appVM.settings.defaultThresholdMs,
                                referenceDate: Date()
                            )
                            UptimeTimelineRow(
                                rowIndex: index,
                                siteName: timeline.siteName,
                                statusIconName: iconName(for: siteStatus),
                                statusIconColor: iconColor(for: siteStatus),
                                uptimePercentage: timeline.uptimePercentage,
                                buckets: buckets,
                                range: historyVM.graphRange,
                                rangeStartLabel: rangeStartLabel,
                                upColor: appVM.settings.statusColorUp.color,
                                downColor: appVM.settings.statusColorFailure.color,
                                warningColor: appVM.settings.statusColorWarning.color,
                                degradedColor: appVM.settings.statusColorDegraded.color,
                                noDataColor: appVM.settings.statusColorOffline.color.opacity(0.35)
                            ) {
                                WindowManager.shared.showHistory(
                                    appVM: appVM,
                                    selectedName: timeline.siteName,
                                    timeFilter: historyTimeFilter(for: historyVM.graphRange),
                                    graphSite: timeline.siteName,
                                    graphRange: historyVM.graphRange
                                )
                            } onSelectBlock: { bucket in
                                WindowManager.shared.showHistory(
                                    appVM: appVM,
                                    selectedName: timeline.siteName,
                                    timeFilter: .allTime,
                                    graphSite: timeline.siteName,
                                    graphRange: historyVM.graphRange,
                                    dateRange: bucket.bucketStart...bucket.bucketEnd
                                )
                            }
                        }
                    }
                }

                if Self.shouldShowTrackingTimeline(for: historyVM.graphSite) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Tracking Timeline")
                            .font(.headline)
                            .foregroundStyle(.primary)

                        GroupBox {
                            VStack(alignment: .leading, spacing: 10) {
                                if historyVM.trackingTimelineEntries.isEmpty {
                                    Text("No tracked values recorded.")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                } else {
                                    ForEach(historyVM.trackingTimelineEntries) { entry in
                                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                                            Circle()
                                                .fill(Color.orange)
                                                .frame(width: 8, height: 8)
                                            Text("\(entry.label) \(entry.value)")
                                                .font(.subheadline.weight(.semibold))
                                            Spacer()
                                            Text(entry.firstDetectedAt.formatted(date: .abbreviated, time: .shortened))
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }

                Spacer(minLength: 0)
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 14)
            }
        }
        .onAppear { historyVM.reload() }
    }

    static func orderedTimelines(
        _ timelines: [HistoryViewModel.SiteUptimeTimeline],
        using monitors: [SiteMonitor]
    ) -> [HistoryViewModel.SiteUptimeTimeline] {
        let orderLookup = Dictionary(uniqueKeysWithValues: monitors.enumerated().map { ($1.nameOrHost, $0) })
        return timelines.sorted { lhs, rhs in
            let leftIndex = orderLookup[lhs.siteName] ?? Int.max
            let rightIndex = orderLookup[rhs.siteName] ?? Int.max
            if leftIndex != rightIndex {
                return leftIndex < rightIndex
            }
            return lhs.siteName.localizedCaseInsensitiveCompare(rhs.siteName) == .orderedAscending
        }
    }

    private func latestStatus(for siteName: String) -> SiteStatus {
        guard let monitor = appVM.monitors.first(where: { $0.nameOrHost == siteName }) else {
            return .unknown
        }
        if !monitor.isEnabled {
            return .paused
        }
        return appVM.statuses[monitor.id] ?? .unknown
    }

    private func iconName(for status: SiteStatus) -> String {
        switch status {
        case .up:
            return "checkmark.circle.fill"
        case .down:
            return "xmark.octagon.fill"
        case .checking:
            return "clock.fill"
        case .paused:
            return "pause.circle.fill"
        case .unknown:
            return "questionmark.circle.fill"
        }
    }

    private func iconColor(for status: SiteStatus) -> Color {
        switch status {
        case .up:
            return appVM.settings.statusColorUp.color
        case .down:
            return appVM.settings.statusColorFailure.color
        case .checking:
            return appVM.settings.statusColorWarning.color
        case .paused:
            return appVM.settings.statusColorOffline.color
        case .unknown:
            return appVM.settings.statusColorOffline.color.opacity(0.7)
        }
    }

    private func metricCard(title: String, value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title3.weight(.semibold))
                .foregroundStyle(tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.secondary.opacity(0.08))
        )
    }

    private func compactMetric(title: String, value: Int, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            HStack(spacing: 6) {
                Circle()
                    .fill(tint)
                    .frame(width: 8, height: 8)
                Text("\(value)ms")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.primary)
            }
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var rangeStartLabel: String {
        "\(historyVM.graphRange.rawValue) ago"
    }

    private func historyTimeFilter(for range: HistoryViewModel.GraphRange) -> HistoryViewModel.TimeFilter {
        switch range {
        case .last1h: return .last1h
        case .last2h: return .last2h
        case .last6h: return .last6h
        case .last12h: return .last12h
        case .last24h: return .last24h
        case .last48h: return .last48h
        case .last3d: return .last3d
        case .last5d: return .last5d
        case .last7d: return .last7d
        case .last14d: return .last14d
        case .last30d: return .last30d
        case .last60d: return .last60d
        case .last90d: return .last90d
        }
    }

    private func formattedPercentage(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = .current
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        return formatter.string(from: NSNumber(value: value)) ?? String(format: "%.2f", value)
    }

    static func tooltipShouldRenderBelow(rowIndex: Int) -> Bool {
        rowIndex == 0
    }

    static func shouldShowMetadataMarkers(for graphSite: String) -> Bool {
        graphSite != "All Sites"
    }

    static func shouldRenderMetadataMarkers(for graphSite: String, isEnabled: Bool) -> Bool {
        isEnabled && shouldShowMetadataMarkers(for: graphSite)
    }

    static func shouldShowTrackingTimeline(for graphSite: String) -> Bool {
        graphSite != "All Sites"
    }

    static func shouldShowDayMarkers(for range: HistoryViewModel.GraphRange) -> Bool {
        switch range {
        case .last1h, .last2h, .last6h, .last12h, .last24h, .last48h, .last3d, .last5d, .last7d:
            return true
        case .last14d, .last30d, .last60d, .last90d:
            return false
        }
    }

    static func dayMarkerIndices(
        for buckets: [HistoryViewModel.UptimeBucket],
        calendar: Calendar = .current
    ) -> [Int] {
        guard !buckets.isEmpty else { return [] }

        var indices = [0]
        for index in buckets.indices.dropFirst() {
            let previousDay = calendar.startOfDay(for: buckets[index - 1].bucketStart)
            let currentDay = calendar.startOfDay(for: buckets[index].bucketStart)
            if previousDay != currentDay {
                indices.append(index)
            }
        }
        return indices
    }

    static func dayMarkerLabelOffsetX(
        markerX: CGFloat,
        availableWidth: CGFloat,
        labelWidth: CGFloat
    ) -> CGFloat {
        markerX + labelWidth <= availableWidth
            ? markerX
            : max(0, markerX - labelWidth)
    }

    static func dayMarkerLabelUsesTrailingAlignment(
        markerX: CGFloat,
        availableWidth: CGFloat,
        labelWidth: CGFloat
    ) -> Bool {
        markerX + labelWidth > availableWidth
    }

    static func chartXAxisLabelStyle(for range: HistoryViewModel.GraphRange) -> ChartXAxisLabelStyle {
        switch range {
        case .last1h, .last2h, .last6h, .last12h, .last24h:
            return .hourMinute
        case .last48h, .last3d, .last5d, .last7d, .last14d, .last30d, .last60d, .last90d:
            return .monthDay
        }
    }

    static func uptimeBucketLabelStyle(for range: HistoryViewModel.GraphRange) -> UptimeBucketLabelStyle {
        switch range {
        case .last1h, .last2h, .last6h, .last12h, .last24h:
            return .dateTime
        case .last48h, .last3d, .last5d, .last7d:
            return .dateTime
        case .last14d, .last30d, .last60d, .last90d:
            return .date
        }
    }

    static func metadataMarkerTitle(for marker: HistoryViewModel.MetadataMarker) -> String {
        "\(marker.label) \(marker.value)"
    }

    static func metadataMarkerAnnotationAlignment(
        for marker: HistoryViewModel.MetadataMarker,
        in domain: ClosedRange<Date>
    ) -> Alignment {
        let span = domain.upperBound.timeIntervalSince(domain.lowerBound)
        guard span > 0 else { return .center }

        let progress = marker.timestamp.timeIntervalSince(domain.lowerBound) / span

        if progress >= 0.88 {
            return .trailing
        }

        if progress <= 0.12 {
            return .leading
        }

        return .center
    }
}

private struct UptimeTimelineRow: View {
    let rowIndex: Int
    let siteName: String
    let statusIconName: String
    let statusIconColor: Color
    let uptimePercentage: Double
    let buckets: [HistoryViewModel.UptimeBucket]
    let range: HistoryViewModel.GraphRange
    let rangeStartLabel: String
    let upColor: Color
    let downColor: Color
    let warningColor: Color
    let degradedColor: Color
    let noDataColor: Color
    let onSelect: () -> Void
    let onSelectBlock: (HistoryViewModel.UptimeBucket) -> Void

    @State private var hoveredBucketID: Int?

    var body: some View {
        ZStack(alignment: .topLeading) {
            Button(action: onSelect) {
                Color.clear
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(RoundedRectangle(cornerRadius: 12))
            }
            .buttonStyle(.plain)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 8) {
            Button(action: onSelect) {
                HStack(alignment: .center) {
                    Image(systemName: statusIconName)
                        .foregroundStyle(statusIconColor)
                    Text(siteName)
                        .font(.headline)
                    Spacer()
                    Text("\(formattedUptimePercentage(uptimePercentage))%")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.primary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)

            GeometryReader { proxy in
                    let spacing: CGFloat = 3
                    let count = max(buckets.count, 1)
                    let totalSpacing = spacing * CGFloat(max(count - 1, 0))
                    let availableWidth = max(proxy.size.width, 0)
                    let barWidth = max(4, (availableWidth - totalSpacing) / CGFloat(count))
                    let tooltipWidth: CGFloat = 192
                    let tooltipHeight: CGFloat = 72
                    let hoveredBucket = hoveredBucketID.flatMap { id in buckets.first(where: { $0.id == id }) }
                    let tooltipBelow = HistoryReportsView.tooltipShouldRenderBelow(rowIndex: rowIndex)
                    let showDayMarkers = HistoryReportsView.shouldShowDayMarkers(for: range)
                    let dayMarkerIndices = showDayMarkers
                        ? HistoryReportsView.dayMarkerIndices(for: buckets)
                        : []
                    let markerLabelWidth: CGFloat = 52
                    let tooltipX = hoveredBucket.map {
                        tooltipOffsetX(
                            bucketID: $0.id,
                            availableWidth: availableWidth,
                            barWidth: barWidth,
                            spacing: spacing,
                            tooltipWidth: tooltipWidth
                        )
                    }

                    ZStack(alignment: .topLeading) {
                        if showDayMarkers {
                            ForEach(dayMarkerIndices, id: \.self) { bucketIndex in
                                let markerX = CGFloat(bucketIndex) * (barWidth + spacing) - (spacing / 2)
                                let markerDate = buckets[bucketIndex].bucketStart
                                Text(markerDate.formatted(.dateTime.month(.abbreviated).day()))
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .frame(
                                        width: markerLabelWidth,
                                        alignment: HistoryReportsView.dayMarkerLabelUsesTrailingAlignment(
                                            markerX: markerX,
                                            availableWidth: availableWidth,
                                            labelWidth: markerLabelWidth
                                        ) ? .trailing : .leading
                                    )
                                    .offset(x: HistoryReportsView.dayMarkerLabelOffsetX(
                                        markerX: markerX,
                                        availableWidth: availableWidth,
                                        labelWidth: markerLabelWidth
                                    ))

                                if bucketIndex > 0 {
                                    Rectangle()
                                        .fill(Color.secondary.opacity(0.35))
                                        .frame(width: 1, height: 28)
                                        .offset(x: markerX, y: 16)
                                }
                            }
                            .allowsHitTesting(false)
                        }

                        HStack(alignment: .center, spacing: spacing) {
                            ForEach(buckets) { bucket in
                                let isHovered = hoveredBucketID == bucket.id
                                Button {
                                    onSelectBlock(bucket)
                                } label: {
                                    Rectangle()
                                        .fill(color(for: bucket.status))
                                        .frame(width: barWidth, height: 28)
                                        .clipShape(.rect(cornerRadius: 2))
                                        .overlay {
                                            if isHovered {
                                                Rectangle()
                                                    .fill(Color.white.opacity(0.25))
                                            }
                                        }
                                        .onHover { isHovering in
                                            if isHovering {
                                                hoveredBucketID = bucket.id
                                            } else if hoveredBucketID == bucket.id {
                                                hoveredBucketID = nil
                                            }
                                        }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .offset(y: showDayMarkers ? 20 : 0)
                        .frame(maxWidth: .infinity, alignment: .leading)

                        if let hoveredBucket, let tooltipX {
                            tooltipCard(for: hoveredBucket)
                                .frame(width: tooltipWidth, alignment: .leading)
                                .offset(x: tooltipX, y: tooltipYOffset(isBelowTopRow: tooltipBelow, tooltipHeight: tooltipHeight))
                                .allowsHitTesting(false)
                        }
                    }
                    .frame(height: showDayMarkers ? 48 : 28, alignment: .topLeading)
                }
                .frame(height: HistoryReportsView.shouldShowDayMarkers(for: range) ? 48 : 28)
                .zIndex(1)
                .accessibilityLabel("\(siteName) uptime timeline")

                HStack {
                    Text(rangeStartLabel)
                        .foregroundStyle(.secondary)
                        .font(.caption)
                    Spacer()
                    Text("Today")
                        .foregroundStyle(.secondary)
                        .font(.caption)
                }
                .padding(.top, 2)
                .contentShape(Rectangle())
                .onTapGesture(perform: onSelect)
            }
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 12)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.secondary.opacity(0.04))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.secondary.opacity(0.12), lineWidth: 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: 12))
    }

    private func tooltipOffsetX(
        bucketID: Int,
        availableWidth: CGFloat,
        barWidth: CGFloat,
        spacing: CGFloat,
        tooltipWidth: CGFloat
    ) -> CGFloat {
        let barCenter = CGFloat(bucketID) * (barWidth + spacing) + (barWidth / 2)
        let unclamped = barCenter - (tooltipWidth / 2)
        return min(max(0, unclamped), max(0, availableWidth - tooltipWidth))
    }

    private func tooltipCard(for bucket: HistoryViewModel.UptimeBucket) -> some View {
        let status = bucket.status
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: iconName(for: status))
                    .foregroundStyle(color(for: status))
                Text("\(title(for: status)) - \(formattedUptimePercentage(bucket.uptimePercentage))%")
                    .font(.headline)
                Spacer()
            }

            Text(bucketPeriodLabel(bucket, range: range))
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(nsColor: .windowBackgroundColor))
                .shadow(color: .black.opacity(0.12), radius: 6, x: 0, y: 2)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.secondary.opacity(0.10), lineWidth: 1)
        )
    }

    private func tooltipYOffset(isBelowTopRow: Bool, tooltipHeight: CGFloat) -> CGFloat {
        isBelowTopRow ? 30 : -(tooltipHeight + 4)
    }

    private func bucketPeriodLabel(_ bucket: HistoryViewModel.UptimeBucket, range: HistoryViewModel.GraphRange) -> String {
        let formatter = DateFormatter()
        switch HistoryReportsView.uptimeBucketLabelStyle(for: range) {
        case .time:
            formatter.dateStyle = .none
            formatter.timeStyle = .short
        case .dateTime:
            formatter.dateStyle = .medium
            formatter.timeStyle = .short
        case .date:
            formatter.dateStyle = .medium
            formatter.timeStyle = .none
        }
        return formatter.string(from: bucket.bucketStart)
    }

    private func title(for status: HistoryViewModel.UptimeBlockStatus) -> String {
        switch status {
        case .up: return "Up"
        case .down: return "Downtime"
        case .warning: return "Warning"
        case .degraded: return "Degraded"
        case .noData: return "No Data"
        }
    }

    private func iconName(for status: HistoryViewModel.UptimeBlockStatus) -> String {
        switch status {
        case .up: return "checkmark.circle.fill"
        case .down: return "xmark.octagon.fill"
        case .warning: return "exclamationmark.circle.fill"
        case .degraded: return "exclamationmark.triangle.fill"
        case .noData: return "questionmark.circle.fill"
        }
    }

    private func color(for status: HistoryViewModel.UptimeBlockStatus) -> Color {
        switch status {
        case .up:
            return upColor
        case .down:
            return downColor
        case .warning:
            return warningColor
        case .degraded:
            return degradedColor
        case .noData:
            return noDataColor
        }
    }

    private func formattedUptimePercentage(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = .current
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        return formatter.string(from: NSNumber(value: value)) ?? String(format: "%.2f", value)
    }

    private func formattedPercentage(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = .current
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        return formatter.string(from: NSNumber(value: value)) ?? String(format: "%.2f", value)
    }
}
