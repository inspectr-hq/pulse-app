# Pulse Mac App

![Inspectr Pulse Logo](./app/Sources/Pulse/Resources/Assets.xcassets/AppIcon.appiconset/pulse-128.png)

Pulse is a lightweight macOS menu bar uptime checker.

It gives you a fast, always-available way to monitor APIs, MCP servers, websites, and health endpoints from your Mac menu bar.

![Dashboard](./content/inspectr-pulse-dashboard.png)

![macOS](https://img.shields.io/badge/platform-macOS-lightgrey)
![Latest Release](https://img.shields.io/github/v/release/inspectr-hq/pulse-app?label=Latest%20Release)
![Total Downloads](https://img.shields.io/github/downloads/inspectr-hq/pulse-app/total?label=Total%20Downloads)

## Pulse Features

- Native macOS menu bar app
- Multi-site monitoring with per-site method/threshold/keyword
- Automatic checks on a fixed interval, plus manual checks from the menu bar and site manager
- Per-site timed pauses with automatic resumption, or indefinite paused
- Dashboard views for uptime status and performance trends
- History log for uptime and response-time data
- Track values from responses (`JSON path`, `HTTP header`, `regex`)
- Local notifications for alerts and recovery events
- Webhooks for alert and recovery events, with multiple rules and per-site filters

## Screenshots

| Menu Bar                                          | Site Manager                                               | Dashboard                                            | History Logs                                               | Settings                                           |
| ------------------------------------------------- | ---------------------------------------------------------- | ---------------------------------------------------- | ---------------------------------------------------------- | -------------------------------------------------- |
| ![Menu Bar](./content/inspectr-pulse-menubar.png) | ![Site Manager](./content/inspectr-pulse-site-manager.png) | ![Dashboard](./content/inspectr-pulse-dashboard.png) | ![History Logs](./content/inspectr-pulse-history-logs.png) | ![Settings](./content/inspectr-pulse-settings.png) |

## Why Monitoring Matters

Small outages, DNS/TLS issues, or degraded response times are easy to miss until users report them.

Pulse helps you:

- catch regressions quickly after deploys
- verify service health during local development
- see response-time trends
- keep lightweight incident context in a local history log

## Get Started

### 1. Install Pulse

Choose one of these installation paths:

#### Option A: Homebrew

```bash
brew tap inspectr-hq/inspectr
brew install --cask inspectr-hq/inspectr/pulse
```



#### Option B: DMG

1. Open the [GitHub Releases](https://github.com/inspectr-hq/pulse-app/releases) page.
2. Download the latest `Pulse-<version>.dmg`.
3. Open the DMG and drag `Pulse.app` into your `Applications` folder.

#### Option C: ZIP

1. Open the [GitHub Releases](https://github.com/inspectr-hq/pulse-app/releases) page.
2. Download the latest `Pulse-<version>.zip`.
3. Extract it and move `Pulse.app` to your `Applications` folder.

### 2. First Launch on macOS

Pulse is an open-source project and release builds are distributed unsigned.
On first launch, macOS may show:

- `"Pulse" cannot be opened because Apple cannot check it for malicious software.`
- `"Pulse" is damaged and can't be opened. You should move it to the Bin.`

To run it anyway:

1. Open `Pulse.app` from `Applications`.
2. If macOS blocks it, right-click `Pulse.app` and choose `Open`.
3. Click `Open` again in the warning dialog.

If Finder still blocks it, use:

- `System Settings -> Privacy & Security` and click `Open Anyway` for Pulse.

Alternative Terminal path:

```bash
xattr -dr com.apple.quarantine /Applications/Pulse.app
open /Applications/Pulse.app
```

If needed, remove all extended attributes and try again:

```bash
xattr -cr /Applications/Pulse.app
open /Applications/Pulse.app
```

### 3. Add Your First Site

1. Launch Pulse.
2. Open `Site Manager` from the menu bar.
3. Add a site and run a manual check.

### 4. Pause a Site

1. Set **Settings → General → Pause Duration** in minutes or days. The default is 30 minutes.
2. Click the pause button beside a site in the menu bar dropdown or choose **Pause** in Site Manager.
3. Pulse displays the resume date and time in the dropdown and automatically resumes monitoring when the pause expires.

Click the play button to resume early. Sites disabled with the **Active** checkbox in Site Manager stay disabled until you enable them again. If **Hide paused sites in menu bar** is enabled, use Site Manager to access those sites.

To keep a site monitored while hiding it from the dropdown, open **Site Manager → Edit** and turn off **Show in menu bar dropdown**. The site remains available in Site Manager and continues its normal checks.

## Setting Options

This section documents each setting and whether it currently has active runtime behavior.

### General

- `Start at login`

     - Behavior: Calls `SMAppService.mainApp.register()` / `unregister()` when settings are saved.

- `Show alert badge`

     - Behavior: Shows a Dock badge count for enabled monitors that are down, or up but slower than `Default Threshold`.

- `Ping Interval (seconds)`

     - Behavior: Reschedules periodic automatic checks using `MonitorScheduler`.

- `Auto Checks`

     - Behavior: `Pause when offline` skips automatic scheduler checks while macOS reports no active internet path. Manual checks always run.

- `Pause Duration`

     - Behavior: Sets the duration for new per-site pauses in minutes or days. The selected duration is saved automatically. Switching units keeps the numeric value, subject to the available range.

- `Delay Checks (seconds between sites)`

     - Behavior: Adds delay between each monitor check in batch runs (`checkAll`) to reduce burst traffic and rate-limit pressure.

- `Failures to Alert (consecutive)`

     - Behavior: Alerting is gated until the same monitor fails N consecutive checks. Recovery can alert once the monitor returns up.

- `Default Threshold (ms)`

     - Behavior: Used as the initial threshold value for newly added monitors.

- `Default Method`

     - Behavior: Used as the initial HTTP method for newly added monitors.

### Menu Bar

- `Menu Items: Max N`

     - Behavior: Limits number of monitor rows rendered in dropdown (`prefix(maxItems)`).

- `Menu Icon: Show status color`

     - Behavior: If disabled, menu bar icon is rendered monochrome.

- `Colorize Icon` (`Always`, `Only failing`, `Never`)

     - Behavior:
          - `Always`: icon reflects current overall status color.
          - `Only failing`: icon is colored only for `down` state.
          - `Never`: icon is monochrome.

- `Show method`

     - Behavior: Shows/hides HTTP method in each dropdown row.

- `Show response time`

     - Behavior: Shows/hides response-time line in dropdown rows.

- `Show last checked`

     - Behavior: Shows/hides last checked time line in dropdown rows.

- `Show status code`

     - Behavior: Shows/hides HTTP status code in dropdown rows.

- `Status Colors` (`Up`, `Slow`, `Failure`, `Offline`)

     - Behavior: Applied to status dots in menu/site manager/history and to menu bar icon coloring when icon color mode allows it.

### Webhooks

- `Enable Webhooks`

     - Behavior: Enables webhook engine for alerting/recovery transitions (also gated by `Failures to Alert`).

- `Webhook Rules (multiple)`

     - Behavior: Configure multiple webhook endpoints, each with its own method/payload/retry policy.

- `Site Filter`

     - Behavior: Each webhook rule can target `All sites` or only selected monitors.

- `Send On` (`Alerting`, `Alerting and Recovery`)

     - Behavior:
          - `Alerting`: sends on `up -> down`
          - `Alerting and Recovery`: also sends on `down -> up`

- `Webhook URL`

     - Behavior: Required destination URL; empty/invalid URL disables send.

- `Method` (`POST`, `GET`)

     - Behavior: Sets webhook request method.

- `Payload`

     - Behavior: Template placeholders are replaced before send.

- `Retries`

     - Behavior: Retries failed webhook requests with exponential backoff.

- `Initial Backoff`

     - Behavior: Base delay in seconds used for retry backoff.

- Supported payload placeholders:

     - `$MESSAGE`, `$MONITOR`, `$STATUS`, `$URL`, `$TRIGGER`, `$STATUS_CODE`, `$RESPONSE_MS`, `$TIMESTAMP`

### History

- `History retention` (`1h`, `1d`, `1m`, `3m`, `Unlimited`)

     - Behavior: Applies rolling time-window pruning when new history events are appended.
     - Default: `1m`

- `Tracked Value`

     - Behavior: When configured per site, Pulse can extract one tracked response value and persist it in history.
     - Supported extraction modes:
          - `JSON path` (example: `$.version`)
          - `HTTP header` (example: `X-Version`)
          - `Regex` (example: `version=(.*)`)

- `CSV export`

     - Behavior: Export all history data as CSV file

- `Full Backup` (Settings)

     - Behavior: Export or restore monitors, settings, and complete history as a versioned JSON file.
     - Restore behavior: History is merged and deduplicated by event ID; configuration can be replaced or merged after confirmation.

- `History storage`

     - Behavior: History is stored in SQLite at `~/Library/Application Support/Pulse/history.sqlite`.
     - Migration: Existing `history.json` data is migrated automatically on first launch and retained as a timestamped migration backup.
     - External access: The database can be opened with SQLite-compatible tools while Pulse is closed. The `events` table stores one row per check and is indexed by timestamp, monitor ID, monitor name, and status.

## Runtime Rules (Current)

- `HEAD` checks fall back to `GET` when `405` or `501` is returned.
- Up status code range: `200...399`.
- Down status code range: `400...599` (and network/TLS/DNS/timeouts).
- Automatic scheduler checks only enabled monitors.
- Automatic scheduler checks can be paused when offline if `Auto Checks` is set to `Pause when offline`.
- Temporarily paused and disabled monitors are skipped by automatic checks. A timed pause resumes automatically at its saved deadline, including after relaunch if the deadline has passed.
- Manual checks can check paused monitors; UI status remains `Paused`, but real result is stored in history as a `manual` event.
- Batch checks can be delayed between sites using `Delay Checks`.
- Alert transitions are threshold-gated by `Failures to Alert`.
- Tracked-value extraction never changes site status by itself. Extraction failure does not fail monitor.
- Overall status logic:
     - `down` if any enabled monitor is down
     - `checking` if any enabled monitor is checking and none are down
     - `up` if at least one enabled monitor is up and none are down/checking
     - `unknown` if enabled monitors exist and none has a completed check yet
     - `neutral` if no enabled monitors

## Build & Test

From repository root:

```bash
cd app
swift build
swift test
```

## Relationship to Inspectr

Pulse is a focused local utility in the Inspectr ecosystem. It complements broader tooling from [inspectr.dev](https://inspectr.dev/) with quick desktop monitoring during development and operations.
