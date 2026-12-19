import XCTest
@testable import Pulse

@MainActor
final class AppViewModelBehaviorTests: XCTestCase {
    func testMenuVisibilityCanBeToggledWithoutDisablingMonitoring() {
        let monitor = SiteMonitor(url: URL(string: "https://a.com")!)
        let store = SpyMonitorStore(monitors: [monitor])
        let vm = AppViewModel(monitorStore: store, historyStore: SpyHistoryStore(),
                              webhookDispatcher: SpyWebhookDispatcher(), launchAtLogin: SpyLaunchAtLogin(),
                              notifications: SpyNotifications(), monitorNetworkPath: false)
        vm.setShowInMenuBar(false, for: monitor.id)
        XCTAssertFalse(store.monitors[0].showInMenuBar)
        XCTAssertTrue(store.monitors[0].isEnabled)
        vm.setShowInMenuBar(true, for: monitor.id)
        XCTAssertTrue(store.monitors[0].showInMenuBar)
    }

    func testTwoDayPauseUsesPersistedDurationOnEveryPause() {
        let monitor = SiteMonitor(url: URL(string: "https://a.com")!)
        let store = SpyMonitorStore(monitors: [monitor])
        let vm = AppViewModel(monitorStore: store, historyStore: SpyHistoryStore(),
                              webhookDispatcher: SpyWebhookDispatcher(), launchAtLogin: SpyLaunchAtLogin(),
                              notifications: SpyNotifications(), monitorNetworkPath: false)
        vm.settings.setPauseDurationUnit(.days)
        vm.settings.pauseDurationValue = 2
        vm.persistSettings()

        let restored = AppViewModel(monitorStore: store, historyStore: SpyHistoryStore(),
                                    webhookDispatcher: SpyWebhookDispatcher(), launchAtLogin: SpyLaunchAtLogin(),
                                    notifications: SpyNotifications(), monitorNetworkPath: false)
        XCTAssertEqual(restored.settings.pauseDurationUnit, .days)
        let now = Date()
        restored.pauseMonitor(id: monitor.id, now: now)
        XCTAssertEqual(restored.monitors[0].pausedUntil, now.addingTimeInterval(172_800))
        restored.resumeMonitor(id: monitor.id)
        let later = now.addingTimeInterval(60)
        restored.pauseMonitor(id: monitor.id, now: later)
        XCTAssertEqual(restored.monitors[0].pausedUntil, later.addingTimeInterval(172_800))
    }

    func testResumeEnablesPreviouslyDisabledSite() async {
        let monitor = SiteMonitor(url: URL(string: "https://a.com")!, isEnabled: false)
        let store = SpyMonitorStore(monitors: [monitor])
        let checker = CountingChecker(.up(statusCode: 200, responseTimeMs: 10, checkedAt: Date()))
        let vm = AppViewModel(checker: checker, monitorStore: store, historyStore: SpyHistoryStore(),
                              webhookDispatcher: SpyWebhookDispatcher(), launchAtLogin: SpyLaunchAtLogin(),
                              notifications: SpyNotifications(), monitorNetworkPath: false)
        vm.resumeMonitor(id: monitor.id)
        XCTAssertTrue(store.monitors[0].isEnabled)
        XCTAssertEqual(vm.statuses[monitor.id], .unknown)
        await vm.check(monitorID: monitor.id, trigger: .automatic)
        XCTAssertEqual(checker.calls, 1)
    }

    func testPauseTimerAutomaticallyResumesMonitoring() async throws {
        let monitor = SiteMonitor(url: URL(string: "https://a.com")!)
        var settings = AppSettings()
        settings.pauseDurationMinutes = 1
        let checker = CountingChecker(.up(statusCode: 200, responseTimeMs: 10, checkedAt: Date()))
        let vm = AppViewModel(checker: checker, monitorStore: SpyMonitorStore(monitors: [monitor], settings: settings),
                              historyStore: SpyHistoryStore(), webhookDispatcher: SpyWebhookDispatcher(),
                              launchAtLogin: SpyLaunchAtLogin(), notifications: SpyNotifications(),
                              monitorNetworkPath: false)
        vm.pauseMonitor(id: monitor.id, now: Date().addingTimeInterval(-59.5))
        vm.start()
        defer { vm.stop() }
        for _ in 0..<100 {
            if vm.monitors[0].pausedUntil == nil && checker.calls > 0 { break }
            try await Task.sleep(for: .milliseconds(50))
        }
        XCTAssertNil(vm.monitors[0].pausedUntil)
        XCTAssertGreaterThan(checker.calls, 0)
    }

    func testTemporaryPauseSkipsAutomaticChecksAndExpiresPerSite() async throws {
        let a = SiteMonitor(url: URL(string: "https://a.com")!)
        let b = SiteMonitor(url: URL(string: "https://b.com")!)
        var settings = AppSettings()
        settings.pauseDurationMinutes = 5
        let store = SpyMonitorStore(monitors: [a, b], settings: settings)
        let checker = CountingChecker(.up(statusCode: 200, responseTimeMs: 10, checkedAt: Date()))
        let vm = AppViewModel(checker: checker, monitorStore: store, historyStore: SpyHistoryStore(),
                              webhookDispatcher: SpyWebhookDispatcher(), launchAtLogin: SpyLaunchAtLogin(),
                              notifications: SpyNotifications(), monitorNetworkPath: false)
        let now = Date()
        vm.pauseMonitor(id: a.id, now: now)
        let deadline = now.addingTimeInterval(300)
        XCTAssertEqual(store.monitors[0].pausedUntil, deadline)
        XCTAssertTrue(store.monitors[0].isEnabled)
        XCTAssertEqual(vm.statuses[a.id], .paused)

        await vm.checkAll(autoOnly: true)
        XCTAssertEqual(checker.calls, 1)
        XCTAssertEqual(vm.statuses[a.id], .paused)
        vm.resumeExpiredPauses(now: deadline)
        XCTAssertNil(store.monitors[0].pausedUntil)
        XCTAssertEqual(vm.statuses[a.id], .unknown)
        await vm.check(monitorID: a.id, trigger: .automatic)
        XCTAssertEqual(checker.calls, 2)
    }

    func testManualCheckDuringTemporaryPauseKeepsPausedStatus() async {
        let monitor = SiteMonitor(url: URL(string: "https://a.com")!)
        let checker = CountingChecker(.up(statusCode: 200, responseTimeMs: 10, checkedAt: Date()))
        let history = SpyHistoryStore()
        let vm = AppViewModel(checker: checker, monitorStore: SpyMonitorStore(monitors: [monitor]),
                              historyStore: history, webhookDispatcher: SpyWebhookDispatcher(),
                              launchAtLogin: SpyLaunchAtLogin(), notifications: SpyNotifications(),
                              monitorNetworkPath: false)
        vm.pauseMonitor(id: monitor.id)
        await vm.checkMonitor(id: monitor.id)
        XCTAssertEqual(checker.calls, 1)
        XCTAssertEqual(history.events.count, 1)
        XCTAssertEqual(vm.statuses[monitor.id], .paused)
        vm.resumeMonitor(id: monitor.id)
        XCTAssertNil(vm.monitors[0].pausedUntil)
        XCTAssertEqual(vm.statuses[monitor.id], .unknown)
    }

    func testTemporaryPauseSurvivesCodableRoundTripAndLegacyData() throws {
        let monitor = SiteMonitor(url: URL(string: "https://a.com")!)
        let legacy = try JSONEncoder().encode(monitor)
        var decoded = try JSONDecoder().decode(SiteMonitor.self, from: legacy)
        XCTAssertNil(decoded.pausedUntil)
        decoded.pausedUntil = Date().addingTimeInterval(600)
        let roundTrip = try JSONDecoder().decode(SiteMonitor.self, from: JSONEncoder().encode(decoded))
        XCTAssertEqual(roundTrip.pausedUntil, decoded.pausedUntil)
        XCTAssertTrue(roundTrip.isTemporarilyPaused())
        let settings = try JSONDecoder().decode(AppSettings.self, from: Data("{}".utf8))
        XCTAssertEqual(settings.pauseDurationMinutes, 30)
    }

    func testSiteMonitorCodableRoundTripsResponseMetadataExtraction() throws {
        let monitor = SiteMonitor(
            url: URL(string: "https://example.com/health")!,
            displayName: "Example",
            method: .get,
            responseMetadataExtraction: ResponseMetadataExtraction(
                isEnabled: true,
                label: "Version",
                mode: .jsonPath,
                pattern: "$.version"
            )
        )

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let data = try encoder.encode(monitor)
        let decoded = try decoder.decode(SiteMonitor.self, from: data)

        let extraction = try XCTUnwrap(decoded.responseMetadataExtraction)
        XCTAssertTrue(extraction.isEnabled)
        XCTAssertEqual(extraction.label, "Version")
        XCTAssertEqual(extraction.mode, .jsonPath)
        XCTAssertEqual(extraction.pattern, "$.version")
    }

    func testSiteMonitorDecodesWithoutResponseMetadataExtraction() throws {
        let json = """
        {
          "id": "00000000-0000-0000-0000-000000000001",
          "url": "https://example.com/health",
          "displayName": "Example",
          "isEnabled": true,
          "method": "GET",
          "body": "",
          "headers": [],
          "allowInsecureSSL": false,
          "thresholdMs": 2000,
          "keyword": "",
          "createdAt": "2026-06-05T08:00:00Z"
        }
        """

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let monitor = try decoder.decode(SiteMonitor.self, from: Data(json.utf8))

        XCTAssertNil(monitor.responseMetadataExtraction)
        XCTAssertEqual(monitor.url.absoluteString, "https://example.com/health")
        XCTAssertEqual(monitor.method, .get)
    }

    func testAddMonitorPersistsAndInitializesUnknownStatus() {
        let store = SpyMonitorStore(monitors: [])
        let vm = AppViewModel(
            checker: StaticChecker(.up(statusCode: 200, responseTimeMs: 10, checkedAt: Date())),
            monitorStore: store,
            historyStore: SpyHistoryStore(),
            webhookDispatcher: SpyWebhookDispatcher(),
            launchAtLogin: SpyLaunchAtLogin(),
            notifications: SpyNotifications()
        )

        let error = vm.addMonitor(rawURL: "inspectr.dev", name: "Inspectr")

        XCTAssertNil(error)
        XCTAssertEqual(vm.monitors.count, 1)
        XCTAssertEqual(vm.monitors[0].displayName, "Inspectr")
        XCTAssertEqual(vm.monitors[0].url.absoluteString, "https://inspectr.dev")
        XCTAssertEqual(vm.statuses[vm.monitors[0].id], .unknown)
        XCTAssertEqual(store.savedMonitorsCalls, 1)
    }

    func testAddMonitorRejectsInvalidURL() {
        let store = SpyMonitorStore(monitors: [])
        let vm = AppViewModel(
            checker: StaticChecker(.up(statusCode: 200, responseTimeMs: 10, checkedAt: Date())),
            monitorStore: store,
            historyStore: SpyHistoryStore(),
            webhookDispatcher: SpyWebhookDispatcher(),
            launchAtLogin: SpyLaunchAtLogin(),
            notifications: SpyNotifications()
        )

        let error = vm.addMonitor(rawURL: "", name: "Bad")

        XCTAssertNotNil(error)
        XCTAssertEqual(vm.monitors.count, 0)
        XCTAssertEqual(store.savedMonitorsCalls, 0)
    }

    func testUpdateMonitorPersistsChanges() {
        let monitor = SiteMonitor(url: URL(string: "https://a.com")!, displayName: "A")
        let store = SpyMonitorStore(monitors: [monitor])
        let vm = AppViewModel(
            checker: StaticChecker(.up(statusCode: 200, responseTimeMs: 10, checkedAt: Date())),
            monitorStore: store,
            historyStore: SpyHistoryStore(),
            webhookDispatcher: SpyWebhookDispatcher(),
            launchAtLogin: SpyLaunchAtLogin(),
            notifications: SpyNotifications()
        )

        var updated = monitor
        updated.displayName = "A2"
        updated.thresholdMs = 3000
        vm.updateMonitor(updated)

        XCTAssertEqual(vm.monitors[0].displayName, "A2")
        XCTAssertEqual(vm.monitors[0].thresholdMs, 3000)
        XCTAssertEqual(store.savedMonitorsCalls, 1)
    }

    func testDuplicateMonitorCreatesDisabledCopyWithPrefixedName() {
        let monitor = SiteMonitor(
            url: URL(string: "https://a.com/health")!,
            displayName: "Alpha",
            isEnabled: true,
            method: .post,
            body: "{\"ping\":true}",
            headers: [HeaderEntry(name: "X-Test", value: "1")],
            allowInsecureSSL: true,
            thresholdMs: 3456,
            keyword: "pong",
            responseMetadataExtraction: ResponseMetadataExtraction(
                isEnabled: true,
                label: "Version",
                mode: .regex,
                pattern: "version=(.*)"
            ),
            createdAt: Date(timeIntervalSince1970: 1_700_000_000)
        )
        let store = SpyMonitorStore(monitors: [monitor])
        let vm = AppViewModel(
            checker: StaticChecker(.up(statusCode: 200, responseTimeMs: 10, checkedAt: Date())),
            monitorStore: store,
            historyStore: SpyHistoryStore(),
            webhookDispatcher: SpyWebhookDispatcher(),
            launchAtLogin: SpyLaunchAtLogin(),
            notifications: SpyNotifications()
        )

        vm.duplicateMonitor(id: monitor.id)

        XCTAssertEqual(vm.monitors.count, 2)
        let duplicate = try? XCTUnwrap(vm.monitors.last)
        XCTAssertNotNil(duplicate)
        XCTAssertEqual(duplicate?.displayName, "Copy of Alpha")
        XCTAssertEqual(duplicate?.url, monitor.url)
        XCTAssertEqual(duplicate?.isEnabled, false)
        XCTAssertEqual(duplicate?.method, monitor.method)
        XCTAssertEqual(duplicate?.body, monitor.body)
        XCTAssertEqual(duplicate?.headers, monitor.headers)
        XCTAssertEqual(duplicate?.allowInsecureSSL, monitor.allowInsecureSSL)
        XCTAssertEqual(duplicate?.thresholdMs, monitor.thresholdMs)
        XCTAssertEqual(duplicate?.keyword, monitor.keyword)
        XCTAssertEqual(duplicate?.responseMetadataExtraction, monitor.responseMetadataExtraction)
        XCTAssertNotEqual(duplicate?.createdAt, monitor.createdAt)
        XCTAssertNotEqual(duplicate?.id, monitor.id)
        XCTAssertEqual(store.savedMonitorsCalls, 1)
        XCTAssertEqual(vm.statuses[duplicate!.id], .paused)
    }

    func testRemoveMonitorDeletesStateAndPersists() {
        let monitor = SiteMonitor(url: URL(string: "https://a.com")!, displayName: "A")
        let store = SpyMonitorStore(monitors: [monitor])
        let vm = AppViewModel(
            checker: StaticChecker(.up(statusCode: 200, responseTimeMs: 10, checkedAt: Date())),
            monitorStore: store,
            historyStore: SpyHistoryStore(),
            webhookDispatcher: SpyWebhookDispatcher(),
            launchAtLogin: SpyLaunchAtLogin(),
            notifications: SpyNotifications()
        )

        vm.removeMonitor(id: monitor.id)

        XCTAssertTrue(vm.monitors.isEmpty)
        XCTAssertNil(vm.statuses[monitor.id])
        XCTAssertEqual(store.savedMonitorsCalls, 1)
    }

    func testReorderMonitorMovesItemAndPersistsOrder() {
        let first = SiteMonitor(url: URL(string: "https://a.com")!, displayName: "A")
        let second = SiteMonitor(url: URL(string: "https://b.com")!, displayName: "B")
        let third = SiteMonitor(url: URL(string: "https://c.com")!, displayName: "C")
        let store = SpyMonitorStore(monitors: [first, second, third])
        let vm = AppViewModel(
            checker: StaticChecker(.up(statusCode: 200, responseTimeMs: 10, checkedAt: Date())),
            monitorStore: store,
            historyStore: SpyHistoryStore(),
            webhookDispatcher: SpyWebhookDispatcher(),
            launchAtLogin: SpyLaunchAtLogin(),
            notifications: SpyNotifications()
        )

        vm.reorderMonitor(id: third.id, before: first.id)

        XCTAssertEqual(vm.monitors.map(\.displayName), ["C", "A", "B"])
        XCTAssertEqual(store.savedMonitorsCalls, 1)
        XCTAssertEqual(store.monitors.map(\.displayName), ["C", "A", "B"])
    }

    func testSaveSettingsPersistsAndCallsLaunchAtLogin() {
        let launchSpy = SpyLaunchAtLogin()
        let store = SpyMonitorStore(monitors: [])
        let vm = AppViewModel(
            checker: StaticChecker(.up(statusCode: 200, responseTimeMs: 10, checkedAt: Date())),
            monitorStore: store,
            historyStore: SpyHistoryStore(),
            webhookDispatcher: SpyWebhookDispatcher(),
            launchAtLogin: launchSpy,
            notifications: SpyNotifications()
        )

        vm.settings.launchAtLogin = true
        vm.settings.pingIntervalSeconds = 120
        vm.saveSettings()

        XCTAssertEqual(store.savedSettingsCalls, 1)
        XCTAssertEqual(store.lastSavedSettings?.pingIntervalSeconds, 120)
        XCTAssertEqual(launchSpy.lastValue, true)
    }

    func testCheckWritesHistoryEventForUpResult() async throws {
        let monitor = SiteMonitor(url: URL(string: "https://a.com")!, displayName: "A", isEnabled: true, method: .get)
        let historySpy = SpyHistoryStore()
        let vm = AppViewModel(
            checker: StaticChecker(.up(statusCode: 200, responseTimeMs: 88, checkedAt: Date(timeIntervalSince1970: 1_700_000_010))),
            monitorStore: SpyMonitorStore(monitors: [monitor]),
            historyStore: historySpy,
            webhookDispatcher: SpyWebhookDispatcher(),
            launchAtLogin: SpyLaunchAtLogin(),
            notifications: SpyNotifications()
        )

        await vm.check(monitorID: monitor.id, allowPaused: true, trigger: .manual)

        XCTAssertEqual(historySpy.events.count, 1)
        let event = try XCTUnwrap(historySpy.events.first)
        XCTAssertEqual(event.method, "GET")
        XCTAssertEqual(event.status, "OK")
        XCTAssertEqual(event.statusCode, 200)
        XCTAssertEqual(event.durationMs, 88)
        XCTAssertEqual(event.trigger, .manual)
    }

    func testCheckWritesHistoryEventForDownResult() async throws {
        let monitor = SiteMonitor(url: URL(string: "https://a.com")!, displayName: "A", isEnabled: true, method: .head)
        let historySpy = SpyHistoryStore()
        let vm = AppViewModel(
            checker: StaticChecker(.down(reason: "HTTP 500", statusCode: 500, responseTimeMs: 55, checkedAt: Date())),
            monitorStore: SpyMonitorStore(monitors: [monitor]),
            historyStore: historySpy,
            webhookDispatcher: SpyWebhookDispatcher(),
            launchAtLogin: SpyLaunchAtLogin(),
            notifications: SpyNotifications()
        )

        await vm.check(monitorID: monitor.id, allowPaused: true, trigger: .automatic)

        XCTAssertEqual(historySpy.events.count, 1)
        let event = try XCTUnwrap(historySpy.events.first)
        XCTAssertEqual(event.status, "Down")
        XCTAssertEqual(event.statusCode, 500)
        XCTAssertEqual(event.trigger, .automatic)
    }

    func testCheckMonitorUsesManualTrigger() async throws {
        let monitor = SiteMonitor(url: URL(string: "https://a.com")!, displayName: "A", isEnabled: true, method: .get)
        let historySpy = SpyHistoryStore()
        let checker = CountingChecker(.up(statusCode: 200, responseTimeMs: 44, checkedAt: Date()))
        let vm = AppViewModel(
            checker: checker,
            monitorStore: SpyMonitorStore(monitors: [monitor]),
            historyStore: historySpy,
            webhookDispatcher: SpyWebhookDispatcher(),
            launchAtLogin: SpyLaunchAtLogin(),
            notifications: SpyNotifications()
        )

        await vm.checkMonitor(id: monitor.id)

        XCTAssertEqual(checker.calls, 1)
        XCTAssertEqual(historySpy.events.count, 1)
        XCTAssertEqual(historySpy.events.first?.trigger, .manual)
    }

    func testCheckPersistsExtractedMetadataInHistoryEvent() async throws {
        let checkedAt = Date(timeIntervalSince1970: 1_700_000_200)
        let monitor = SiteMonitor(url: URL(string: "https://a.com")!, displayName: "A", isEnabled: true, method: .get)
        let historySpy = SpyHistoryStore()
        let vm = AppViewModel(
            checker: StaticChecker(
                .up(statusCode: 200, responseTimeMs: 55, checkedAt: checkedAt),
                metadataLabel: "Version",
                metadataValue: "2.6.0"
            ),
            monitorStore: SpyMonitorStore(monitors: [monitor]),
            historyStore: historySpy,
            webhookDispatcher: SpyWebhookDispatcher(),
            launchAtLogin: SpyLaunchAtLogin(),
            notifications: SpyNotifications()
        )

        await vm.check(monitorID: monitor.id, allowPaused: true, trigger: .manual)

        let event = try XCTUnwrap(historySpy.events.first)
        XCTAssertEqual(event.metadataLabel, "Version")
        XCTAssertEqual(event.metadataValue, "2.6.0")
    }

    func testPausedSiteManualCheckStaysPausedButStillLogsRealResult() async {
        let paused = SiteMonitor(url: URL(string: "https://a.com")!, displayName: "A", isEnabled: false, method: .get)
        let historySpy = SpyHistoryStore()
        let vm = AppViewModel(
            checker: StaticChecker(.up(statusCode: 200, responseTimeMs: 44, checkedAt: Date())),
            monitorStore: SpyMonitorStore(monitors: [paused]),
            historyStore: historySpy,
            webhookDispatcher: SpyWebhookDispatcher(),
            launchAtLogin: SpyLaunchAtLogin(),
            notifications: SpyNotifications()
        )

        await vm.check(monitorID: paused.id, allowPaused: true, trigger: .manual)

        XCTAssertEqual(vm.statuses[paused.id], .paused)
        XCTAssertEqual(historySpy.events.count, 1)
        XCTAssertEqual(historySpy.events.first?.trigger, .manual)
        XCTAssertEqual(historySpy.events.first?.status, "OK")
    }

    func testManualCheckSkipsWhenOfflineAndPauseWhenOfflineIsEnabled() async {
        let monitor = SiteMonitor(url: URL(string: "https://a.com")!, displayName: "A", isEnabled: true, method: .get)
        let historySpy = SpyHistoryStore()
        let checker = CountingChecker(.up(statusCode: 200, responseTimeMs: 44, checkedAt: Date()))
        var settings = AppSettings()
        settings.pausePingWhen = .offline
        let store = SpyMonitorStore(monitors: [monitor], settings: settings)
        let vm = AppViewModel(
            checker: checker,
            monitorStore: store,
            historyStore: historySpy,
            webhookDispatcher: SpyWebhookDispatcher(),
            launchAtLogin: SpyLaunchAtLogin(),
            notifications: SpyNotifications(),
            initialNetworkReachable: false,
            monitorNetworkPath: false
        )

        await vm.check(monitorID: monitor.id, allowPaused: true, trigger: .manual)

        XCTAssertEqual(checker.calls, 0)
        XCTAssertEqual(historySpy.events.count, 0)
        XCTAssertEqual(vm.statuses[monitor.id], .unknown)
    }

    func testAutomaticCheckAllSkipsWhenOfflineAndPauseWhenOfflineIsEnabled() async {
        let monitor = SiteMonitor(url: URL(string: "https://a.com")!, displayName: "A", isEnabled: true, method: .get)
        let historySpy = SpyHistoryStore()
        let checker = CountingChecker(.up(statusCode: 200, responseTimeMs: 44, checkedAt: Date()))
        var settings = AppSettings()
        settings.pausePingWhen = .offline
        let store = SpyMonitorStore(monitors: [monitor], settings: settings)
        let vm = AppViewModel(
            checker: checker,
            monitorStore: store,
            historyStore: historySpy,
            webhookDispatcher: SpyWebhookDispatcher(),
            launchAtLogin: SpyLaunchAtLogin(),
            notifications: SpyNotifications(),
            initialNetworkReachable: false,
            monitorNetworkPath: false
        )

        await vm.checkAll(autoOnly: true)

        XCTAssertEqual(checker.calls, 0)
        XCTAssertEqual(historySpy.events.count, 0)
        XCTAssertEqual(vm.statuses[monitor.id], .unknown)
    }

    func testAutomaticSingleCheckSkipsWhenOfflineAndPauseWhenOfflineIsEnabled() async {
        let monitor = SiteMonitor(url: URL(string: "https://a.com")!, displayName: "A", isEnabled: true, method: .get)
        let historySpy = SpyHistoryStore()
        let checker = CountingChecker(.up(statusCode: 200, responseTimeMs: 44, checkedAt: Date()))
        var settings = AppSettings()
        settings.pausePingWhen = .offline
        let store = SpyMonitorStore(monitors: [monitor], settings: settings)
        let vm = AppViewModel(
            checker: checker,
            monitorStore: store,
            historyStore: historySpy,
            webhookDispatcher: SpyWebhookDispatcher(),
            launchAtLogin: SpyLaunchAtLogin(),
            notifications: SpyNotifications(),
            initialNetworkReachable: false,
            monitorNetworkPath: false
        )
        let previousCheckedAt = Date(timeIntervalSince1970: 1_700_000_100)
        vm.statuses[monitor.id] = .up(statusCode: 200, responseTimeMs: 10, checkedAt: previousCheckedAt)

        await vm.check(monitorID: monitor.id, allowPaused: true, trigger: .automatic)

        XCTAssertEqual(checker.calls, 0)
        XCTAssertEqual(historySpy.events.count, 0)
        XCTAssertEqual(vm.statuses[monitor.id], .up(statusCode: 200, responseTimeMs: 10, checkedAt: previousCheckedAt))
    }

    func testChecksStillRunOfflineWhenPauseWhenOfflineIsNever() async {
        let monitor = SiteMonitor(url: URL(string: "https://a.com")!, displayName: "A", isEnabled: true, method: .get)
        let historySpy = SpyHistoryStore()
        let checkedAt = Date()
        let checker = CountingChecker(.up(statusCode: 200, responseTimeMs: 44, checkedAt: checkedAt))
        var settings = AppSettings()
        settings.pausePingWhen = .never
        let store = SpyMonitorStore(monitors: [monitor], settings: settings)
        let vm = AppViewModel(
            checker: checker,
            monitorStore: store,
            historyStore: historySpy,
            webhookDispatcher: SpyWebhookDispatcher(),
            launchAtLogin: SpyLaunchAtLogin(),
            notifications: SpyNotifications(),
            initialNetworkReachable: false,
            monitorNetworkPath: false
        )

        await vm.check(monitorID: monitor.id, allowPaused: true, trigger: .manual)

        XCTAssertEqual(checker.calls, 1)
        XCTAssertEqual(historySpy.events.count, 1)
        XCTAssertEqual(vm.statuses[monitor.id], .up(statusCode: 200, responseTimeMs: 44, checkedAt: checkedAt))
    }

    func testWebhookTriggeredOnUpToDownTransition() async {
        let monitor = SiteMonitor(url: URL(string: "https://a.com")!, displayName: "A", isEnabled: true, method: .get)
        let webhookSpy = SpyWebhookDispatcher()
        let vm = AppViewModel(
            checker: StaticChecker(.down(reason: "HTTP 500", statusCode: 500, responseTimeMs: 99, checkedAt: Date())),
            monitorStore: SpyMonitorStore(monitors: [monitor]),
            historyStore: SpyHistoryStore(),
            webhookDispatcher: webhookSpy,
            launchAtLogin: SpyLaunchAtLogin(),
            notifications: SpyNotifications()
        )
        vm.settings.webhookConfigs = [
            WebhookConfig(
                name: "Test",
                isEnabled: true,
                url: "https://example.com/hook",
                sendOn: .alerting,
                scope: .allSites
            )
        ]
        vm.settings.webhookEnabled = true
        vm.statuses[monitor.id] = .up(statusCode: 200, responseTimeMs: 10, checkedAt: Date())

        await vm.check(monitorID: monitor.id, allowPaused: true, trigger: .automatic)

        XCTAssertEqual(webhookSpy.events.count, 1)
        XCTAssertEqual(webhookSpy.events.first?.status, "down")
    }

    func testWebhookRecoveryTriggeredWhenConfigured() async {
        let monitor = SiteMonitor(url: URL(string: "https://a.com")!, displayName: "A", isEnabled: true, method: .get)
        let webhookSpy = SpyWebhookDispatcher()
        let checker = SequenceChecker([
            .down(reason: "HTTP 500", statusCode: 500, responseTimeMs: 30, checkedAt: Date()),
            .up(statusCode: 200, responseTimeMs: 22, checkedAt: Date())
        ])
        let vm = AppViewModel(
            checker: checker,
            monitorStore: SpyMonitorStore(monitors: [monitor]),
            historyStore: SpyHistoryStore(),
            webhookDispatcher: webhookSpy,
            launchAtLogin: SpyLaunchAtLogin(),
            notifications: SpyNotifications()
        )
        vm.settings.webhookConfigs = [
            WebhookConfig(
                name: "Test",
                isEnabled: true,
                url: "https://example.com/hook",
                sendOn: .alertingAndRecovery,
                scope: .allSites
            )
        ]

        // First check transitions into alerting state and dispatches a down webhook.
        await vm.check(monitorID: monitor.id, allowPaused: true, trigger: .automatic)

        // Second check recovers and dispatches an up webhook.
        await vm.check(monitorID: monitor.id, allowPaused: true, trigger: .automatic)

        XCTAssertEqual(webhookSpy.events.count, 2)
        XCTAssertEqual(webhookSpy.events.map(\.status), ["down", "up"])
    }

    func testWebhookNotTriggeredWhenScopeIsSelectedSitesAndMonitorNotIncluded() async {
        let monitor = SiteMonitor(url: URL(string: "https://a.com")!, displayName: "A", isEnabled: true, method: .get)
        let webhookSpy = SpyWebhookDispatcher()
        let vm = AppViewModel(
            checker: StaticChecker(.down(reason: "HTTP 500", statusCode: 500, responseTimeMs: 99, checkedAt: Date())),
            monitorStore: SpyMonitorStore(monitors: [monitor]),
            historyStore: SpyHistoryStore(),
            webhookDispatcher: webhookSpy,
            launchAtLogin: SpyLaunchAtLogin(),
            notifications: SpyNotifications()
        )
        vm.settings.webhookEnabled = true
        vm.settings.webhookConfigs = [
            WebhookConfig(
                name: "Selected only",
                isEnabled: true,
                url: "https://example.com/hook",
                sendOn: .alerting,
                scope: .selectedSites,
                monitorIDs: [UUID()]
            )
        ]
        vm.statuses[monitor.id] = .up(statusCode: 200, responseTimeMs: 10, checkedAt: Date())

        await vm.check(monitorID: monitor.id, allowPaused: true, trigger: .automatic)

        XCTAssertEqual(webhookSpy.events.count, 0)
    }

    func testWebhookDoesNotSendRecoveryWhenSendOnAlertingOnly() async {
        let monitor = SiteMonitor(url: URL(string: "https://a.com")!, displayName: "A", isEnabled: true, method: .get)
        let webhookSpy = SpyWebhookDispatcher()
        let checker = SequenceChecker([
            .down(reason: "HTTP 500", statusCode: 500, responseTimeMs: 30, checkedAt: Date()),
            .up(statusCode: 200, responseTimeMs: 22, checkedAt: Date())
        ])
        let vm = AppViewModel(
            checker: checker,
            monitorStore: SpyMonitorStore(monitors: [monitor]),
            historyStore: SpyHistoryStore(),
            webhookDispatcher: webhookSpy,
            launchAtLogin: SpyLaunchAtLogin(),
            notifications: SpyNotifications()
        )
        vm.settings.webhookEnabled = true
        vm.settings.webhookConfigs = [
            WebhookConfig(
                name: "Alerting only",
                isEnabled: true,
                url: "https://example.com/hook",
                sendOn: .alerting,
                scope: .allSites
            )
        ]

        await vm.check(monitorID: monitor.id, allowPaused: true, trigger: .automatic)
        await vm.check(monitorID: monitor.id, allowPaused: true, trigger: .automatic)

        XCTAssertEqual(webhookSpy.events.count, 1)
        XCTAssertEqual(webhookSpy.events.first?.status, "down")
    }

    func testOrderedTimelinesFollowMonitorOrder() {
        let monitorA = SiteMonitor(url: URL(string: "https://a.com")!, displayName: "Alpha")
        let monitorB = SiteMonitor(url: URL(string: "https://b.com")!, displayName: "Beta")
        let timelines = [
            HistoryViewModel.SiteUptimeTimeline(siteName: monitorA.nameOrHost, uptimePercentage: 100, blocks: []),
            HistoryViewModel.SiteUptimeTimeline(siteName: monitorB.nameOrHost, uptimePercentage: 50, blocks: [])
        ]

        let ordered = HistoryReportsView.orderedTimelines(timelines, using: [monitorB, monitorA])

        XCTAssertEqual(ordered.map(\.siteName), [monitorB.nameOrHost, monitorA.nameOrHost])
    }

    func testWebhookDispatcherReceivesStatusCodeAndResponseMsForDownTransition() async {
        let monitor = SiteMonitor(url: URL(string: "https://a.com")!, displayName: "A", isEnabled: true, method: .get)
        let webhookSpy = SpyWebhookDispatcher()
        let vm = AppViewModel(
            checker: StaticChecker(.down(reason: "HTTP 503", statusCode: 503, responseTimeMs: 87, checkedAt: Date())),
            monitorStore: SpyMonitorStore(monitors: [monitor]),
            historyStore: SpyHistoryStore(),
            webhookDispatcher: webhookSpy,
            launchAtLogin: SpyLaunchAtLogin(),
            notifications: SpyNotifications()
        )
        vm.settings.webhookConfigs = [
            WebhookConfig(
                name: "Test",
                isEnabled: true,
                url: "https://example.com/hook",
                sendOn: .alerting,
                scope: .allSites
            )
        ]
        vm.statuses[monitor.id] = .up(statusCode: 200, responseTimeMs: 10, checkedAt: Date())

        await vm.check(monitorID: monitor.id, allowPaused: true, trigger: .automatic)

        XCTAssertEqual(webhookSpy.events.count, 1)
        XCTAssertEqual(webhookSpy.events.first?.status, "down")
        XCTAssertEqual(webhookSpy.events.first?.statusCode, 503)
        XCTAssertEqual(webhookSpy.events.first?.responseMs, 87)
    }

    func testWebhookDispatcherReceivesStatusCodeAndResponseMsForRecoveryTransition() async {
        let monitor = SiteMonitor(url: URL(string: "https://a.com")!, displayName: "A", isEnabled: true, method: .get)
        let webhookSpy = SpyWebhookDispatcher()
        let checker = SequenceChecker([
            .down(reason: "HTTP 500", statusCode: 500, responseTimeMs: 30, checkedAt: Date()),
            .up(statusCode: 200, responseTimeMs: 22, checkedAt: Date())
        ])
        let vm = AppViewModel(
            checker: checker,
            monitorStore: SpyMonitorStore(monitors: [monitor]),
            historyStore: SpyHistoryStore(),
            webhookDispatcher: webhookSpy,
            launchAtLogin: SpyLaunchAtLogin(),
            notifications: SpyNotifications()
        )
        vm.settings.webhookConfigs = [
            WebhookConfig(
                name: "Test",
                isEnabled: true,
                url: "https://example.com/hook",
                sendOn: .alertingAndRecovery,
                scope: .allSites
            )
        ]

        await vm.check(monitorID: monitor.id, allowPaused: true, trigger: .automatic)
        await vm.check(monitorID: monitor.id, allowPaused: true, trigger: .automatic)

        XCTAssertEqual(webhookSpy.events.count, 2)
        XCTAssertEqual(webhookSpy.events.map(\.status), ["down", "up"])
        XCTAssertEqual(webhookSpy.events.last?.statusCode, 200)
        XCTAssertEqual(webhookSpy.events.last?.responseMs, 22)
    }
}

private final class SpyMonitorStore: MonitorStoreProtocol {
    private(set) var monitors: [SiteMonitor]
    private(set) var settings: AppSettings

    private(set) var savedMonitorsCalls = 0
    private(set) var savedSettingsCalls = 0
    private(set) var lastSavedSettings: AppSettings?

    init(monitors: [SiteMonitor], settings: AppSettings = AppSettings()) {
        self.monitors = monitors
        self.settings = settings
    }

    func loadMonitors() -> [SiteMonitor] { monitors }

    func saveMonitors(_ monitors: [SiteMonitor]) {
        savedMonitorsCalls += 1
        self.monitors = monitors
    }

    func loadSettings() -> AppSettings { settings }

    func saveSettings(_ settings: AppSettings) {
        savedSettingsCalls += 1
        self.settings = settings
        self.lastSavedSettings = settings
    }
}

private final class SpyHistoryStore: HistoryStoreProtocol {
    private(set) var events: [HistoryEvent] = []

    func loadEvents() -> [HistoryEvent] { events }

    func append(_ event: HistoryEvent, retentionPolicy: HistoryRetentionPolicy, maxEvents: Int) {
        events.append(event)
    }

    func merge(_ events: [HistoryEvent], retentionPolicy: HistoryRetentionPolicy, maxEvents: Int) {
        self.events.append(contentsOf: events)
    }

    func replaceAll(with events: [HistoryEvent]) {
        self.events = events
    }

    func clear() {
        events = []
    }

    func delete(eventID: UUID) {
        events.removeAll { $0.id == eventID }
    }
}

private final class SpyLaunchAtLogin: LaunchAtLoginControlling {
    private(set) var lastValue: Bool?

    func setEnabled(_ enabled: Bool) {
        lastValue = enabled
    }
}

private struct SpyNotifications: NotificationDispatching {
    func send(title: String, body: String) {}
}

private final class SpyWebhookDispatcher: WebhookDispatching {
    private(set) var events: [WebhookTransitionEvent] = []
    func sendTransition(event: WebhookTransitionEvent, config: WebhookConfig) {
        events.append(event)
    }
}

private struct StaticChecker: SiteChecking {
    let status: SiteStatus
    let metadataLabel: String?
    let metadataValue: String?

    init(_ status: SiteStatus, metadataLabel: String? = nil, metadataValue: String? = nil) {
        self.status = status
        self.metadataLabel = metadataLabel
        self.metadataValue = metadataValue
    }

    func check(_ monitor: SiteMonitor) async -> SiteCheckResult {
        SiteCheckResult(
            status: status,
            methodUsed: monitor.method,
            metadataLabel: metadataLabel,
            metadataValue: metadataValue
        )
    }
}

private final class SequenceChecker: SiteChecking {
    private var statuses: [SiteStatus]

    init(_ statuses: [SiteStatus]) {
        self.statuses = statuses
    }

    func check(_ monitor: SiteMonitor) async -> SiteCheckResult {
        let next = statuses.isEmpty
            ? .up(statusCode: 200, responseTimeMs: 1, checkedAt: Date())
            : statuses.removeFirst()
        return SiteCheckResult(status: next, methodUsed: monitor.method)
    }
}

private final class CountingChecker: SiteChecking {
    private(set) var calls = 0
    private let status: SiteStatus

    init(_ status: SiteStatus) {
        self.status = status
    }

    func check(_ monitor: SiteMonitor) async -> SiteCheckResult {
        calls += 1
        return SiteCheckResult(status: status, methodUsed: monitor.method)
    }
}
