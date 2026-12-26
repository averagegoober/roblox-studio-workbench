# Map Doctor

[Install from Creator Store](https://create.roblox.com/store/asset/111855445210216) · [Local installation](README.md#installation) · [Source](MapDoctor.luau)

Choose Workspace or Selection and click **Scan map**. Open a group and click a finding to review its explanation or ignore it. Use Select to inspect the affected parts. Options contains tolerance and batch anchor review.

Overlapping bounds can be deliberate. Review rotations, mesh geometry and children. Invisible colliders and moving mechanisms can also be intentional. Only eligible loose parts get an anchor fix. No finding deletes objects.

## Test

Duplicate an anchored Part without moving it. Expect a duplicate group. Move the copy away, unanchor it and connect it to the anchored part with an enabled WeldConstraint. Rescan and check the welded copy is no longer reported as loose. Add a separate unanchored Part, review its fix, anchor it, undo and rescan.
