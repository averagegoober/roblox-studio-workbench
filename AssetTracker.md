# Asset Tracker

[Install from Creator Store](https://create.roblox.com/store/asset/127423616291931) · [Local installation](README.md#installation) · [Source](AssetTracker.luau)

Choose Place, Workspace or Selection and click **Scan assets**. Expand a category. Click a name to select its users, the ID to highlight it for Ctrl+C or Command+C, or the use count for reference locations. Filters contains sorting, full name loading and CSV export.

Names and thumbnails use Roblox services. Unavailable names fall back to IDs. Script parsing is heuristic. Runtime-generated references may be missing and a match does not guarantee the asset is usable.

## Test

Put two ImageLabels under one ScreenGui with the same asset ID. Scan the ScreenGui selection. Expect one ID with two references. Click the name and verify both labels are selected. Add a ModuleScript with a numeric MusicId assignment and an avatar thumbnail URL. Verify the music appears under Audio and the avatar user ID is excluded.
