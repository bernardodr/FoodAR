# FoodAR — development status (lead-owned; lead is the sole writer)

Kickoff: 2026-11-28 ~13:35 local. **User-confirmed** 3 h budget → feature freeze ~16:05, demo-ready ~16:25.

User decisions: use pancakes + cinnamon bun (café menu); **paid Apple Developer account** (App Clip possible as P1); commit + push checkpoints to `main`.

## Baseline (13:35)

| Item | State |
|---|---|
| Repo | `bernardodr/FoodAR` cloned, branch `main`, **no commits yet**. Shared checkout, no worktrees (cannot branch without a first commit). |
| Xcode | **Not installed — App Store download in progress.** Only Command Line Tools (Swift 6.2.3, macOS SDK). **No iOS build is possible yet.** |
| Logic checks | `swiftc` against the macOS SDK works. Foundation/simd-only files can be type-checked and unit-checked now. |
| iPhone | None connected over USB. Model / iOS version / signing team unknown. |
| Project | `FoodAR.xcodeproj` hand-written (objectVersion 77, **synchronized folder `FoodAR/`** — every file under `FoodAR/` is automatically in the app target; no manual registration). Shared scheme `FoodAR`. Unverified until Xcode is installed. |
| Target | iOS 18.0, iPhone only, portrait, Swift 5 language mode, bundle id `com.bernardodr.FoodAR`, signing Automatic, team unset. |

## Rules for everyone

- Source root: `FoodAR/` (repo-relative). Every file under it is compiled/bundled into the app. **Docs, tests and scripts go OUTSIDE `FoodAR/`** (repo root `Tests/`, `scripts/`, `ASSETS.md`, `DEMO.md`).
- No two workers edit the same file. Edit only your write scope. No commits, no branch switching, no destructive git commands.
- No third-party packages, no network at runtime, no backend.
- Resource filenames are flattened into the bundle root (synchronized folder) — **filenames must be unique** across `FoodAR/`.
- Until Xcode arrives, nobody can compile UIKit/SwiftUI/RealityKit/ARKit iOS code. Write against the **iOS 18 SDK** public APIs carefully; keep pure logic in Foundation/simd-only files so it can be checked with `swiftc` on macOS.

## Ownership

| Owner | Exclusive write scope (under `FoodAR/` unless noted) |
|---|---|
| Lead | `App/`, `Features/Experience/`, `Contracts/`, `FoodAR.xcodeproj/`, Info.plist/build settings, `DEVELOPMENT_STATUS.md`, root `README.md`, `.gitignore` |
| A — AR | `Features/AR/`, `Data/ModelRepository.swift` |
| B — UI | `Features/Menu/`, `Design/` |
| C — Data/Assets | `Models/`, `Data/MenuRepository.swift`, `Resources/Menu/`, `Resources/Models/`, `Resources/Assets.xcassets/`, repo-root `ASSETS.md` |
| D — QA/Demo | repo-root `Tests/`, `scripts/`, `DEMO.md` (read-only everywhere else) |

## Frozen contract (request changes from lead; do not redefine)

### Shared (lead) — `Contracts/ExperienceContracts.swift` (exists)
`ExperienceMode {ar, menuPreview}`, `MenuPreviewReason {userChoice, cameraDenied, arUnsupported, sessionFailed}`, `PlacementState {scanning, ready, placed}`, `TrackingState {normal, limited, interrupted, unavailable}`, `ARSceneEvent {placementChanged(PlacementState), trackingChanged(TrackingState), placementLost, sessionFailed(message:)}`, `ARSceneError {noSurfaceFound, notPlaced, modelFileMissing(String), modelLoadFailed(String), invalidModelBounds(String)}`.

### Data (C) — `Models/`, `Data/MenuRepository.swift`
`Dish` and `RestaurantMenu` exist in `Models/` (field names and order frozen). C adds:

```swift
extension Dish {
    /// Locale-aware currency string using Decimal arithmetic (no Double for money).
    func formattedPrice(currencyCode: String, locale: Locale = .current) -> String
    /// Honest size wording. Unverified: "Illustrative size · approx. 30 cm". Verified: "Actual serving size · 30 cm".
    var sizeLabel: String
    /// originalName only when it differs from name; otherwise nil.
    var displayOriginalName: String?
}

enum MenuRepositoryError: Error, Equatable {
    case manifestNotFound(String)
    case decodingFailed(String)
    case invalidMenu([String])
}

struct MenuRepository {
    init(bundle: Bundle = .main, manifestName: String = "demo-menu")
    /// Decodes + validates. Throws only for fatal problems (missing manifest, bad JSON,
    /// empty menu, duplicate IDs, invalid widths). A missing model FILE is NOT fatal.
    func loadDemoMenu() throws -> RestaurantMenu
    /// URL of the bundled model named exactly `dish.modelFile`; nil if it is not in the bundle.
    func modelURL(for dish: Dish) -> URL?
    static func decode(_ data: Data) throws -> RestaurantMenu
    /// Pure validation, testable on macOS. Empty array = valid.
    static func validationIssues(in menu: RestaurantMenu) -> [String]
}
```
Manifest: `Resources/Menu/demo-menu.json`, menu `id` = `demo-restaurant`.

### AR (A) — `Features/AR/`, `Data/ModelRepository.swift`

```swift
// Data/ModelRepository.swift
@MainActor final class ModelRepository {
    init(modelURL: @escaping (Dish) -> URL?)            // lead passes MenuRepository.modelURL(for:)
    /// Loads (cached template) + normalizes per TrueScale; returns a FRESH clone, not attached to any scene.
    func normalizedEntity(for dish: Dish) async throws -> Entity   // throws ARSceneError
    func preload(_ dishes: [Dish])                       // best-effort background warm-up
    func trimCache(keeping ids: Set<Dish.ID>)            // memory warnings / bounded cache
}

// Features/AR/TrueScale.swift — Foundation + simd ONLY (checked on macOS by D)
enum TrueScale {
    /// Uniform factor = target / max(extentX, extentZ). nil for nonfinite/zero/negative inputs or target.
    static func uniformScaleFactor(extentX: Float, extentZ: Float, targetWidthMeters: Double) -> Float?
    /// Translation that moves bounds (min,max) so horizontal centre is x=0,z=0 and bottom is y=0.
    static func groundingOffset(boundsMin: SIMD3<Float>, boundsMax: SIMD3<Float>) -> SIMD3<Float>
}

// Features/AR/ARSceneController.swift
@MainActor final class ARSceneController {
    static var isSupported: Bool { get }                 // ARWorldTrackingConfiguration.isSupported
    let arView: ARView                                   // created ONCE in init (cameraMode .ar, no auto-config)
    var onEvent: ((ARSceneEvent) -> Void)?
    /// Reticle point in ARView coordinates. Used for the rate-limited readiness raycast. nil = don't probe.
    var reticlePoint: CGPoint?
    private(set) var placementState: PlacementState
    init(modelRepository: ModelRepository)
    func startSession()                                  // run world tracking (horizontal planes); idempotent
    func pauseSession()
    func prepareDish(_ dish: Dish) async throws -> Entity // delegates to ModelRepository; NOT attached
    /// Raycast at `point` (ARView coords). Creates the single world anchor + content root and attaches entity.
    /// Throws .noSurfaceFound (state stays scanning/ready; nothing is placed).
    func place(_ entity: Entity, at point: CGPoint) throws
    /// Replaces the dish child under the SAME anchor/content root. Throws .notPlaced if nothing is placed.
    func replaceDish(with entity: Entity, animated: Bool) throws
    /// Removes the anchor; back to scanning. Does not change selection.
    func clearPlacement()
}

// Features/AR/ARExperienceView.swift
struct ARViewContainer: UIViewRepresentable { let controller: ARSceneController }  // returns controller.arView
```
Notes: the lead never calls `place` while placed (it calls `clearPlacement()` first). If it happens anyway, `place` must remove the old anchor first so anchors never accumulate. `replaceDish` never creates a placement implicitly.

### UI (B) — `Features/Menu/`, `Design/`

```swift
// Features/Menu/DishCard.swift
struct DishCardModel: Equatable {
    let dish: Dish            // the COMMITTED dish (what is on the table)
    let index: Int            // 0-based position of the committed dish
    let count: Int
    let priceText: String
    let sizeText: String
    let isLoading: Bool       // a newer selection is being prepared; keep showing `dish`
    let showsSwipeHint: Bool
    var canGoPrevious: Bool { index > 0 }
    var canGoNext: Bool { index < count - 1 }
}
struct DishCard: View {
    init(model: DishCardModel, onPrevious: @escaping () -> Void, onNext: @escaping () -> Void, onDetails: @escaping () -> Void)
}

// Features/Menu/CameraOverlays.swift
struct RestaurantHeader: View { init(name: String, showsReposition: Bool, onReposition: @escaping () -> Void) }
struct StatusPill: View { init(text: String, showsProgress: Bool = false) }
struct PlacementReticle: View { init(isReady: Bool) }       // purely visual; lead positions it
struct PlaceDishButton: View { init(isEnabled: Bool, action: @escaping () -> Void) }
struct BrowseWithoutARButton: View { init(action: @escaping () -> Void) }
struct DishLoadErrorBanner: View { init(message: String, onRetry: @escaping () -> Void, onSkip: (() -> Void)?) }

// Features/Menu/MenuFallbackView.swift
struct MenuFallbackView: View {
    init(restaurantName: String, notice: String, card: DishCardModel,
         onPrevious: @escaping () -> Void, onNext: @escaping () -> Void, onDetails: @escaping () -> Void,
         onTryAR: (() -> Void)?, onOpenSettings: (() -> Void)?)
}

// Features/Menu/DishDetailsSheet.swift
struct DishDetailsSheet: View { init(dish: Dish, priceText: String, sizeText: String) }

// Design/FoodARTheme.swift + Design/Components.swift
enum FoodARTheme { static let forest, cream, oat, charcoal, secondary: Color }   // + spacing/radius constants
extension View {
    /// Horizontal-dominant swipe; left = next, right = previous. Must not fire from taps.
    func onHorizontalSwipe(threshold: CGFloat = 50, onLeft: @escaping () -> Void, onRight: @escaping () -> Void) -> some View
}
```

### Lead (integration) — `Features/Experience/`
`ExperienceViewModel` (@MainActor, @Observable): single source of truth — committed dish/index, pending request ID, mode, preview reason, placement, tracking, status text, error. Issues monotonically increasing request IDs; after `await prepareDish`, checks the ID is still latest, then calls `replaceDish` and updates metadata synchronously. `FoodARExperienceView` composes ARViewContainer + B's overlays. Reticle centre (global coords, ARView full-screen) is the same point used for raycast/placement.

## Assets (13:35)
Found on disk (user archive, iCloud "dataless" placeholders — must download before copy):
- `pancakes.usdz` 31.9 MB — Apple AR Quick Look gallery sample. Licence for redistribution unconfirmed.
- `cinnamon-bun.usdz` 9.5 MB — received via AirDrop 2024-06-30; source unknown (asking user).
- `cup_saucer_set.usdz` 5.1 MB — Apple gallery; tableware, only usable if it visibly contains a drink.
Source dir: `/Users/danielbe/Documents/old mac docs/Innovation_Ideas/Archive/AR-Demo/AR_ios_carousel/public/models/`

## Gates
- Gate 1 — real first dish on phone: app BUILT + INSTALLED on iPhone 15 Pro 14:43; awaiting user to trust developer profile, then first placement
- Gate 2 — two genuine dishes, matching metadata: data side READY (pancakes + cinnamon bun bundled, manifest validated on macOS); device check pending
- Gate 3 — P0 stable, offline, fallback: pending
- Gate 4 — demo + truthful handoff: pending

## Log
- 13:35 Bootstrap done; project + contracts written; workers A–D launched in parallel (shared checkout).
- 13:50 Lead: `Features/Experience/SelectionSequencer.swift` (pure, Foundation-only), `ExperienceViewModel.swift`, `FoodARExperienceView.swift` written against the frozen contract (uncompiled: no iOS SDK). Background watcher waiting for Xcode install.
- 13:55 Session moved to desktop app; all 4 workers were stopped mid-task and resumed via SendMessage. Xcode download 1.92 GB, ~14 MB/min.
- 14:00 **C done** (verified by lead): `pancakes.usdz` 31.9 MB (Apple sample, MIT-style notice in file) + `cinnamon-bun.usdz` 9.5 MB (Object Capture scan, provenance unknown); `cup_saucer_set` excluded (empty cup). Manifest `demo-menu.json`: "Demo Café", pancakes £9.50 @0.29 m, bun £3.75 @0.095 m, both illustrative. Thumbnails in xcassets. Data typecheck OK. Known cosmetic: pancakes bounds centre is ~4.7 cm off the plate centre (scattered garnish/fork). Models total 41 MB → too big for a 15 MB App Clip as-is.
- 14:10 Usage limit hit; A, B, D stopped mid-task; resumed 14:11 after reset.
- 14:14 **A done**: TrueScale, ModelRepository (LRU-4 normalized templates, fresh clones, grounding shadows), ARSceneController (10 Hz readiness probe w/ 3-miss hysteresis, existingPlane→estimatedPlane raycast, 1 anchor + contentRoot, 0.2 s opacity fade, 1 s/6 s interruption recovery), ARViewContainer. Matches contract (+ nonisolated isSupported).
- 14:15 **B done**: Design/ (theme, Components incl. onHorizontalSwipe, SwipeClassifier) + Features/Menu/ (DishCard, CameraOverlays, MenuFallbackView, DishDetailsSheet, MenuCopy, PreviewFixtures). Lead applied B's notes: no duplicate "Tap to place" pill; `.layoutPriority(1)` on bottom controls.
- 14:15 **D done**: harness 130/130, build.sh, DEMO.md (matrix all UNTESTED, scenarios S1–S12, demo script). Review: no contract mismatches/duplicates/force-unwraps. Device risks: 31.9 MB first load (A1 10 s target), floor planes accepted (presenter must aim at table), post-background relocalization offset (S7).
- 14:16 **Whole-app type-check PASSES** (0 errors, 0 warnings, all 21 files) against Mac Catalyst iOS 18 frameworks — not an iOS SDK build:
  `SDK=$(xcrun --show-sdk-path); find FoodAR -name '*.swift' -print0 | xargs -0 swiftc -typecheck -swift-version 5 -target arm64-apple-ios18.0-macabi -sdk "$SDK" -Fsystem "$SDK/System/iOSSupport/System/Library/Frameworks" -I "$SDK/System/iOSSupport/usr/lib/swift"`
  (with -D DEBUG only `#Preview` fails: PreviewsMacros plugin ships with Xcode.)
- 14:17 Commit f645015 (source checkpoint). Push to GitHub timed out (HTTP 408) — network appears very slow (Xcode download also stalled at ~2.02 GB). Retrying.
- 14:27 Xcode 26.6 installed (iOS 26.5 SDK). User ran xcode-select, licence, runFirstLaunch.
- 14:38 Push to GitHub succeeded (e3fc1d3).
- 14:40 Scheme builds refused: "iOS 26.5 is not installed" (platform component). Started `xcodebuild -downloadPlatform iOS -architectureVariant arm64` in background. Workaround: target build with -sdk iphoneos; actool needs a sim runtime, so Assets.xcassets excluded via EXCLUDED_SOURCE_FILE_NAMES and thumbnails duplicated as loose PNGs in Resources/Thumbnails/. **First real iOS build: BUILD SUCCEEDED, 0 warnings.** Bundle contains binary, demo-menu.json, both USDZ, both PNGs, NSCameraUsageDescription.
- 14:42 User chose Personal Team (Xcode account has no paid team). Signed with automatic signing (team passed on command line, not committed). 14:43 installed on iPhone 15 Pro via devicectl; launch blocked until the user trusts the developer profile. Lead took over `scripts/` from D (D finished): added `scripts/device-run.sh`.
- 14:50 User requests (beyond CLAUDE.md scope, user instruction wins): (1) share button for photo / 5-s clip to social apps; (2) App Clip + QR demo; (3) realistic ingredients/allergens. Lead took ownership of B's CameraOverlays/ShareControls, A's Features/AR additions, C's demo-menu.json (all workers finished).
- 14:55 **Share feature built + launched on iPhone** (untested by hand yet): header Menu (Share Photo / Share 5-Second Clip) → system share sheet (UIActivityViewController + LPLinkMetadata; media only, so Instagram/X/Threads/Reddit extensions qualify). Photo = ARView.snapshot; clip = RealityKit postProcess frames → H.264 .mp4 via AVAssetWriter (AR render only, no UI). Added NSPhotoLibraryAddUsageDescription. Menu data: realistic ingredients + allergens (sample data for fictional café; UI adds "confirm with staff"), cinnamon bun originalName "Kanelbulle". Build 0 warnings; logic checks 130/130.
- Next: App Clip target (needs a PAID team — Xcode currently only has the Personal Team; user asked to add the paid Apple ID).
- 15:00 Café renamed "Maple & Crumb" (user request). **App Clip groundwork**: target `FoodARClip` (product type on-demand-install-capable, same synchronized folder, Config/FoodARClip-Info.plist with NSAppClip, Config/FoodARClip.entitlements parent id via `$(FOODAR_APP_BUNDLE_ID)`), shared scheme with `_XCAppClipURL`, `App/InvocationRouter.swift` + `onContinueUserActivity`. Both targets build unsigned, 0 warnings; Clip bundle 43 MB. **Signing with Personal Team refused by Apple: "Personal development teams … do not support the App Clip capability."** User says a paid membership exists on the same Apple ID but Xcode shows only the Personal Team → user checking enrollment/agreements/refresh. QR + table card in Demo/ (decoded and verified to the invocation URL). Clip not embedded in the app (keeps the main app independent; demo installs the Clip alone).
- 15:08 Café renamed "Lilla Fika" (user: Swedish name); pancakes originalName "Amerikanska pannkakor med blåbär & valnötter"; table card regenerated (QR re-verified). Checks 130/130; rebuilt + relaunched on iPhone.
- 15:20 **liquid-glass branch**: Liquid Glass (iOS 26+ glassEffect, GlassEffectContainer, interactive glass) for overlays, icon/primary buttons, dish card (Maps-style glass panel, adaptive text, sage accent on dark); content surfaces (details sheet, menu preview) stay cream; iOS 18–25 fall back to the classic look. Share + Reposition moved from the top-right header into a labelled thumb-zone PlacedActionBar (≥50 pt, stacks at AX sizes). Build 0 warnings; launched on iPhone 15 Pro (iOS 27.0.1).
- 15:25 Clip recording fixed + verified by user on device: AR view renders bgra10_xr_srgb (553) on iPhone 15 Pro / iOS 27, which the 8-bit-only blit rejected. Frames now converted by a runtime-compiled Metal compute kernel (no Metal toolchain download needed). iOS platform download failed (exit 70); device-run workaround still used.
- 15:35 (liquid-glass) Share menu: "Share <restaurant> · App Clip link" (same URL as the QR; example.com, so recipients get a plain link). New app icon: glass plate + cinnamon bun + AR corners on forest (Branding/make_icon.swift, 1024 master in Branding/ and AppIcon.appiconset); installed via CFBundleIconFiles loose PNGs while actool is blocked. Build 0 warnings, launched.
- 15:47 Added third dish: Hackathon Bagel (owner-scanned salt beef bagel, 9.2 MB, 0.142 m as scanned, £4.04, funny copy, realistic allergens). Checks 133/133; build 0 warnings; launched.
- 16:00 Multiplayer could not be tested: second phone (iPhone 17, iOS 27.2.1) cannot be provisioned with the Personal Team because Xcode 26.6 refuses all device destinations until the 8.5 GB iOS platform component is installed (download failed earlier). Phone 1 reverted to main (123d802, demo build). multiplayer branch kept (f937f2c), untested.
- 16:15 Ratings: DishRating (average/count/source) on Dish (optional, default nil), card star row, details-sheet "Ratings" section with "Sample ratings for this demo" note, validation; demo data source "sample" (not attributed to Google). Checks 133/133; build 0 warnings; launched. Pitch prompt updated accordingly.
