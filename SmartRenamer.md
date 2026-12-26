# Smart Renamer

[Install from Creator Store](https://create.roblox.com/store/asset/118511243415591) · [Local installation](README.md#installation) · [Source](SmartRenamer.luau)

Select objects in Explorer and open Smart Renamer. Use the pattern field and **+ Token**. Expand the find and replace section for literal, case-sensitive replacements and prefixes or suffixes. Choose numbering order and case under Numbering & formatting. Presets are local.

- `{name}` uses the replaced name. `{original}` preserves the initial name.
- `{parent}` and `{class}` insert the parent name and instance class.
- `{n}` uses start, step and padding. Selection order is the default. Position ordering uses pivots.

## Test

Select three sibling Parts. Enter `Wall_{n}`, start 2, step 3 and padding 3. Expect Wall_002, Wall_005 and Wall_008. Check that Explorer stays unchanged until confirmation. Apply, undo and redo. Try a constant name to trigger sibling conflicts. Empty names and names over 100 UTF-8 bytes block Apply.
