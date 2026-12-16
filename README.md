# 🩺 SimAppPro2 Doctor

**Make SimAppPro 2 faster, quieter, and lighter on your PC — in one click.**

SimAppPro2 Doctor is a safe, modular fix utility for **SimAppPro 2** (WINCTRL / WinWing) that resolves high idle CPU usage, excessive logging overhead, and unnecessary background activity.

- 🛡️ **Safe by design**: verifies every file before touching it — if an update changes something unexpected, it skips safely without breaking anything.
- 💾 **Automatic backups**: saves a copy of your original files before applying any fix. You can undo everything in one click.
- 🔄 **Update-friendly**: just run it again after a SimAppPro 2 update.

---

## 🚀 Quick Start (No Technical Knowledge Needed)

1. **Close SimAppPro 2 completely**  
   Right-click the SimAppPro icon in your Windows system tray (near the clock) and click **Exit**.
2. **Download**  
   Download **`SimAppPro2-Doctor.exe`** directly from the **Releases** page (standalone — no extraction needed), or download the `.zip` if you want to inspect/customize the scripts.
3. **Run the Doctor**  
   Double-click **`SimAppPro2-Doctor.exe`** and press **`2`** (**Apply all applicable patches**).
4. **Start SimAppPro 2**  
   Open SimAppPro 2 normally — you're done!

---

## 📋 Issue & Patch Tracker

| Status | ID | What it fixes | Patch | Fixed by WINCTRL? |
| :--- | :--- | :--- | :--- | :--- |
| ✅ Patchable | `simlogic-cpu-spin` | **High idle CPU usage**: `WWTEx_simLogic` busy-waits every 5 ms using `NanoTimer`, saturating a CPU core. Replaced with standard `setTimeout`. | [`01-simlogic-cpu-spin.ps1`](patches/01-simlogic-cpu-spin.ps1) | ❌ No (`v0.1.210`) |
| ✅ Patchable | `wwtem-heap-limit` | **Oversized memory limit**: lowers per-plugin V8 heap limit from `1024 MB` to `128 MB` so unused memory is reclaimed sooner. | [`02-wwtem-heap-limit.ps1`](patches/02-wwtem-heap-limit.ps1) | ❌ No (`v0.1.210`) |
| ✅ Patchable | `wwtem-compact-json-log` | **Heavy log formatting**: removes multi-line JSON pretty-printing from console logs to cut CPU and memory spikes. | [`03-wwtem-compact-json-log.ps1`](patches/03-wwtem-compact-json-log.ps1) | ❌ No (`v0.1.210`) |
| ✅ Patchable | `main-background-throttling` | **No background sleep**: enables Chromium `backgroundThrottling` so hidden/minimized windows slow down timers. | [`04-main-background-throttling.ps1`](patches/04-main-background-throttling.ps1) | ❌ No (`v0.1.210`) |
| ✅ Patchable | `wwtpeer-heartbeat-interval` | **Frequent IPC heartbeats**: raises ZeroMQ peer heartbeat interval from `5s` to `15s` to reduce background wakeups. | [`05-wwtpeer-heartbeat-interval.ps1`](patches/05-wwtpeer-heartbeat-interval.ps1) | ❌ No (`v0.1.210`) |
| ✅ Patchable | `wwtrpc-broadcast-hoist` | **Redundant payload cloning**: processes broadcast payloads once instead of re-cloning them for every plugin in a loop. | [`06-wwtrpc-broadcast-hoist.ps1`](patches/06-wwtrpc-broadcast-hoist.ps1) | ❌ No (`v0.1.210`) |
| ✅ Patchable | `logger-rotation-throttle` | **Repeated log rotation checks**: limits daily log file rotation checks to once every `5s` instead of on every log line. | [`07-logger-rotation-throttle.ps1`](patches/07-logger-rotation-throttle.ps1) | ❌ No (`v0.1.210`) |
| ✅ Patchable | `main-locale-poll-interval` | **Constant language polling**: reduces UI language check interval from every `3s` to every `30s`. | [`08-main-locale-poll-interval.ps1`](patches/08-main-locale-poll-interval.ps1) | ❌ No (`v0.1.210`) |
| ✅ Patchable | `devicesetting-steam-userdata-scope` | **Full Steam `userdata` scan**: `WWTEx_deviceSetting` recursively walks all `Steam\userdata\<SteamID>\<AppID>` folders (scanning unrelated games, mods, and saves) to find MSFS configs. Scoped to MSFS AppIDs (`1250410`, `2537590`). | [`09-devicesetting-steam-userdata-scope.ps1`](patches/09-devicesetting-steam-userdata-scope.ps1) | ❌ No (`v0.1.210`) |
| 🔍 Tracked | *(architectural)* | **14–18 separate processes**: each plugin runs in its own Node.js process (`WWTEm`), creating a ~700–900 MB baseline RAM footprint. | *Cannot be patched externally* | ❌ No (`v0.1.210`) |
| 🔍 Tracked | *(native/WSH)* | **VBScript registry polling**: `WWTEx_device` spawns `cscript.exe` via `regedit` scripts for registry lookups. | *Cannot be patched externally* | ❌ No (`v0.1.210`) |

---

## ↩️ How to Undo

1. Exit SimAppPro 2 from the system tray.
2. Open **`SimAppPro2-Doctor.exe`** (or **`SimAppPro2 Doctor.cmd`**).
3. Choose **Restore original files from backup**.
4. Start SimAppPro 2.

---

<details>
<summary>🛠️ <strong>Advanced: Command Line, Building the .exe & Adding Patches</strong></summary>

### Command Line Usage

```powershell
# Check current state (read-only)
.\SimAppPro2-Doctor.exe check

# Apply all patches, or a single patch by ID
.\SimAppPro2-Doctor.exe apply
.\SimAppPro2-Doctor.exe apply -Patch simlogic-cpu-spin

# Restore backups
.\SimAppPro2-Doctor.exe restore
```

### Building `SimAppPro2-Doctor.exe` Locally

No external SDKs required — uses Windows' built-in C# compiler (`csc.exe`):

```powershell
.\build.ps1
```

### Project Layout

```text
simappro2-doctor/
├── SimAppPro2-Doctor.exe      # Compiled launcher (built via build.ps1 or GitHub Actions)
├── SimAppPro2 Doctor.cmd      # Batch launcher alternative
├── doctor.ps1                 # Modular patch orchestrator
├── lib/Asar.ps1               # Pure-PowerShell ASAR reader/repacker
├── patches/                   # Individual self-contained patch modules
└── backup/                    # Local SHA-256 backups & doctor.log (auto-created)
```

### Adding a New Patch

Drop a numbered `.ps1` file into `patches/` returning a `[pscustomobject]` with `Id`, `Name`, `Description`, `FixedUpstream`, `TargetType` (`'file'` or `'asar'`), `TargetPath`, `AsarEntries` (for `asar`), `GetState`, and `Apply`. `doctor.ps1` automatically handles discovery, hashing, backups, atomic writes, and restore.

</details>
