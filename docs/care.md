# Care

The Mac's health report and its cleanup, both run by hand: `macos/health.sh` only reads,
`macos/cleanup.sh` changes the machine. Nothing installs or schedules them. Its relationships are
in [map](map.md).

## Language

- **finding**: a `WARN` or `FAIL` line of the report, repeated in its summary. `INFO` is worth
  knowing and is not a finding; `SKIP` could not be checked.
- **leftover**: data in `~/Library` named like a bundle identifier whose vendor (its first two
  labels) no installed app or loaded job has.

## How it works

Neither script needs `sudo`. The report ends with its findings. The cleanup goes step by step and
does nothing without a `y`; without a terminal every answer is no. What mole and Homebrew already
do is left to them: caches (`mo clean`, after its dry run), uninstalling apps with their data
(`mo uninstall`), installers and build folders. Our own steps are the Trash, programs in no
Brewfile, startup items whose program is gone, leftovers, and the lists of unused apps and big
folders.

What the cleanup removes itself goes to the Trash, and the Trash step runs first, so this run's
removals can still be taken back.

## Pitfalls

- A leftover is a guess from a name: show the paths and ask for each one, never delete.
- A folder named for a product (`Codex`, a game's studio) has no identifier to check: it only
  shows in the list of big folders.
- `mo clean` deletes game caches too; `mo clean --whitelist` keeps them.
- `~/.Trash` cannot be listed without Full Disk Access, but files can be moved into it; counting
  and emptying go through Finder.
- Another user's apps show in `pgrep` and cannot be signalled: limit a process check to
  `pgrep -u "$(id -u)"`.
- An app with no last-used date was not necessarily never used.
- The screen lock delay is the user's choice: only a lock that is off is a finding.
- macOS ships bash 3.2: an empty array under `set -u` cannot be expanded.

## Checks

`tests/care.sh`, in the quick tests, with a temporary home and fake `mo`, `brew` and `osascript`.
Not checked: emptying the Trash, mole's screens and the real protections, by hand on the Mac.

## Changing it

- **A health check**: a line in the `check_…` function of its area in `health.sh`, reported with
  `report STATUS name detail`.
- **A cleanup step**: a `step_…` function listed in `main`, asking with `confirm` before anything
  changes, and a case in `tests/care.sh` when it removes something by its own code.
