# simappro2-doctor

Unofficial, modular patcher for **SimAppPro 2** (WINCTRL / WinWing) to fix known bugs and performance issues without modifying files blindly.

> **Disclaimer**: Unofficial community tool. Every patch checks the target file structure before touching anything, creates a SHA-256 backup of the original file, and writes atomically. Re-run after SimAppPro 2 updates.

---

## Issue & Patch Tracker

| ID | Issue | Target | Patch File | Fixed by WINCTRL? |
| :--- | :--- | :--- | :--- | :--- |
| `simlogic-cpu-spin` | **High CPU usage in idle**: `WWTEx_simLogic` uses `NanoTimer` (`setImmediate` + `hrtime` busy-wait loop) every 5 ms, saturating one CPU core. Replaced with standard `setTimeout(..., 5)`. | `WWTEx_simLogic\dist\index.js` | [`01-simlogic-cpu-spin.ps1`](patches/01-simlogic-cpu-spin.ps1) | ❌ No (observed in `0.0.446` – `0.0.447`) |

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
