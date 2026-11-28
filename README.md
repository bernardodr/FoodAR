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
| Launch | Opens straight into "Lilla Fika". Asks only for camera access. |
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
| Hackathon Bagel (£4.04) | `hackathon-bagel.usdz` (salt beef bagel, Object Capture scan made by the project owner at the hackathon, 2026-11-28) | 9.2 MB | ~14 cm (as scanned) |

**To add or replace a dish:** drop the `.usdz` into `FoodAR/Resources/Models/`, add an entry to `demo-menu.json` (exact `modelFile` name, honest `targetWidthMeters`, `scaleIsVerified: false` unless restaurant-measured), and optionally a thumbnail imageset with the same name as `thumbnailAsset`. Then run `scripts/run-logic-checks.sh`. Full details, measured bounds and licence notes are in [ASSETS.md](ASSETS.md).

**Licences:** fine for this local demo. Confirm the Apple sample's terms and the cinnamon bun's source before any public release.

## Demo

The 60–90 s script, fallback sequence and pre-demo checklist are in [DEMO.md](DEMO.md). In short: well-lit table, aim at the **table, not the floor**, place the pancakes, walk around them, swipe to the bun ("same spot, different portion size"), and say that sizes are illustrative.

## App Clip + QR demo (needs a paid developer team)

Target `FoodARClip` (bundle id `<app id>.Clip`) compiles the same sources as the app, so the Clip opens straight into the same camera screen. `InvocationRouter` accepts `https://example.com/foodar/r/demo-restaurant`; any other URL also opens the bundled menu, and nothing is fetched. Personal (free) teams can't sign App Clips; Apple's signing service refuses them.

1. Delete the full **FoodAR** app from the iPhone. If the full app is installed, iOS opens it instead of showing the App Clip card.
2. Build and install the Clip with your paid team. If another team already owns the default bundle id, set `BUNDLE_BASE`:
   `TEAM_ID=<paid team id> TARGET=FoodARClip scripts/device-run.sh`
3. On the iPhone, open **Settings → Developer → App Clips Testing → Local Experiences → Register Local Experience**:
   - URL prefix: `https://example.com/foodar/r/demo-restaurant`
   - Bundle ID: the Clip's bundle id (e.g. `com.bernardodr.FoodAR.Clip`)
   - Title: `See our food in 3D`; subtitle: `Explore the menu at your table.`; action: **Open**
4. Show or print [Demo/foodar-table-card.png](Demo/foodar-table-card.png) (or the bare [QR](Demo/foodar-appclip-qr.png)) and scan it with the Camera app or Code Scanner. The real App Clip card appears; tap **Open**.

Be honest in the demo: this is a **locally registered experience on a prepared phone**. The Clip is already cached, so it opens instantly. A public rollout needs App Store Connect configuration and a real domain, and a first-time scan would include a download.

## Known limitations

- **Not built or device-tested yet** (see status above).
- The pancakes load first at 31.9 MB, which may miss the "first dish within 10 s" target. Swap the two entries in the manifest if it's slow.
- The pancakes' bounds include scattered berries and the fork, so the plate sits about 5 cm off the anchor point.
- Any horizontal plane can be chosen, including the floor; the user confirms placement with a tap.
- App Clip target exists and builds, but **is not signed or tested yet** (needs a paid Apple Developer team; see below). No table-marker recognition. The Clip carries all 41 MB of models, which is fine for a locally registered demo but above Apple's size budget for public QR/NFC App Clips.
