# Testing Studio Workbench

Use a blank local place and one installation of each tool. The checks below are manual. Each guide includes an example and expected results.

1. [Smart Renamer](SmartRenamer.md) — preview, conflicts and undo
2. [Asset Tracker](AssetTracker.md) — ID parsing, counts and selection
3. [Map Doctor](MapDoctor.md) — assemblies, duplicates and fixes
4. [Instance Counter](InstanceCounter.md) — nested totals and comparison
5. [Quick Favorites](QuickFavorites.md) — persistence and identity

## Shared checks

- Open, close and reopen each panel. Dock it narrowly, expand its options and switch Studio themes. Look for clipped buttons, unreadable labels and duplicate event handling.
- Scan a disposable large hierarchy. Cancel mid-scan, then rescan. Confirm the second run completes and the old job does not overwrite results.
- Cancel a proposed edit and verify Explorer is unchanged. Confirm a small edit and try Undo and Redo.
- Try an empty selection, a long Unicode name and two identically named siblings. Verify the expected object is selected.

## Verification status

Development checks included Studio panel reloads, detached renaming, an active weld in a WorldModel, asset metadata, 1,202 model rows and temporary bookmark reordering. The five packaged scripts and shared module were compared with their source files for this release. Real-place undo, cross-session persistence, denied metadata access and production-scale performance still merit testing in your environment.
