# Windows

Standalone PowerShell scripts for the health and upkeep of a Windows 11 PC (sudden shutdowns,
blue screens, crashes, broken settings, updates, backup, cleanup). They are the one thing here that is not for macOS:
nothing installs, links or tests them, and no other context depends on them.

## Language

- **check**: one line of `check-health.ps1`'s verdict, with a status: `OK`, `INFO` (worth
  knowing, not a problem), `WARN`, `FAIL`, or `SKIP` (could not check, usually no admin).
- **collection**: the raw data `collect-diagnostics.ps1` saves for reading later or sharing.

## Files

| Path | Holds |
|---|---|
| `windows/check-health.ps1` | the verdict: about 70 read-only checks with a status each, in under a minute |
| `windows/collect-diagnostics.ps1` | the raw data: collector and monitor |
| `windows/backup.ps1` | what helps rebuild or roll back the PC |
| `windows/update.ps1` | pending updates |
| `windows/repair.ps1` | fixes |
| `windows/cleanup.ps1` | disk space |
| `windows/clear-diagnostics.ps1` | removing what the others saved |

Each script is the entry point only: `lib.ps1` holds what they share (console output,
questions, paths), and `health/` and `collect/` hold one file per subject of the two big ones.
Each file only declares; the entry script's `Invoke-...` runs them, and dot-sourcing it runs
nothing.

Every script prints numbered steps with a status per line, ends with a summary and, when there
is something to do, next steps.

Start with `check-health.ps1`; when it finds blue screens or shutdowns, `collect-diagnostics.ps1`
gathers the dumps and logs to read, and `repair.ps1` fixes what is broken. Run `backup.ps1`
before `update.ps1` or `repair.ps1`.

## Requirements

The scripts run on a stock Windows 11 with nothing installed: everything they call ships with
Windows (Windows PowerShell 5.1 and its built-in modules Storage, PnpDevice, Dism, Defender,
NetSecurity, DnsClient, Appx and SecureBoot, plus `pnputil`, `driverquery`, `powercfg`,
`winmgmt`, `sfc`, `chkdsk` and `DISM`). What is missing only turns a check into `SKIP` or skips
one step; nothing else breaks. For the complete result:

| Need | For | How to get it | Without it |
|---|---|---|---|
| Administrator | DISM, WMI, Secure Boot, TPM, .NET 3.5, minidumps, WER reports, repairs, Windows updates | Start > right-click > Terminal (Admin) | those checks and steps are skipped, the dumps are not copied |
| Scripts allowed to run | running a `.ps1` at all | `-ExecutionPolicy Bypass` on each command, as below; nothing to change system-wide | Windows refuses to run the script |
| WinDbg | `collect-diagnostics.ps1` naming the driver behind each blue screen (`34_dump_analysis.csv`) | `winget install Microsoft.WinDbg` (no admin needed); winget comes with App Installer from the Microsoft Store | dumps are copied but not analyzed |
| Internet | debug symbols (`msdl.microsoft.com`), updates, the DISM repair, the Windows Update driver search, the DNS check | | dump analysis names fewer modules, the repair fails, those two checks are `SKIP` / `WARN` |
| Crash dumps on, a page file, Storage Sense not deleting dumps | minidumps to exist at all | System > About > Advanced system settings > Startup and Recovery: "Small memory dump"; Settings > System > Storage > Storage Sense: leave system error dump files alone | nothing to analyze; `check-health.ps1` warns about all three |
| Windows Update service | the driver update search | it is on by default (`wuauserv`, Manual) | `Driver updates` is `SKIP` |
| NVIDIA driver (`nvidia-smi`) | GPU temperature and power in `-Monitor` | comes with the NVIDIA driver | the GPU column stays empty; Intel and AMD GPUs have no equivalent |

Once per machine, in any PowerShell:

```powershell
winget install Microsoft.WinDbg
```

Then check that the debugger is there (the scripts look for `cdb.exe` in the WinDbg package and
in the Windows SDK's `Windows Kits\10\Debuggers\x64`):

```powershell
Get-ChildItem (Get-AppxPackage Microsoft.WinDbg).InstallLocation -Recurse -Filter cdb.exe
```

## How it works

Run them in PowerShell as Administrator; without it, the checks and data that need it are
skipped (DISM, WMI, Secure Boot, TPM, .NET 3.5, minidumps, WER reports).

### check-health.ps1

```powershell
powershell -ExecutionPolicy Bypass -File .\windows\check-health.ps1
```

| Parameter | Does |
|---|---|
| none | every check below, events of the last `-Days` days (default 30) |
| `-Deep` | also `sfc /verifyonly` and `chkdsk /scan` (several minutes) |

| Area | Checks |
|---|---|
| System | version and support, activation, pending restart, uptime, Fast Startup, last update, failed updates, stability index |
| Integrity | component store (`Repair-WindowsImage -CheckHealth`), WMI repository; `-Deep`: SFC, chkdsk |
| Hardware and compatibility | 64-bit, UEFI, Secure Boot, TPM 2.0, memory, memory modules (mixed kits, single channel, speed against rated), BIOS age |
| Drivers | Device Manager problem codes, unsigned drivers, missing or old graphics driver, running third-party kernel drivers (known troublemakers, older than three years), services and drivers that fail to start, ghost devices, driver updates Windows Update offers, Driver Verifier left on |
| Disks | health, wear and temperature, free space, dirty bit, page file, crash dumps on |
| Registry | `.exe` / `.bat` / `.lnk` associations, Winlogon shell, IFEO debugger redirections, AppInit DLLs, policies blocking Task Manager / regedit / cmd / Defender / updates, Run, App Paths, uninstall, service, ServiceDll and driver entries pointing to missing files, user folders |
| Defaults | core services present and enabled, system programs, PATH, TEMP, .NET 4.8 and 3.5, Visual C++ runtime, DirectX 9 extras, WebView2, winget, Store |
| Security and network | antivirus, Defender detections and exclusions, WMI event subscriptions, memory integrity (HVCI) and the vulnerable driver blocklist, unsigned code blocked from loading into other programs, firewall, UAC, hosts file, proxy, DNS |
| Problems | blue screens, Kernel-Power 41, WHEA, disk and NTFS errors, graphics driver resets, app crashes, new minidumps and the ones that were deleted |

It prints each check by area, with long lists cut on screen, then the counts, the `FAIL` and
`WARN` lines and next steps. The report in `Documents\diagnostics\health_<stamp>.txt` has every
item, worst first. It changes nothing.

### collect-diagnostics.ps1

```powershell
powershell -ExecutionPolicy Bypass -File .\windows\collect-diagnostics.ps1
```

| Parameter | Does |
|---|---|
| none | read-only collection of the last `-Days` days (default 30) |
| `-Deep` | also `sfc /verifyonly` and `chkdsk /scan` (several minutes) |
| `-Monitor -Minutes N` | only logs CPU, RAM, temperature, NVIDIA GPU and the busiest process every 5 s to `Documents\diagnostics\monitor_<stamp>.csv` for N minutes (default 30); if the PC dies, the last rows show what was happening |

The collection writes numbered files (`01_system_summary.txt`, `22_unexpected_shutdowns.csv`,
`dumps\`, ...) to `Documents\diagnostics\collection_<stamp>\` and zips it:
system and hardware summary, RAM sticks, video, disks and SMART counters, drivers (PnP list,
`driverquery`, third-party kernel drivers with company, version and signer, the driver store,
devices with problems, ghost devices, the tail of `setupapi.dev.log`), event logs (critical and
error, unexpected shutdowns such as Kernel-Power 41, WHEA, thermal, Office, service and driver
start failures, Kernel-PnP device problems, Code Integrity blocks), Reliability Monitor,
minidumps and WER reports, power settings, installed software, updates, startup items, and
`DISM /CheckHealth`; every event query stops at `-Days`. `errors.txt` lists what could not be
read: every error PowerShell recorded (`$Error`, including a missing `Memory.dmp` or an unknown
thermal class) and every native command that exited non-zero, except `sfc` and `chkdsk`, whose
exit code is a finding (corrupt files, disk errors) and goes at the end of their own file
instead; event logs and providers with nothing to report, and the checks marked
`-ErrorAction Ignore`, are left out.

With WinDbg installed (`winget install Microsoft.WinDbg`), it runs `cdb -z <dump> -c "!analyze -v"`
on each copied minidump, saves the full output in `dump_analysis\`, and sums them up in
`34_dump_analysis.csv`: bug check, faulting module and image (the driver to blame), process and
failure bucket. Without WinDbg, `34_dump_analysis.txt` says how to install it; the first run
downloads symbols to `%TEMP%\symbols`, and each dump has five minutes.

The software audit looks for junk and for what malware leaves behind. It lists every process
(path, command line, signature), the network connections of each, everything that starts on
its own (Run keys, Startup folders, scheduled tasks outside `\Microsoft\`, services not signed
by Windows, WMI event subscriptions), installed programs and Store apps, browser extensions
(Chrome, Edge, Brave, Firefox), Defender's detections and exclusions, and root certificates.
Each entry carries flags: unsigned, a bad signature, a user-writable folder (AppData, Temp,
Downloads, Public), a file that is gone, a command line that downloads or decodes a script, a
Windows process name outside its folder, or a known kind of junk (driver updaters, cleaners,
adware, a second antivirus, vendor tools, promotional apps). `89_suspicious_summary.txt` gathers
what deserves a look; the CSVs keep the rest.

The ten steps are numbered `[n/10]`.

### backup.ps1, update.ps1, repair.ps1, cleanup.ps1

```powershell
powershell -ExecutionPolicy Bypass -File .\windows\backup.ps1
```

They take no parameters and change the system only after a `y`; anything else, or no console,
means no. Without admin each does only what needs none.

- `backup.ps1` writes `~\windows-backup\<stamp>\` on the system disk, outside OneDrive, so it
  protects against a bad update or a reinstall, not a dead disk. It saves no personal files and
  never writes the BitLocker recovery key.
- `update.ps1` upgrades what `winget` lists; `winget pin add <id>` holds a program back. It never
  restarts the PC.
- `repair.ps1` saves each service's registry key before deleting it, and keeps the old Windows
  Update folders as `*.old_<stamp>`; delete them once updates work.
- `cleanup.ps1` deletes only temp files older than 7 days and never dumps or Downloads. There is
  no registry cleaner, driver updater or optimizer: they break more than they fix.

`clear-diagnostics.ps1` deletes only the names the other scripts write, one kind at a time, so
anything else in the folder stays. A script that saves a new kind of file adds it to
`$diagnosticKinds`.

## Pitfalls

- `Documents` is the folder Windows reports (`[Environment]::GetFolderPath('MyDocuments')`), not
  `%USERPROFILE%\Documents`, which OneDrive moves.
- Without a console `Read-Host` returns nothing or fails, so every question counts as `n`.
- Windows PowerShell's `Get-ChildItem -Recurse` follows junctions, so `cleanup.ps1` walks the
  temp folders itself; a junction there could otherwise delete files far from temp.
- A service with a missing file may still belong to something installed (a drive unplugged, a
  file quarantined), so `repair.ps1` asks one at a time.
- A `try` / `catch` sees neither a native command that fails (it only sets `$LASTEXITCODE`,
  read by `Add-ExitFailure`) nor a cmdlet error under `$ErrorActionPreference = 'Continue'`, so
  `errors.txt` is built from `$Error` and those exit codes, not from the `catch` blocks.
- The ZIP holds computer and user names, hardware serial numbers, event messages (which can
  quote paths and accounts), installed programs, and minidumps and WER reports, whose memory
  fragments can hold anything the crashed program had open. The script says so at the end;
  read it before sharing.
- Windows text is localized, so `check-health.ps1` never parses command output: it reads
  objects (`Repair-WindowsImage`, CIM), exit codes (`winmgmt`, `chkdsk`) or `CBS.log`, which
  is always English.
- `sfc` and `DISM` write UTF-16 with NUL bytes when redirected; the scripts run
  them through `cmd /c` and strip the NULs so the logs read as text.
- `"$name?"` reads a variable called `name?` and prints nothing; write `"${name}?"`.
- Output is ASCII only: Windows PowerShell reads a script without a BOM as ANSI.
- `$minSupportedBuild` in `health/system.ps1` (26200, 25H2) goes stale; raise it when a release
  leaves support.
- Windows Update event 20 also logs Microsoft Store app updates, which fail harmlessly when
  the app is open (`0x80073D02`); their titles start with a Store ID (`9NMPJ99VJBWV-...`), so
  `Failed updates` counts only the rest and lists the Store ones as `INFO`.
- Fast Startup keeps the kernel across a shutdown, so uptime and driver state only reset on
  Restart; the check says so.
- WMI (`Win32_Service`, `Win32_SystemDriver`) leaves out services whose file is gone: the
  missing-file check reads `HKLM\SYSTEM\CurrentControlSet\Services` itself.
- Event properties are positional and differ per event: in Kernel-PnP 219 the driver is
  property 4, in Code Integrity 3033 the blocked file is 1 and the process 3. Check with
  `$ev.Properties` before reading a new one.
- Third-party means neither the company is Microsoft nor the signer is `CN=Microsoft Windows`
  (Windows' own files, some with no company); WHQL drivers from other makers are signed by
  "Microsoft Windows Hardware Compatibility Publisher" and stay in.
- `Blocked code` ignores a program blocking its own files (Chrome blocks DLLs from its own
  folder all the time); what is left is one program injecting into others, such as Warsaw.
- Hardware-access and RGB drivers (`AsIO3.sys`, `MsIo64.sys`) load only once their program
  starts, so `Third-party kernel drivers` also counts drivers set to start with Windows, not
  just the ones loaded at that moment; an earlier run missed both.
- `Start failures` ignores `dam` (Desktop Activity Moderator), which never loads on desktops.
- The audit's flags are heuristics, never verdicts: unsigned alone is common in Program Files,
  and AppData is where Discord or Spotify install, so the summary only raises unsigned code
  when it also sits in a user-writable folder. A real scan is Microsoft Defender Offline.
- Whatever launched the collector (a terminal, an automation tool) runs PowerShell with
  `-Command` or `-EncodedCommand` and would look like a script launcher, so the collector's own
  process tree never gets that flag.
- `Win32_Process` reports some paths as `\\?\C:\...`; they are stripped before comparing folders,
  or `conhost.exe` looks like an impostor.
- `Cert:\CurrentUser\Root` shows the machine's roots too; only the ones missing from
  `LocalMachine` were added for that user.
- Windows always has one WMI consumer, `SCM Event Log Consumer`; any other is worth a look.
- The minidump check is admin-only and fails as `SKIP` when it cannot read the folder, so an
  unreadable folder never looks like "no dumps"; blue screens whose dump file is gone mean
  Storage Sense or Disk Cleanup deleted it.
- Registry checks that find files missing are warnings, not proof: an uninstalled program often
  leaves a Run or uninstall entry behind, which is harmless clutter.
- Usage lives in this doc, not in a `<# #>` help block.

## Checks

None in `tests/` (macOS runs them); check by hand on Windows: parse every `.ps1` with
`[System.Management.Automation.Language.Parser]::ParseFile`, run `check-health.ps1` with and
without admin, run `collect-diagnostics.ps1` as admin with WinDbg installed and a minidump
present and open `34_dump_analysis.csv`, `errors.txt` and the ZIP, and run the other scripts
answering `n`.

To try an admin or destructive path without either, dot-source the script, replace
`Test-Administrator`, `Confirm-Step` and each command that changes the system with a function of
the same name that only records the call, then call the script's `Invoke-...`.

## Changing it

- A new check is a `Test-...` function in its area file under `health/`, plus an
  `Invoke-Check 'Name' { ... }` line in that area (with `-Admin` when it needs it) and a row
  above. It reports with `Add-Result status summary items` (`Add-CountResult` for event counts,
  `Add-MissingResult` for broken entries): the summary stays one short line, the list goes in
  `items`.
- A kind of junk is a pattern on the program name or publisher and a label in `$junk` of
  `collect/audit-flags.ps1`.
- A driver known to cause blue screens is a pattern on its file name and a label in
  `$suspectDrivers` of `health/drivers.ps1`.
- A new collection is a `Save-Csv`, `Save-EventLog` or `Save-CommandOutput` line in the `collect/`
  file of its subject; a new step is also an `Invoke-CollectionStep` line and one more in
  `Start-Steps`.
- The check and the collector stay read-only; anything that changes the system goes in one of
  the other scripts, behind its own `Confirm-Step`.
