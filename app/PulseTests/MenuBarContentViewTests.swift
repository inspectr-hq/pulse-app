import XCTest
@testable import Pulse

final class MenuBarContentViewTests: XCTestCase {
    func testHiddenSitesStayOutOfDropdownRegardlessOfPauseSetting() throws {
        let visible = SiteMonitor(url: URL(string: "https://a.com")!)
        var hidden = SiteMonitor(url: URL(string: "https://b.com")!, showInMenuBar: false)
        hidden.pausedUntil = Date().addingTimeInterval(600)
        for hidePaused in [false, true] {
            let result = MenuBarContentView.visibleMonitors(
                monitors: [visible, hidden], hidePausedSitesInMenuBar: hidePaused
            )
            XCTAssertEqual(result.map(\.id), [visible.id])
        }
        XCTAssertTrue(hidden.isEnabled)

        let data = try JSONEncoder().encode(hidden)
        let restored = try JSONDecoder().decode(SiteMonitor.self, from: data)
        XCTAssertFalse(restored.showInMenuBar)

        var legacy = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        legacy.removeValue(forKey: "showInMenuBar")
        let legacyData = try JSONSerialization.data(withJSONObject: legacy)
        XCTAssertTrue(try JSONDecoder().decode(SiteMonitor.self, from: legacyData).showInMenuBar)
    }

    func testVisibleMonitorsKeepsPausedSitesWhenSettingIsOff() {
        let active = SiteMonitor(url: URL(string: "https://a.com")!, displayName: "Active", isEnabled: true)
        let paused = SiteMonitor(url: URL(string: "https://b.com")!, displayName: "Paused", isEnabled: false)

        let visible = MenuBarContentView.visibleMonitors(
            monitors: [active, paused],
            hidePausedSitesInMenuBar: false
        )

        XCTAssertEqual(visible.map(\.displayName), ["Active", "Paused"])
    }

    func testVisibleMonitorsHidesPausedSitesWhenSettingIsOn() {
        let active = SiteMonitor(url: URL(string: "https://a.com")!, displayName: "Active", isEnabled: true)
        let paused = SiteMonitor(url: URL(string: "https://b.com")!, displayName: "Paused", isEnabled: false)

        let visible = MenuBarContentView.visibleMonitors(
            monitors: [active, paused],
            hidePausedSitesInMenuBar: true
        )

        XCTAssertEqual(visible.map(\.displayName), ["Active"])
    }

    func testAccessoryActionUsesBrowserForGetMonitors() {
        let monitor = SiteMonitor(url: URL(string: "https://example.com")!, displayName: "Example", method: .get)

        let actions = MenuBarContentView.accessoryActions(for: monitor)

        XCTAssertEqual(actions, [.openDashboard, .openURL])
    }

    func testAccessoryActionUsesCurlForPostMonitors() {
        let monitor = SiteMonitor(url: URL(string: "https://example.com/webhook")!, displayName: "Webhook", method: .post)

        let actions = MenuBarContentView.accessoryActions(for: monitor)

        XCTAssertEqual(actions, [.openDashboard, .copyCurl])
    }

    func testAccessoryActionUsesCurlForHeadMonitors() {
        let monitor = SiteMonitor(url: URL(string: "https://example.com/health")!, displayName: "Health", method: .head)

        let actions = MenuBarContentView.accessoryActions(for: monitor)

        XCTAssertEqual(actions, [.openDashboard, .copyCurl])
    }

    func testCurlCommandIncludesMethodHeadersBodyAndURL() {
        let monitor = SiteMonitor(
            url: URL(string: "https://example.com/webhook")!,
            displayName: "Webhook",
            method: .post,
            body: #"{"hello":"world"}"#,
            headers: [
                HeaderEntry(name: "Content-Type", value: "application/json"),
                HeaderEntry(name: "", value: "ignored")
            ]
        )

        let command = MenuBarContentView.curlCommand(for: monitor)

        XCTAssertTrue(command.contains("curl"))
        XCTAssertTrue(command.contains("-X POST"))
        XCTAssertTrue(command.contains("-H \"Content-Type: application/json\""))
        XCTAssertTrue(command.contains("--data-raw \"{\\\"hello\\\":\\\"world\\\"}\""))
        XCTAssertTrue(command.contains("\"https://example.com/webhook\""))
        XCTAssertFalse(command.contains("ignored"))
    }

    func testCurlCommandUsesIForHeadMonitors() {
        let monitor = SiteMonitor(
            url: URL(string: "https://example.com/health")!,
            displayName: "Health",
            method: .head
        )

        let command = MenuBarContentView.curlCommand(for: monitor)

        XCTAssertTrue(command.contains("curl"))
        XCTAssertTrue(command.contains("-I"))
        XCTAssertFalse(command.contains("-X HEAD"))
        XCTAssertTrue(command.contains("\"https://example.com/health\""))
    }
}
