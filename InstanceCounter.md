# Instance Counter

[Install from Creator Store](https://create.roblox.com/store/asset/73480846076280) · [Local installation](README.md#installation) · [Source](InstanceCounter.luau)

Choose a scope and click **Scan models**. Click column labels to sort, model names to select or paths to inspect counts. Under View, switch between texture, mesh and script columns, show top-level models only or compare with the previous scan of the same roots.

Totals exclude the model itself and include nested content. Adding all parent and child rows double-counts objects. Tex counts texture-bearing instances, including Decals and SurfaceAppearance. The bars show relative counts, not frame time.

## Test

Create Outer Model → Folder → Inner Model → Part → Texture. Scan Outer. Expect four descendants, one part and one texture for Outer, and two descendants for Inner. Add a second Part to Inner. Scan the same root and compare. Both models should gain one part and one descendant.
