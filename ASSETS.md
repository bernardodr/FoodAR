# FoodAR assets

Owner: worker C (data/assets). Last updated 2026-11-28 ~14:00.

Everything under `FoodAR/` is bundled automatically by the synchronized folder, so no target-membership changes are needed. Resources are flattened into the bundle root, so **every filename must be unique** across `FoodAR/`.

## Bundled models

| Dish (manifest id) | File | Size | Depicts | Measured bounds (RealityKit, m): W(x) × H(y) × D(z) | Authored units / up | `targetWidthMeters` | Source / licence |
|---|---|---|---|---|---|---|---|
| Blueberry & Walnut Pancakes (`pancakes`) | `FoodAR/Resources/Models/pancakes.usdz` | 31,938,311 B (31.9 MB) | A stack of about 7 pancakes topped with blueberries and chopped walnuts on a round white plate, with a fork resting on the plate. A few blueberries and walnut crumbs are scattered on the table around the plate. | 0.251 × 0.102 × 0.289. Footprint (max x,z) **0.289**. Plate alone: 0.207 diameter. Stack: 0.138 wide, 0.087 tall. | cm (`metersPerUnit = 0.01`), Y-up; RealityKit applies the 0.01 root scale | **0.29** (≈ authored scale, factor 1.004) | Apple AR Quick Look gallery sample. The file's own metadata reads "Copyright 2023 Apple Inc." followed by an MIT-style permission notice. |
| Cinnamon Bun (`cinnamon-bun`) | `FoodAR/Resources/Models/cinnamon-bun.usdz` | 9,472,287 B (9.5 MB) | One glazed, twisted/knotted cinnamon bun with visible cinnamon swirls. Photogrammetry scan; no plate. | 0.082 × 0.039 × 0.094. Footprint **0.094**. | m (`metersPerUnit = 1`), Y-up | **0.095** (≈ scanned scale, factor 1.013) | **Unknown.** The metadata shows a RealityKit Object Capture scan made on an iOS device (scan session 2024-06-24). Received via AirDrop 2024-06-30. No licence or author metadata. The user approved demo use; the scanner/owner has not been identified. |

Both models were copied byte-for-byte from the user's archive (`cmp` identical) and are valid USDZ (zip) archives.

### Orientation and placement notes
- Both models are upright (Y-up). Their geometry bottom sits at y ≈ 0 (pancakes −0.0007 m, bun 0.0000 m). `yawDegrees` is 0 for both; no pitch/roll correction is needed.
- **Pancakes are off-centre.** The scattered blueberries, walnuts and fork shift the bounds centre to (x −0.022, z −0.042) m from the plate centre, which is the model origin. With bounds-centre normalization, the plate will therefore sit about 4.7 cm from the anchor point. This is cosmetic; worker A can special-case it if it matters.
- **Pancake footprint includes the scattered garnish**, not just the plate. At 0.29 the plate renders at about 20.7 cm, a realistic side/breakfast plate. The UI label reads "Illustrative size · approx. 29 cm".
- The bun keeps roughly its photogrammetry scale (about 9–10 cm), which is plausible for a real bun. The label reads "Illustrative size · approx. 10 cm".
- `scaleIsVerified` is `false` for both. No restaurant measurement exists, so the UI must never say "Actual serving size".

### Weight / performance
| File | Triangles (ModelIO) | Vertices | Textures |
|---|---|---|---|
| `pancakes.usdz` | ~71,300 | ~203,600 | 10 PNGs: 7 at 2048², 3 at 1024² (base colour / normal / roughness / AO) |
| `cinnamon-bun.usdz` | ~25,000 | ~14,300 | 3 PNGs at 2048² (colour, normal, AO) |

Total model payload is 41.4 MB. That is fine for the full app but far over a conservative ~15 MB App Clip budget; the pancakes alone exceed it.

## Thumbnails
`FoodAR/Resources/Assets.xcassets/pancakes.imageset` and `cinnamon-bun.imageset` hold single-scale 512×512 JPEGs. They are renders of the actual bundled models made offline with SceneKit `SCNRenderer`: 3/4 view, soft studio lighting, cream `#F6F4EC` background to match the card. They are not photos and not retouched. Asset names match each dish's `thumbnailAsset`. (`qlmanage -t` hung in this non-GUI session, so SceneKit was used instead.)

## Manifest
`FoodAR/Resources/Menu/demo-menu.json`: menu id `demo-restaurant`, name "Lilla Fika", GBP.

| # | id | Name | Category | Price (fictional) | Model | Width |
|---|---|---|---|---|---|---|
| 1 | `pancakes` | Blueberry & Walnut Pancakes | Brunch | £9.50 (950) | `pancakes.usdz` | 0.29 m |
| 2 | `cinnamon-bun` | Cinnamon Bun | Bakery | £3.75 (375) | `cinnamon-bun.usdz` | 0.095 m |

**Order rationale:** the pancakes come first as the hero. They are plated, larger, and the fork and plate give an instant sense of scale; this matches the spec's "main first, then smaller dessert" demo flow, so swiping to the bun shows "same spot, different portion size". Trade-off: the pancakes are the heavier first load (31.9 MB vs 9.5 MB). If first placement is slow on the device, swap the two entries in the JSON (no code change). The bun will then load about 3× faster.

`originalName`, `ingredients` and `allergens` are `null` for both dishes. Nothing is restaurant-provided, and `null` means unknown, never "none". The UI must show "Allergen information not provided. Ask restaurant staff."

## Not used
- `cup_saucer_set.usdz` (5.1 MB, Apple gallery, MIT-style notice in file): an **empty** white cup, saucer and spoon. There is no liquid mesh (meshes: `CupAndSaucerSpoon`, `CupAndSaucerCup`, `CupAndSaucerSaucer`), and the renders show an empty cup. It is tableware, not a dish, so it was excluded rather than mislabelled as a drink.
- `gramophone`, `sneaker_pegasustrail`, `toy_biplane_idle`, `toy_car`, `tv_retro` (same archive folder): not food. They are never to be used as dishes.

## Licence status (action needed before any public release)
- **Pancakes (Apple gallery):** the embedded notice is an MIT-style grant (use, copy, modify, distribute with the notice retained; the notice stays inside the `.usdz`). This is fine for the local demo. Before any public/App Store release, confirm that this embedded notice is Apple's actual licence for the gallery asset.
- **Cinnamon bun:** provenance unknown (Object Capture scan, AirDrop 2024-06-30). It is OK for the local demo with the user's approval. Before any public use, identify who scanned it and get their permission, or replace it.

## How to replace or add a model
1. Put the `.usdz` in `FoodAR/Resources/Models/`. Use a short, unique, lowercase filename (e.g. `margherita-pizza.usdz`); resources are flattened, so no two files under `FoodAR/` may share a name. Do not rename a file the manifest already references without updating the manifest and telling the lead.
2. Check it: `unzip -l file.usdz` should list a `.usdc`/`.usda` and textures. `usdcat file.usdz | head -30` shows `metersPerUnit` and `upAxis`. Open it in Quick Look/Xcode to confirm what it depicts and that it is upright.
3. Measure the footprint: load it with RealityKit (`Entity(contentsOf:)`, `visualBounds(relativeTo: nil)`) and take `max(extents.x, extents.z)`, including the plate if present.
4. Add a dish to `FoodAR/Resources/Menu/demo-menu.json`:
   - unique `id`; `modelFile` = exact filename;
   - `targetWidthMeters` = intended largest horizontal footprint of the whole model, in meters (valid range 0.02–1.0);
   - `scaleIsVerified: true` **only** with a real restaurant measurement;
   - `yawDegrees` if it needs turning;
   - `priceMinorUnits` in pence;
   - `ingredients`/`allergens` as arrays only if the restaurant supplied them, otherwise `null`.
   - The dish name and description must describe what the model actually shows.
5. Thumbnail (optional): add `FoodAR/Resources/Assets.xcassets/<name>.imageset/` with a render of the model plus a `Contents.json` like the existing ones, and set `thumbnailAsset` to `<name>`. If there is no thumbnail, set `thumbnailAsset: null`; the UI shows a text fallback.
6. Validate: `MenuRepository.validationIssues(in:)` must return `[]`. A missing model file does not break menu loading: `modelURL(for:)` returns nil, and the AR layer shows its retry/skip fallback for that dish.

## Added 2026-11-28 15:45: Hackathon Bagel

| Field | Value |
|---|---|
| File | `FoodAR/Resources/Models/hackathon-bagel.usdz` (9,232,392 B, byte-identical copy of the owner's `Hackathon bagle.usdz`) |
| Depicts | Half a salt beef bagel with pickles, mustard/mayonnaise and rocket, on its paper |
| Source / licence | Scanned by the project owner with Object Capture at the hackathon. Owned by the project; no third-party licence. |
| Bounds (RealityKit) | 0.142 × 0.060 × 0.077 m (W × H × D), Y-up, bottom at y = 0, metre units; ~25k triangles, 2048-px-class textures |
| Manifest | `targetWidthMeters` 0.142 (scan's own metric footprint), `scaleIsVerified` false (not checked against a ruler), yaw 0 |
| Thumbnail | `hackathon-bagel` (512 px SceneKit render of the model, in Thumbnails/ and the asset catalog) |
| Copy | Description and ingredients are deliberately humorous; the allergen list is kept realistic (wheat, mustard, eggs). |
