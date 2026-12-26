# Quick Favorites

[Install from Creator Store](https://create.roblox.com/store/asset/134721673255955) · [Local installation](README.md#installation) · [Source](QuickFavorites.luau)

Select objects and click **Bookmark selection**. Confirm the links, then click any bookmark to select its target. Use the grip to reorder visible bookmarks or the three-dot menu for aliases, groups, removal and missing-target repair. Options includes recent selections.

Save the place to preserve links. They are ObjectValues in a per-user folder in ServerStorage. Collaborators can see the metadata and copied places inherit it. Removing a bookmark leaves the target in place.

## Test

Bookmark two same-named siblings. Give them separate aliases. Move one into a Folder and rename it. Verify each bookmark still selects its own target. Save, close and reopen. Delete one target and create a same-named replacement. Expect a missing link until you explicitly relink it.
