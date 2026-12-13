# simappro2-doctor

Unofficial, modular patcher for **SimAppPro 2** (WINCTRL / WinWing) to fix known bugs and performance issues without modifying files blindly.

> **Disclaimer**: Unofficial community tool. Every patch checks the target file structure before touching anything, creates a SHA-256 backup of the original file, and writes atomically. Re-run after SimAppPro 2 updates.

---

## Issue & Patch Tracker

| ID | Issue | Target | Patch File | Fixed by WINCTRL? |
| :--- | :--- | :--- | :--- | :--- |
| `simlogic-cpu-spin` | **High CPU usage in idle**: `WWTEx_simLogic` uses `NanoTimer` (`setImmediate` + `hrtime` busy-wait loop) every 5 ms, saturating one CPU core. Replaced with `setTimeout(..., 5)`. | `WWTEx_simLogic\dist\index.js` | [`01-simlogic-cpu-spin.ps1`](patches/01-simlogic-cpu-spin.ps1) | ❌ No (`v0.1.140` – `v0.1.190`) |
| `wwtem-heap-limit` | **Oversized V8 heap per plugin**: `WWTEm` spawns each plugin with `--max-old-space-size=1024` (1 GB). Lowered to `256` MB. | `app.asar` (`WWTEm`) | [`02-wwtem-heap-limit.ps1`](patches/02-wwtem-heap-limit.ps1) | ❌ No (`v0.1.190`) |
| `wwtem-compact-json-log` | **Pretty-printed JSON logging**: `WWTEm` logger serializes every console object with `JSON.stringify(x, null, 2)`. Switched to compact `JSON.stringify(x)`. | `app.asar` (`WWTEm`) | [`03-wwtem-compact-json-log.ps1`](patches/03-wwtem-compact-json-log.ps1) | ❌ No (`v0.1.190`) |
| `main-background-throttling` | **No background throttling**: `main.js` sets `backgroundThrottling: false`. Switched to `true` (disable/skip if you use external display windows). | `app.asar` (`dist/app/main.js`) | [`04-main-background-throttling.ps1`](patches/04-main-background-throttling.ps1) | ❌ No (`v0.1.190`) |
| `wwtpeer-heartbeat-interval` | **Frequent ZeroMQ heartbeats**: `WWTPeer` defaults `heartbeatInterval` to `5s`. Raised to `15s` (auto-scales `serverLossThreshold`). | `app.asar` (`WWTPeer`) | [`05-wwtpeer-heartbeat-interval.ps1`](patches/05-wwtpeer-heartbeat-interval.ps1) | ❌ No (`v0.1.190`) |
| `wwtrpc-broadcast-hoist` | **Redundant broadcast serialization**: `WWTRpc.send()` calls `this.nestDealParams(t)` inside the `for` loop, re-cloning the payload for every peer. Hoisted before the loop. | `app.asar` (`WWTRpc`) | [`06-wwtrpc-broadcast-hoist.ps1`](patches/06-wwtrpc-broadcast-hoist.ps1) | ❌ No (`v0.1.190`) |
| `logger-rotation-throttle` | **Synchronous log rotation check**: `rotateFileIfNeed()` runs `path.dirname/join` and date formatting on every log line. Throttled to check at most once every `5s`. | `app.asar` (`WWTEm`) | [`07-logger-rotation-throttle.ps1`](patches/07-logger-rotation-throttle.ps1) | ❌ No (`v0.1.190`) |
| `main-locale-poll-interval` | **3s locale IPC polling**: `main.js` polls UI locale every `3s` (`setInterval(o, 3e3)`). Raised to `30s`. | `app.asar` (`dist/app/main.js`) | [`08-main-locale-poll-interval.ps1`](patches/08-main-locale-poll-interval.ps1) | ❌ No (`v0.1.190`) |
| *(architectural)* | **Multi-process architecture (14–18 processes)**: Each plugin runs in a separate `child_process.fork` Node.js runtime. | `WWTEm` / `version.json` | *Not patchable (requires upstream refactor)* | ❌ No (`v0.1.190`) |
| *(native/WSH)* | **VBScript registry polling (`cscript.exe`)**: `WWTEx_device` bundles `regedit` (`dist\regedit`) spawning WSH processes for registry queries. | `WWTEx_device\dist\regedit` | *Not patchable (requires native Win32 API)* | ❌ No (`v0.1.190`) |

---

## Usage

1. **Exit SimAppPro 2** completely from the system tray icon (right-click -> Exit).
2. Double-click **`SimAppPro2 Doctor.cmd`** and choose **Apply** (or **Check** first).
3. Start SimAppPro 2 again.

### CLI Usage (PowerShell)

```powershell
# List all patches and upstream fix status
.\doctor.ps1 -Action list

# Check current state of all patches (read-only)
.\doctor.ps1 -Action check

# Apply all applicable patches (creates backups in ./backup/<patch-id>/)
.\doctor.ps1 -Action apply

# Apply or restore a single patch by ID
.\doctor.ps1 -Action apply -Patch simlogic-cpu-spin
.\doctor.ps1 -Action restore -Patch simlogic-cpu-spin

# Restore latest backups for all patches
.\doctor.ps1 -Action restore
```

---

## Repository Structure

```text
simappro2-doctor/
├── doctor.ps1                 # Modular orchestrator (discovery, backup, atomic write, restore, logging)
├── SimAppPro2 Doctor.cmd      # Interactive Windows launcher
├── patches/                   # Individual self-contained patch modules
│   └── 01-simlogic-cpu-spin.ps1
├── backup/                    # Auto-created local backups & doctor.log (git-ignored)
└── README.md                  # Issue tracker & documentation
```

---

## Adding a New Patch

Create a new numbered `.ps1` file in `patches/` (e.g. `02-my-fix.ps1`) that returns a `[pscustomobject]` with:

- `Id` *(string)*: unique kebab-case identifier (used for `-Patch` and `backup/<Id>/`).
- `Name` *(string)*: human-readable title.
- `Description` *(string)*: short explanation of the bug and fix.
- `FixedUpstream` *(string)*: whether WINCTRL fixed it in an official release.
- `TargetPath` *(string)*: full path to the file to patch.
- `GetState` *(scriptblock)*: receives `$Text`, returns `@{ State = 'patched' | 'applicable' | 'unsupported'; Detail = '...' }`.
- `Apply` *(scriptblock)*: receives `$Text`, returns the patched file content.

`doctor.ps1` automatically handles target existence checks, SHA-256 hashing, backups, atomic file replacement, restore, and logging.
