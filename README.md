# FoodAR

**See it before you order.** A native iPhone app that puts true-scale 3D dishes on a real restaurant table. Scan, place, swipe through the menu, then order with the waiter as usual.

> **Current status (2026-11-28 14:20): source complete, NOT yet built or run.**
> The whole app type-checks against the Mac Catalyst iOS 18 frameworks and 130/130 pure-logic checks pass on macOS.
> Xcode is still installing on the build Mac, so there has been **no iOS build, no simulator run and no iPhone test yet**. Every AR behaviour below is implemented but **unverified**. See [DEMO.md](DEMO.md) for the acceptance matrix (all rows UNTESTED).

## Build and run

Requirements: Xcode 16 or later (iOS 18 SDK), an iPhone with ARKit running iOS 18+, and an Apple Developer team for signing.

1. Open `FoodAR.xcodeproj` and select the shared scheme **FoodAR**.
2. Target → Signing & Capabilities → choose your **Team**. The bundle id is `com.bernardodr.FoodAR`; change it if it collides.
3. Connect the iPhone, trust the Mac, enable Developer Mode, then **Run**.

Command-line checks:

```sh
scripts/run-logic-checks.sh            # pure logic on macOS (no Xcode needed)
scripts/run-logic-checks.sh --strict   # final gate: skipped groups fail
scripts/build.sh                       # simulator compile (needs Xcode)
```

The project uses a **synchronized folder**: every file under `FoodAR/` is automatically in the app target. Keep docs, tests and scripts outside `FoodAR/`. Resource filenames must be unique, because they are flattened into the bundle.

## What's in it

| Area | Implementation |
|---|---|
| Launch | Opens straight into "Demo Café". Asks only for camera access. |
| AR | One `ARView` and world-tracking session, horizontal planes. A centred reticle raycasts about 10×/s (existing plane first, estimated plane only when tracking is normal). Tap or **Tap to place** creates one world anchor. |
| TrueScale | Each model is uniformly scaled so its largest horizontal footprint equals `targetWidthMeters`, centred, with its bottom at table height. No pinch-to-resize. Sizes are labelled **Illustrative** unless `scaleIsVerified`. |
| Browsing | Swipe the card or the camera view, or use ‹ › arrows. The latest selection wins: the old dish and its label stay until the new model is ready, then both swap together on the same anchor. |
| Recovery | Reposition button; limited tracking shows "Move your phone slowly"; an interrupted or backgrounded session re-shows the dish once tracking is normal, or asks for a new placement. A model that fails to load shows Retry/Skip. |
| Fallback | Camera denied, unsupported device, simulator or user choice → **Menu preview** (thumbnails rendered from the real models) with the same dish card. |
| Details | Sheet with description, ingredients and allergens. Missing allergen data reads "Allergen information not provided. Ask restaurant staff." |

Architecture: `ExperienceViewModel` (single source of truth, selection request IDs) → `ARSceneController` (ARView, session, anchor, swaps) + `ModelRepository` (USDZ loading, normalization, cache) + SwiftUI views in `Features/Menu`. Shared types are in `Contracts/`; ownership and frozen signatures are in [DEVELOPMENT_STATUS.md](DEVELOPMENT_STATUS.md).

## Menu and assets

The menu is `FoodAR/Resources/Menu/demo-menu.json`, which is local and offline:

| Dish | Model | Size on disk | Illustrative width |
|---|---|---|---|
| Blueberry & Walnut Pancakes (£9.50) | `pancakes.usdz` (Apple AR Quick Look sample) | 31.9 MB | ~29 cm incl. garnish |
| Cinnamon Bun (£3.75) | `cinnamon-bun.usdz` (Object Capture scan, source unconfirmed) | 9.5 MB | ~9.5 cm |

**To add or replace a dish:** drop the `.usdz` into `FoodAR/Resources/Models/`, add an entry to `demo-menu.json` (exact `modelFile` name, honest `targetWidthMeters`, `scaleIsVerified: false` unless restaurant-measured), and optionally a thumbnail imageset with the same name as `thumbnailAsset`. Then run `scripts/run-logic-checks.sh`. Full details, measured bounds and licence notes are in [ASSETS.md](ASSETS.md).

**Licences:** fine for this local demo. Confirm the Apple sample's terms and the cinnamon bun's source before any public release.

## Demo

The 60–90 s script, fallback sequence and pre-demo checklist are in [DEMO.md](DEMO.md). In short: well-lit table, aim at the **table, not the floor**, place the pancakes, walk around them, swipe to the bun ("same spot, different portion size"), and say that sizes are illustrative.

## Known limitations

- **Not built or device-tested yet** (see status above).
- Only two dishes; the spec prefers three.
- The pancakes load first at 31.9 MB, which may miss the "first dish within 10 s" target. Swap the two entries in the manifest if it's slow.
- The pancakes' bounds include scattered berries and the fork, so the plate sits about 5 cm off the anchor point.
- Any horizontal plane can be chosen, including the floor; the user confirms placement with a tap.
- No App Clip or QR launch, and no table-marker recognition (P1, not started). The bundled models (41 MB) exceed a typical App Clip size budget.
