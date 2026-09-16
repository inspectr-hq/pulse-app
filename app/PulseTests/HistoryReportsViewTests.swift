import XCTest
@testable import Pulse

final class HistoryReportsViewTests: XCTestCase {
    func testRangePickerHasRoomForRangeLabels() {
        XCTAssertEqual(HistoryReportsView.rangePickerWidth, 120)
    }

    func testHistoryFilterWidthsPrioritizeNameOverSearch() {
        XCTAssertGreaterThan(HistoryView.namePickerWidth, 170)
        XCTAssertEqual(HistoryView.searchFieldWidth, 180)
    }

    func testHistoryActionButtonsReserveSpaceForTheirLabels() {
        XCTAssertGreaterThanOrEqual(HistoryView.exportButtonWidth, 90)
        XCTAssertGreaterThanOrEqual(HistoryView.clearButtonWidth, 56)
    }

    func testHistoryMetadataTextCombinesLabelAndValue() {
        let event = HistoryEvent(
            timestamp: Date(timeIntervalSince1970: 1_700_000_000),
            monitorID: UUID(),
            monitorName: "Site A",
            url: "https://a.dev",
            method: "GET",
            status: "OK",
            statusCode: 200,
            durationMs: 42,
            reason: nil,
            trigger: .manual,
            metadataLabel: "Version",
            metadataValue: "2.6.0"
        )

        XCTAssertEqual(HistoryView.metadataText(for: event), "Version: 2.6.0")
    }

    func testHistoryMetadataTextFallsBackToDashWithoutMetadata() {
        let event = HistoryEvent(
            timestamp: Date(timeIntervalSince1970: 1_700_000_000),
            monitorID: UUID(),
            monitorName: "Site A",
            url: "https://a.dev",
            method: "GET",
            status: "OK",
            statusCode: 200,
            durationMs: 42,
            reason: nil,
            trigger: .manual
        )

        XCTAssertEqual(HistoryView.metadataText(for: event), "-")
    }

    func testHistoryRefreshButtonUsesExpectedSymbol() {
        XCTAssertEqual(HistoryView.refreshButtonSymbolName, "arrow.clockwise")
    }

    func testHistoryRefreshButtonUsesExpectedHelpText() {
        XCTAssertEqual(HistoryView.refreshButtonHelpText, "Refresh history")
    }

    func testHistoryDateRangeSummaryIncludesBothBoundaries() {
        let start = Date(timeIntervalSince1970: 1_757_985_600)
        let end = start.addingTimeInterval(3_600)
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

        XCTAssertEqual(
            HistoryView.dateRangeSummary(for: start...end),
            "\(dateFormatter.string(from: start)) \(timeFormatter.string(from: start)) - \(dateFormatter.string(from: end)) \(timeFormatter.string(from: end))"
        )
    }

    func testTooltipIsBelowForFirstRow() {
        XCTAssertTrue(HistoryReportsView.tooltipShouldRenderBelow(rowIndex: 0))
    }

    func testTooltipIsAboveForLaterRows() {
        XCTAssertFalse(HistoryReportsView.tooltipShouldRenderBelow(rowIndex: 1))
        XCTAssertFalse(HistoryReportsView.tooltipShouldRenderBelow(rowIndex: 3))
    }

    func testMetadataMarkerTitleUsesLabelAndValue() {
        let marker = HistoryViewModel.MetadataMarker(
            timestamp: Date(timeIntervalSince1970: 1_700_000_000),
            label: "Version",
            value: "2.6.0"
        )

        XCTAssertEqual(HistoryReportsView.metadataMarkerTitle(for: marker), "Version 2.6.0")
    }

    func testMetadataMarkersRenderOnlyForSingleSiteSelection() {
        XCTAssertFalse(HistoryReportsView.shouldShowMetadataMarkers(for: "All Sites"))
        XCTAssertTrue(HistoryReportsView.shouldShowMetadataMarkers(for: "Site A"))
    }

    func testMetadataMarkersAreEnabledByDefault() {
        XCTAssertTrue(HistoryReportsView.metadataMarkersEnabledByDefault)
    }

    func testMetadataMarkersRenderWhenToggleIsOnForSingleSiteSelection() {
        XCTAssertTrue(
            HistoryReportsView.shouldRenderMetadataMarkers(
                for: "Site A",
                isEnabled: true
            )
        )
    }

    func testMetadataMarkersDoNotRenderWhenToggleIsOff() {
        XCTAssertFalse(
            HistoryReportsView.shouldRenderMetadataMarkers(
                for: "Site A",
                isEnabled: false
            )
        )
    }

    func testMetadataMarkersDoNotRenderForAllSitesWhenToggleIsOn() {
        XCTAssertFalse(
            HistoryReportsView.shouldRenderMetadataMarkers(
                for: "All Sites",
                isEnabled: true
            )
        )
    }

    func testTrackingTimelineShowsOnlyForSingleSiteSelection() {
        XCTAssertFalse(HistoryReportsView.shouldShowTrackingTimeline(for: "All Sites"))
        XCTAssertTrue(HistoryReportsView.shouldShowTrackingTimeline(for: "Site A"))
    }

    func testChartXAxisLabelStyleUsesTimeFor24Hours() {
        XCTAssertEqual(
            HistoryReportsView.chartXAxisLabelStyle(for: .last24h),
            .hourMinute
        )
        XCTAssertEqual(
            HistoryReportsView.chartXAxisLabelStyle(for: .last1h),
            .hourMinute
        )
    }

    func testUptimeBucketLabelsIncludeDateAndTimeFor48Hours() {
        XCTAssertEqual(
            HistoryReportsView.uptimeBucketLabelStyle(for: .last48h),
            .dateTime
        )
        XCTAssertEqual(
            HistoryReportsView.uptimeBucketLabelStyle(for: .last24h),
            .dateTime
        )
    }

    func testUptimeBucketLabelsIncludeDateAndTimeForShorterRanges() {
        for range in [
            HistoryViewModel.GraphRange.last1h,
            .last2h,
            .last6h,
            .last12h,
            .last24h
        ] {
            XCTAssertEqual(
                HistoryReportsView.uptimeBucketLabelStyle(for: range),
                .dateTime,
                "Expected a date and time for \(range)"
            )
        }
    }

    func testDayMarkersAreShownForRangesUpToThreeDays() {
        XCTAssertTrue(HistoryReportsView.shouldShowDayMarkers(for: .last1h))
        XCTAssertTrue(HistoryReportsView.shouldShowDayMarkers(for: .last24h))
        XCTAssertTrue(HistoryReportsView.shouldShowDayMarkers(for: .last3d))
        XCTAssertTrue(HistoryReportsView.shouldShowDayMarkers(for: .last5d))
        XCTAssertTrue(HistoryReportsView.shouldShowDayMarkers(for: .last7d))
        XCTAssertFalse(HistoryReportsView.shouldShowDayMarkers(for: .last14d))
    }

    func testDayMarkerIndicesStartBetweenBlocksWhenTheCalendarDayChanges() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let dayOne = calendar.date(from: DateComponents(year: 2026, month: 9, day: 15, hour: 22))!
        let dayTwo = calendar.date(from: DateComponents(year: 2026, month: 9, day: 16, hour: 2))!
        let dayThree = calendar.date(from: DateComponents(year: 2026, month: 9, day: 16, hour: 6))!

        XCTAssertEqual(
            HistoryReportsView.dayMarkerIndices(
                for: [
                    HistoryViewModel.UptimeBucket(id: 0, bucketStart: dayOne, bucketEnd: dayTwo, status: .up, sampleCount: 1, successCount: 1),
                    HistoryViewModel.UptimeBucket(id: 1, bucketStart: dayTwo, bucketEnd: dayThree, status: .up, sampleCount: 1, successCount: 1)
                ],
                calendar: calendar
            ),
            [0, 1]
        )
    }

    func testDayMarkerLabelMovesLeftWhenTheMarkerIsNearTheRightEdge() {
        XCTAssertEqual(
            HistoryReportsView.dayMarkerLabelOffsetX(
                markerX: 370,
                availableWidth: 400,
                labelWidth: 52
            ),
            318
        )
        XCTAssertEqual(
            HistoryReportsView.dayMarkerLabelOffsetX(
                markerX: 180,
                availableWidth: 400,
                labelWidth: 52
            ),
            180
        )
        XCTAssertTrue(
            HistoryReportsView.dayMarkerLabelUsesTrailingAlignment(
                markerX: 370,
                availableWidth: 400,
                labelWidth: 52
            )
        )
        XCTAssertFalse(
            HistoryReportsView.dayMarkerLabelUsesTrailingAlignment(
                markerX: 180,
                availableWidth: 400,
                labelWidth: 52
            )
        )
    }

    func testChartXAxisLabelStyleUsesDateForLongerRanges() {
        XCTAssertEqual(
            HistoryReportsView.chartXAxisLabelStyle(for: .last7d),
            .monthDay
        )
        XCTAssertEqual(
            HistoryReportsView.chartXAxisLabelStyle(for: .last30d),
            .monthDay
        )
        XCTAssertEqual(
            HistoryReportsView.chartXAxisLabelStyle(for: .last90d),
            .monthDay
        )
        XCTAssertEqual(
            HistoryReportsView.chartXAxisLabelStyle(for: .last60d),
            .monthDay
        )
    }

    func testMetadataMarkerAnnotationAlignmentUsesTrailingNearRightEdge() {
        let marker = HistoryViewModel.MetadataMarker(
            timestamp: Date(timeIntervalSince1970: 190),
            label: "Version",
            value: "2.6.0"
        )
        let domain = Date(timeIntervalSince1970: 100)...Date(timeIntervalSince1970: 200)

        XCTAssertEqual(
            HistoryReportsView.metadataMarkerAnnotationAlignment(for: marker, in: domain),
            .trailing
        )
    }

    func testMetadataMarkerAnnotationAlignmentUsesLeadingNearLeftEdge() {
        let marker = HistoryViewModel.MetadataMarker(
            timestamp: Date(timeIntervalSince1970: 110),
            label: "Version",
            value: "2.6.0"
        )
        let domain = Date(timeIntervalSince1970: 100)...Date(timeIntervalSince1970: 200)

        XCTAssertEqual(
            HistoryReportsView.metadataMarkerAnnotationAlignment(for: marker, in: domain),
            .leading
        )
    }

    func testMetadataMarkerAnnotationAlignmentUsesCenterAwayFromEdges() {
        let marker = HistoryViewModel.MetadataMarker(
            timestamp: Date(timeIntervalSince1970: 150),
            label: "Version",
            value: "2.6.0"
        )
        let domain = Date(timeIntervalSince1970: 100)...Date(timeIntervalSince1970: 200)

        XCTAssertEqual(
            HistoryReportsView.metadataMarkerAnnotationAlignment(for: marker, in: domain),
            .center
        )
    }

    func testMetadataMarkerAnnotationVerticalOffsetKeepsBalloonLowerInChart() {
        XCTAssertEqual(HistoryReportsView.metadataMarkerAnnotationYOffset, 32)
    }

    func testMetadataMarkerBackgroundOpacityIsSemiTransparent() {
        XCTAssertEqual(HistoryReportsView.metadataMarkerBackgroundOpacity, 0.78, accuracy: 0.001)
    }
}
