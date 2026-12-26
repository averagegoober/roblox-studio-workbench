# Roblox Studio Workbench

![Smart Renamer, Asset Tracker, Map Doctor, Instance Counter and Quick Favorites](Icon-Preview.png)

Five independent Luau plugins for Roblox Studio. Install just the tools you need. Each plugin name opens its free Creator Store listing.

| Plugin | What it does | Learn more |
| --- | --- | --- |
| [Smart Renamer](https://create.roblox.com/store/asset/118511243415591) | Rename a selection with a live preview | [Source](SmartRenamer.luau) · [Guide](SmartRenamer.md) |
| [Asset Tracker](https://create.roblox.com/store/asset/127423616291931) | Trace asset IDs to objects and scripts | [Source](AssetTracker.luau) · [Guide](AssetTracker.md) |
| [Map Doctor](https://create.roblox.com/store/asset/111855445210216) | Find loose parts, overlaps and broken joints | [Source](MapDoctor.luau) · [Guide](MapDoctor.md) |
| [Instance Counter](https://create.roblox.com/store/asset/73480846076280) | Rank models by content and compare scans | [Source](InstanceCounter.luau) · [Guide](InstanceCounter.md) |
| [Quick Favorites](https://create.roblox.com/store/asset/134721673255955) | Bookmark objects across sessions | [Source](QuickFavorites.luau) · [Guide](QuickFavorites.md) |

## Installation

**Creator Store** — Open a listing above, get the plugin and allow Studio to open if prompted. Find its button on the Plugins tab.

**Local installation** — Download an individual `.rbxmx` or the five-plugin bundle from [Releases](https://github.com/averagegoober/roblox-studio-workbench/releases/latest). Extract the ZIP first. In Studio, open **Plugins → Plugins Folder**, close Studio and copy the desired `.rbxmx` files into that folder. Reopen Studio. Keep one copy per tool to avoid duplicate buttons. Local plugins run with Studio plugin privileges, so review the code first.

To update a local plugin, back up its old file and replace it while Studio is closed. To uninstall a local copy, move its file out of the Plugins folder and restart. For Store copies, use Manage Plugins. Removing Quick Favorites leaves saved bookmark links intact.

## Try it in a minute

In a blank place, select three Parts. Open Smart Renamer and enter `Wall_{n}` as the pattern. Set padding to 3 under Numbering. Check the preview before applying. Then run Map Doctor to inspect those parts for anchoring or duplicate warnings.

## Development and testing

Each package contains a Folder with a Main Script and a sibling [Kit](Kit.luau) ModuleScript. The matching Luau files are provided for review and editing. To test a change, insert a package into a disposable place, replace the relevant script source, then select its whole Folder and choose **Save as Local Plugin**. Avoid running the imported folder in Play. Close the scratch place without saving.

Start with [the test plan](TESTING.md) and follow the individual guides. Report bugs in Issues with Studio version, platform, steps, expected result and actual result. Remove private paths, scripts and identifiers from reports.

[Release history](CHANGELOG.md) · [Roblox plugin documentation](https://create.roblox.com/docs/studio/plugins)
