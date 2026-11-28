# FoodAR — AGENTS.md

> **Execution specification:** read this file once, then build. The lead agent must use parallel sub-agents where supported. This document contains the complete product, design, technical, and demo requirements; no separate brief is needed.

**Audience:** Lead coding agent and parallel iOS implementation sub-agents  
**Target:** A polished, working iPhone demo within approximately 3 hours  
**Product:** FoodAR  
**Tagline:** See it before you order.  
**Priority:** Real AR, a beautiful camera-first experience, and demo reliability over feature breadth.

---

## 0. Instructions to the coding agent

You are the lead iOS engineer and product-minded UI designer for FoodAR. Build the actual runnable application, not just a plan, static prototype, or web mock-up. Work autonomously within the hackathon scope. Follow the mandatory delegation and integration protocol in §0A before launching implementation workstreams. Make pragmatic decisions when details are missing and report assumptions and any blockers. Do not wait for approval on reversible implementation decisions.

1. Inspect the existing repository, local assets, Xcode version, available SDKs, and build configuration before changing anything. If an existing native app is suitable, build on it; if the repo is empty, create a native SwiftUI iOS application named FoodAR. Preserve unrelated work and avoid destructive operations. Use a project structure that opens and runs in Xcode; if generating an Xcode project, include the generated project or documented reproducible generation steps.
2. Delegate the asset inventory and manifest work to agent C immediately after bootstrap. Find any provided USDZ food models, thumbnails and marker art immediately. Inventory sizes, filenames, target membership and any known real-world measurements. Do not block implementation on finding assets: create the menu/AR pipeline using available assets or clearly labelled development placeholders, then replace them with real food models as supplied. Do not claim placeholders are photorealistic restaurant scans.
3. Implement P0 in small working increments, compiling after each meaningful change. Prioritize a real-device launch and one correctly placed model before styling or adding an App Clip. Use local tools and the installed SDK's actual signatures; the pseudocode below is guidance, not guaranteed drop-in code.
4. Use native frameworks and avoid adding packages, a backend, API keys, paid services or network dependencies. No React Native migration, unless an existing project makes this clearly faster and the native AR flow can still be delivered on time. Do not introduce architecture for hypothetical future functionality.
5. Perform a clean build, run on a physical iPhone when access/signing permits, and exercise the acceptance checklist. A simulator build is useful for UI but does not verify world tracking. Never report unperformed device tests as passed.
6. Leave a short README with build/run commands, asset replacement instructions, demo procedure, what actually works, test results, and remaining limitations. At each checkpoint, keep the main app runnable. If a stretch feature breaks it, revert only that feature or isolate it.
7. Do not spend time inventing branding, restaurant-management features or production infrastructure beyond the designs and requirements here. Do not claim a public QR launch is live unless it has actually been deployed and tested. Use a local sample menu and offline demo by default.

## 0A. Mandatory multi-agent execution protocol

**Start by delegating implementation, not by writing a new plan.** The agent reading this document is the lead/coordinator. Use your local coding environment's actual sub-agent/task delegation capability. The names below are roles, not assumptions about a particular agent framework. Launch the four workstreams concurrently once the short bootstrap is complete; if concurrency or sub-agents are not available, follow the same ownership order in a single agent and report that limitation. Aim for four workers plus a hands-on lead, not a large team that spends the demo window coordinating.

### 0A.1 Lead/coordinator: first 5–10 minutes

- Inspect `git status`, existing app/project, installed Xcode/SDK, available device and signing, and all supplied assets. Preserve existing user changes. Establish a baseline build or record the exact blocker. Do not wait for a successful device install to begin independent source work.
- Establish the target, root folder and shared type/API contract below; create minimal compiling stubs for worker-owned components as needed. Use the existing Xcode project's conventions. If there is no project, create the smallest native SwiftUI iOS project; use a project generator only if already available and reproducible. Lead alone owns project metadata and target membership; do not ask every worker to generate its own project.
- Create `DEVELOPMENT_STATUS.md` with time remaining, baseline, file ownership, actual agreed signatures, asset availability, and P0/P1 gates. This is a brief handoff log, not another planning document. Lead is the sole writer. Tell each worker the agreed project path, deployment target and interface signatures.
- Launch **AR**, **UI**, **Data/Assets**, and **QA/Demo** in parallel with explicit write scopes and deliverables from the following table. Include the relevant sections of this document in each assignment. Continue building the app shell and integration while they work. If worker capacity is limited, launch AR and UI first, and assign data/QA to the lead or the next available worker.

### 0A.2 Workstreams and ownership

Paths are relative to the app's source root unless noted. Adapt names to the existing repo once at bootstrap, then keep boundaries stable. No two agents edit the same files concurrently.

| Owner | Exclusive write scope | Build now / deliverables |
|---|---|---|
| **Lead / Integration** | `App/`, `Features/Experience/`, shared `Contracts/` if needed, Xcode project/workspace and scheme metadata, entitlements/Info.plist/build configuration, `DEVELOPMENT_STATUS.md`, root `README.md` | App entry, shared view model, permission/mode routing, integration of menu + camera + overlay, request-token coordination, build and device deployment. Integrate worker handoffs as soon as ready. |
| **A — AR / RealityKit** | `Features/AR/`, `Data/ModelRepository.swift`, AR-specific tests with uniquely named files | One stable ARView/session, reticle raycast, horizontal placement, persistent world anchor, normalized USDZ loading/caching, dish swapping, reposition, tracking and interruption handling. Return explicit placement/swap result. First model on table is the critical path. |
| **B — UI / Experience design** | `Features/Menu/`, `Design/`, UI-specific tests with uniquely named files | Premium dish card and camera overlays, swipe/arrow controls, status pills, loading, preview/fallback view, accessibility, SwiftUI previews using fixture data. Build from agreed inputs/actions while AR agent works. No independent AR controller or selection state. |
| **C — Menu / Assets** | `Models/`, `Data/MenuRepository.swift`, `Resources/Menu/`, `Resources/Models/`, `Resources/Assets.xcassets/` (or agreed existing asset path), `ASSETS.md`, data-specific tests | Inventory supplied assets, local Codable manifest, model/thumbnail lookup, validation, licence/source notes, intended footprint and orientation. Provide the smallest valid menu early. Use two or three real dishes if available; never silently fake or mislabel assets. Notify lead immediately if food models are missing. |
| **D — QA / Demo** | `Tests/` integration/fixture files not owned by other workers; `DEMO.md`, optional `scripts/` verification utilities | Establish smoke-test and acceptance matrix, build commands, offline/device checks and demo script. Prepare manual scenarios for rapid swipes, same anchor, missing assets, denied camera and simulator fallback. Read/review implementation for failures; report issues to owners rather than editing their source. Lead controls physical iPhone deployment. |

App Clip and image-marker work are intentionally **not initial workstreams**. After P0 is integrated and stable on the phone (or a concrete signing/device blocker is recorded), lead may delegate one freed worker to optional QR/Clip setup or marker support. Explicitly transfer file ownership before doing so. Prefer one stretch feature that genuinely works rather than two half-finished ones. No new backend, OCR, restaurant dashboard, package, or online model service.

### 0A.3 Shared interfaces: settle before workers start

This is a small API boundary, not a mandate for enterprise architecture. Lead must freeze the concrete signatures in `DEVELOPMENT_STATUS.md` at kickoff; workers may request a change but must not independently redefine shared types. Use native Swift types; exact signatures may be adjusted to the local SDK. Below are the intended boundaries and an example contract.

- **Data → experience:** `RestaurantMenu`, `Dish` and `MenuRepository.loadDemoMenu()` return a validated menu (or a recoverable error). `Dish` has a stable ID and the fields in §5. Use immutable value types and Codable. Provide `Bundle` injection/default appropriate to app or Clip. Model lookup uses the manifest's filename, not a name guessed by the UI. Lead may supply initial stubs for these types; agent C becomes owner after handoff.
- **Experience → UI:** a single lead-owned observable view model exposes committed dish, current index, dish count, pending selection/loading, mode, placement state, tracking guidance, and error/fallback availability. UI receives these as values plus closures (`onPrevious`, `onNext`, `onPlace`, `onReposition`, `onBrowseWithoutAR`, `onRetry`); it does not load models or manage a second selection. A simple `DishCard` with a view-state input is enough; do not create a parallel navigation stack. AR overlay placement point must be the same point used for raycasting, in ARView coordinates.
- **Experience → AR:** one stable, main-actor scene controller provides an ARView bridge (`UIViewRepresentable`), session support/start/pause, a prepare/load-and-place path for the first model, a swap method, and a reposition method. It reports ready/scanning/placed, tracking and recoverable errors back to the lead-owned view model. ModelRepository (agent A) loads actual USDZ entities; agent C provides filenames and calibration metadata, not RealityKit scene state.
- **Asynchronous transaction:** lead issues a monotonically increasing selection request ID. AR loads and normalizes an entity without attaching it; before committing, validate that the request is still latest. Commit the child and corresponding dish metadata together on the main actor, without a suspension between them. The old model and metadata remain visible while loading. On failure, keep the last committed selection, show retry/skip/fallback; never show the new label against the old dish. Reposition, mode changes and teardown invalidate stale operations. No new session or anchor for ordinary swipes.
- **UI and testing independence:** UI can use a small fixture menu and fake placement states in SwiftUI previews; QA can test pure menu and selection logic before real models arrive. Fixture state must not be presented as live AR in the shipped demo. Agent C must not rename model files after the agreed manifest is delivered without notifying lead.

Example interface sketch (guidance; not complete code):

```swift
// Lead-owned shared state types; C owns the concrete Codable menu models.
enum ExperienceMode { case ar, menuPreview }
enum PlacementState { case scanning, ready, placed }
enum TrackingState { case normal, limited, interrupted, unavailable }

// A owns the actual implementation, Lead owns the call sites and request IDs.
@MainActor protocol DishSceneCommands {
    func prepareDish(_ dish: Dish) async throws -> Entity
    func commitPreparedDish(_ entity: Entity) // synchronous; same placed anchor
    func placePreparedDish(_ entity: Entity, at point: CGPoint) throws
    func clearPlacement()
    func pause()
}
// A also provides state callbacks and a stable ARView/UIViewRepresentable.
// These are agreed separately at bootstrap; verify SDK support and imports.
// Lead checks requestID after await, then calls commit and updates metadata
// synchronously on the main actor. No worker should create duplicate state.
```

If an existing architecture uses a different but equivalent approach, retain it rather than rewrite it. A failed placement must leave the system scanning/ready; a swap must require a valid placement, not create one implicitly. The specific protocol above is optional; the ownership and atomic commit behavior are mandatory.

### 0A.4 Individual assignment prompts (dispatch concurrently)

**A — AR engineer:** “Implement the real tabletop AR pipeline in your owned files, following §§3, 5, 7 and 9. Use the agreed signatures. Prioritize single-model placement first; then normalization, same-anchor swaps, loading and recovery. Check installed SDK APIs. Do not edit app entry, project settings, shared types or the UI. Report exact files, how to integrate, build/device limitations, and whether each AR acceptance case was actually tested. Send the lead your first working placement implementation as soon as ready.”

**B — UI engineer:** “Implement the production-quality SwiftUI menu and camera overlays described in §§3–4. Keep the camera dominant; use cream/forest colours, compact dish panel, arrows plus swipe, clear status and non-AR fallback. Use supplied state/actions, fixture previews and native accessibility. No accounts, tab bars or separate app-level navigation. Do not edit AR, data, project files or shared view model. Hand over a working composable view early; polish it without changing interfaces.”

**C — data/assets engineer:** “Immediately find all local food models and thumbnails; tell the lead which usable models exist and which are missing. Build the Codable local menu and repository per §5, using actual model filenames, matching names and clear scale confidence. Validate and document dimensions, file size, orientation and source/licence. Bundle what is available with no runtime network. If genuine assets are missing, provide a clearly labelled dev fixture and flag the blocker immediately. Do not generate fake photorealistic claims or edit scene/UI/project configuration. Tell lead the resources requiring target membership.”

**D — QA/demo engineer:** “Independently prepare the high-value smoke tests, pure-logic tests where useful, demo script and fallback steps from §§7, 9, 10. Review the integrated changes as soon as available, using read-only inspection for source outside your scope. Use separate build output directories, no concurrent device installs, and report exact commands, passes/fails/untested scenarios. Prioritize the two-model live AR journey, stable anchor, correctly matching labels, offline behavior and failure recovery. Do not mark simulator tests as AR proof. Send defects to their owners immediately.”

### 0A.5 Coordination and conflict rules

- Prefer the coding environment's native isolated sub-agent workspaces/worktrees if available. Otherwise use the shared checkout with the exclusive file scopes above. Do not create concurrent commits to the same branch/index, switch the shared working branch, overwrite another worker's edits, or run destructive Git commands. Lead integrates isolated patches/commits in small increments, reviewing diffs and respecting existing uncommitted work. If independent worktrees are used, lead merges/cherry-picks only owned changes and resolves conflicts; worker results do not count as integrated until present in the main working tree.
- Share interface definitions and initial stubs first, then implement in parallel. Register new source and resource files with the correct target once per lead-owned project update (check whether the Xcode project uses synchronized folders). Avoid duplicate declarations, duplicate asset bundles, accidental target membership and target-specific imports in shared sources.
- Lead alone owns project-level `xcodebuild` integration and the physical phone. Workers can compile their own isolated worktree/fixtures or run read-only SDK checks, using unique `-derivedDataPath` locations if building concurrently. No parallel Xcode device installs, simulator resets or signing mutations. If a shared-checkout compile is unstable during concurrent edits, lead runs the next integrated build after handoffs.
- Every worker returns: owned changed files or isolated patch reference; callable interface; actual build/test results (or reason untested); remaining defects/blockers; next integration action. Report partial working code early rather than holding it until every enhancement is done. Lead updates the status log and assigns bugs only to their current owners. Worker completion is not product completion.
- If a worker stalls, lead narrows the task or reassigns ownership after stopping that worker; no duplicated implementation in parallel. Avoid long research loops. Prefer direct SDK checks, a minimal implementation and empirical testing on the available device. No waiting for optional assets or App Clip setup to start AR/UI work.
- Time is a hard constraint. Stop stretch work when it threatens the P0 gate. If remaining time is less than 90 minutes, use three streams (AR, UI, Data) and lead performs QA. If less than 45 minutes, integrate the existing working code, use two food models, simplify polish, and focus exclusively on a reliable live demo. Never sacrifice correctness for a claim that a feature exists.

## 1. Product vision

FoodAR is a visual layer on top of a restaurant's existing menu. Diners scan a table card, see food in AR at its intended serving size, swipe through dishes, and order with the waiter as usual. No account, app-store download requirement in the intended App Clip experience, registration, ordering or payment system.

### User problem

Text menus can be hard to interpret when written in an unfamiliar language, when dish names or ingredients are unfamiliar, or when portion sizes are ambiguous. Photographs help with appearance but not the physical scale or spatial presence of a dish. FoodAR lets the diner decide with their eyes by placing a true-to-scale representation directly on the table.

### Value proposition

- **See:** Understand what an unfamiliar dish looks like.
- **Compare:** Browse actual relative serving sizes, not arbitrary zoomed-in pictures.
- **Choose:** Find a meal without leaving the restaurant's existing ordering experience.
- **Access:** A single restaurant-specific App Clip invocation, with no account or full-app installation in the eventual production experience.

Business model: the restaurant pays for the service, the diner uses it for free. No business-side tools or monetization are to be implemented today.

### Hero moment

A realistic dish appears on a real table. The diner walks the camera around it, then swipes to another dish that occupies the same physical location at its own scale. The transition must make it obvious this is live AR, not a still image or video.

## 2. Scope and priorities

| Priority | Feature | Definition of done |
|---|---|---|
| P0 | Runnable native iPhone app | Opens directly to demo restaurant; no login, onboarding carousel or dead-end landing page. |
| P0 | Local menu and assets | Three distinct food models preferred; minimum two genuine models for a meaningful swipe demo. Data and assets load offline. |
| P0 | Real tabletop AR | Horizontal surface detection, user-confirmed or reliable automatic placement, persistent world anchor. |
| P0 | Swipe browsing | Previous/next controls and horizontal swipe; one dish visible at a time; same physical placement; name/price/content match the visible dish. |
| P0 | TrueScale | Meter-based normalization per asset; no pinch-to-resize; illustrative measurements explicitly labelled. |
| P0 | Premium UI | Live camera dominates, quiet restaurant name, compact bottom dish card, subtle guidance, accessible touch targets. |
| P0 | Error handling | Camera denial, unsupported device, missing/corrupt asset, failed raycast, session interruption; usable local menu/photo fallback. |
| P0 | Demo readiness | Build succeeds; real-device verification where available; README and offline fallback. |
| P1 | Table marker recognition | Known flat printed card triggers an initial world placement, with normal plane detection always available. |
| P1 | App Clip and local QR launch | Shared UI/AR code; signed Clip runs on prepared iPhone; test invocation URL and register local experience. |
| P1 | Ingredients, original dish name, shortlist | Compact optional detail sheet; local state only. |
| P1 | Interactive non-AR 3D preview | Use if practical; static bundled photos or a simple menu remain P0 fallback. |
| P2 | Automatic locale switching, compare mode, remote asset delivery, production invocation | Document only. Implement only if all core and demo tests already pass. |

**Stop rule:** if only 30 minutes remain, freeze feature development. Use the working native build, test on the demo phone, and rehearse. A reliable native AR demo is more valuable than an unfinished App Clip.

**Explicit non-goals:** restaurant onboarding, model capture/upload, OCR or live menu translation, AI generation, cloud database, authentication, menu search across restaurants, ordering, payment, reviews, analytics, persistent user profiles, cross-platform support, and AR multi-user networking.

## 3. Intended customer experience

### 3.1 Entry / table marker

Production concept: a small flat card on a table carries a QR code and optionally an NFC tag. The invocation URL identifies the restaurant, e.g. `https://example.com/foodar/r/demo-restaurant` (reserved example domain, not a live service). The iPhone presents the native App Clip card, and the diner taps Open. The experience should not ask which restaurant they are in.

Hackathon default: launch a preinstalled native app into the bundled demo restaurant. An optional App Clip will use the exact same screen. Do not build an imitation of Apple's launch card inside the app or label a static launch mock as a working Clip.

### 3.2 Main AR screen — initial state

- Immediately show the restaurant name and live rear-camera view (after permission). Request only camera access, with `NSCameraUsageDescription`: `FoodAR uses your camera to show dishes at their serving size on your table.`
- Display a compact guidance pill: “Point your camera at the table” / “Move your phone slowly”. Show a centered, subtle placement reticle above the bottom panel, not a full screen tutorial.
- Show the first dish's name and price while scanning. Use a small status indication until the model is placed. Do not say “Actual size” before placement or if the source dimensions are unverified.
- Prefer a reliable single-tap placement: after a valid horizontal raycast, show “Tap to place”. If automatic placement is implemented, it must happen only after a stable valid tabletop hit and must not accidentally lock onto the floor. Marker-based placement can be automatic. A visible reticle + tap is acceptable for MVP and likely more reliable in a noisy venue.
- Show “Browse without AR” as a low-prominence fallback action, and expose an accessible placement action (not just a tap on the camera).

### 3.3 Placed / browsing state

- Display one realistic dish on the table. A short haptic confirms first placement. The first swipe hint disappears after use.
- The user can look around the object by moving the phone, not by spinning or scaling the object in AR.
- Swipe left for next and right for previous on the dish panel and, if reliable, on the non-control camera viewport. Keep arrow buttons as accessible alternatives. Never trigger a swipe from a tap on a button or from a vertical details-sheet gesture.
- On selection, keep the placement anchor fixed, replace only the dish child, and crossfade/dissolve or use a quick unobtrusive swap. Maintain the old dish and old metadata until the new one is ready; show a small loading indicator, then commit new content together. No camera reset, white flash or repositioning.
- Make navigation bounded: disable previous on first and next on last. Show `1 of 3` and page dots. A swipe threshold around 45–60 pt and horizontal dominance are suggested; avoid accidental page changes.
- Provide a small “Reposition” button that clears the current placement and returns to scanning without changing the chosen dish. Do not allow pinch scaling, dragging, or gratuitous rotation in AR mode.
- If tracking is limited, show “Move your phone slowly” and recover without discarding the dish where possible. Never create duplicate models on relocalization.

### 3.4 Details / decision

P0: name, local price, short plain-language description, original menu name when different, category and size confidence indicator. The user does not need to leave AR to read the core information.

P1: Tapping a clear “Ingredients & details” affordance opens a short SwiftUI sheet (medium/large detents if supported) with original name, known ingredients, known allergens and optional notes. Keep the user's current selection and placement when dismissed. Allergens must be restaurant-provided; if unavailable, explicitly say “Allergen information not provided. Ask restaurant staff.” Do not infer dietary suitability or represent this as verified allergy advice. Do not imply that a dish is allergen-free.

P1: A heart icon toggles an in-memory shortlist. A small header count opens a sheet with names and prices. No checkout, account or persistence needed. The action is “Show waiter” in concept only; never imply an order is submitted.

## 4. Visual design specification

**Direction:** Apple Camera's unobtrusive overlays + premium hospitality + the calm, restrained visual language of Airbnb. Not a sci-fi AR app. The food and restaurant are the heroes. Do not create an oversized FoodAR brand header or cover the camera with instructions.

### Colors and typography

| Token | Value | Usage |
|---|---|---|
| Forest | `#344B38` | Primary action, selection, small brand accent |
| Cream | `#F6F4EC` | Dish card and detail surfaces |
| Oat | `#C6A786` | Subtle accent, never low-contrast body text |
| Charcoal | `#242824` | Primary copy on cream |
| Secondary | `#62685E` | Secondary copy on cream |
| White | `#FFFFFF` | Camera overlay icons on sufficiently dark translucent backgrounds |

Use SF Pro / native system typography. Suggested sizes: title 24–28 pt semibold; price 21–24 pt semibold, monospaced digits where helpful; description 14–16 pt regular; category/metadata 11–12 pt semibold. An optional restrained serif display title is acceptable if it remains legible. Support Dynamic Type without truncating important dish names or prices. Use 8/12/16/24 pt spacing; 24–28 pt card corner radius; 44×44 pt minimum touch targets. Dark camera overlays with contrast-aware backgrounds, never white text directly on arbitrary camera content without backing. Make the design work in both appearances or intentionally use the cream surface in both modes with explicit contrast.

### Screen anatomy (portrait, schematic)

```text
┌────────────────────────────────┐
│         iOS status bar         │
│  [ Demo Restaurant ]     [◎]   │  Restaurant context + reposition
│                                │
│                                │
│       LIVE CAMERA VIEW         │
│                                │
│    [ real-world 3D dish ]      │  Object is in the AR scene,
│                                │  NOT a SwiftUI overlay
│                                │
│      [ Serving size preview ]  │  Small status/hint if needed
│ ┌────────────────────────────┐ │
│ │ MAINS              2 of 3  │ │
│ │ Burrata Tagliatelle  £14   │ │
│ │ Fresh pasta, cherry        │ │
│ │ tomatoes, burrata & basil. │ │
│ │ [Size indicator]       [♡] │ │  Heart optional P1
│ │  [‹]       ● ● ○       [›] │ │
│ │       Swipe to explore     │ │  First-use hint only
│ └────────────────────────────┘ │
│          Home indicator        │
└────────────────────────────────┘
```

The camera runs edge to edge, beneath safe areas. Overlay controls respect safe areas. Bottom card floats with ~12–16 pt side margins; aim to occupy about 25–30% of the display at standard text sizes, not a fixed height that clips larger text. Use a solid or nearly opaque cream card with subtle shadow/material, not a collection of stacked widgets. Reticle sits at the center of the available camera area above the card; convert that actual screen coordinate into ARView coordinates when raycasting. Keep the real dish visually unobstructed. No tab bar, onboarding carousel, hamburger menu, promotional banners or payment buttons.

### Interaction polish

- One subtle haptic on placement and committed dish changes; no continuous vibration.
- ~180–250 ms UI transition where it does not introduce latency. A direct swap is better than a fragile 3D animation. Respect Reduce Motion.
- SF Symbols for arrows, info, reposition, heart, camera/AR toggle. Label each action for VoiceOver. Expose selected dish, price, position in list and size confidence; announce meaningful selection changes, not every frame.
- Keep status text calm: “Finding your table…”, “Tap to place”, “Move your phone slowly”, “Preparing dish…”, “Browse without AR”. Avoid repeated toasts or modal alerts for transient tracking.
- Do not block navigation on an indefinite loading screen. Show retry/skip or non-AR menu if an asset fails.

## 5. Architecture and implementation

### Stack

- Swift + SwiftUI, UIKit bridge using `UIViewRepresentable`, RealityKit `ARView` for iPhone, ARKit `ARWorldTrackingConfiguration`, AVFoundation permission status as needed, Foundation and UIKit haptics.
- Choose a deployment target based on the actual demo iPhone and installed SDK; iOS 17+ is a reasonable default if the device supports it. Prefer SDK-compatible public APIs. Avoid visionOS-only ARKit APIs or assuming newer RealityView APIs are available on the chosen iOS target.
- No third-party dependencies required. The full app and optional App Clip share source and resources via target membership or a simple shared module. Avoid duplicating business logic.

Suggested organization (adapt to existing project conventions):

```text
FoodAR/
  App/
    FoodARApp.swift
    InvocationRouter.swift
  Models/
    RestaurantMenu.swift
    Dish.swift
  Data/
    MenuRepository.swift
    ModelRepository.swift
  Features/
    Experience/
      FoodARExperienceView.swift
      ExperienceViewModel.swift
    AR/
      ARExperienceView.swift
      ARSceneController.swift
      DishPlacement.swift
      ModelNormalizer.swift
    Menu/
      DishCard.swift
      DishDetailsSheet.swift
      MenuFallbackView.swift
      ShortlistSheet.swift          # optional
  Design/
    FoodARTheme.swift
    Components.swift
  Resources/
    Menu/demo-menu.json
    Models/*.usdz
    Assets.xcassets/                # thumbnails, icon, optional AR reference image
FoodARClip/                         # optional
Tests/                             # pure logic tests where practical
README.md
```

Use a single source of truth for selected dish, committed dish, placement, status and mode. `ExperienceViewModel` owns presentation state; `ARSceneController` owns the ARView/session, persistent anchor, model instances and placement behavior. Keep scene mutation on the main actor. Avoid a new ARView or session being created on every SwiftUI update. A stable controller or representable coordinator retains the scene and handles delegate callbacks. Use cancellation / a monotonically increasing request token when model loading is asynchronous. No unnecessary global singletons or generic repository frameworks.

Suggested state dimensions (orthogonal where needed):

```swift
// Conceptual; adapt to deployment target and SDK.
enum ExperienceMode { case ar, menuPreview }
enum PlacementState { case scanning, ready, placed }
enum TrackingState { case normal, limited, interrupted, unavailable }
// Also track loading/error state, pendingDishID, displayedDishID, and camera permission.
```

State behavior: initial → permission/support check → scanning → ready → placed. Switching dishes never resets placement. Reposition clears the anchor and returns to scanning. Denial/unsupported/terminal failure enters menu preview. Background/interruption pauses or recovers the session appropriately; if world tracking cannot recover, request a fresh placement, not a silent object at an arbitrary location.

### Data contract

Use a local Codable JSON manifest, loaded from the correct bundle in each target. Validate IDs, required fields and resource availability; avoid force unwraps. This is example content, not a real restaurant menu. Substitute actual assets and their corresponding descriptions as soon as provided.

```json
{
  "id": "demo-restaurant",
  "name": "Demo Restaurant",
  "currencyCode": "GBP",
  "dishes": [
    {
      "id": "pizza",
      "name": "Margherita Pizza",
      "originalName": "Pizza Margherita",
      "category": "Mains",
      "description": "Tomato, mozzarella and fresh basil on a thin pizza base.",
      "priceMinorUnits": 1200,
      "modelFile": "pizza.usdz",
      "thumbnailAsset": "pizza",
      "targetWidthMeters": 0.30,
      "scaleIsVerified": false,
      "yawDegrees": 0,
      "ingredients": null,
      "allergens": null
    },
    {
      "id": "pasta",
      "name": "Burrata Tagliatelle",
      "originalName": "Tagliatelle alla burrata",
      "category": "Mains",
      "description": "Fresh pasta, cherry tomatoes, burrata and basil.",
      "priceMinorUnits": 1400,
      "modelFile": "pasta.usdz",
      "thumbnailAsset": "pasta",
      "targetWidthMeters": 0.26,
      "scaleIsVerified": false,
      "yawDegrees": 0,
      "ingredients": null,
      "allergens": null
    },
    {
      "id": "dessert",
      "name": "Tiramisu",
      "originalName": "Tiramisù",
      "category": "Desserts",
      "description": "Layers of coffee-soaked sponge and mascarpone cream.",
      "priceMinorUnits": 650,
      "modelFile": "tiramisu.usdz",
      "thumbnailAsset": "tiramisu",
      "targetWidthMeters": 0.16,
      "scaleIsVerified": false,
      "yawDegrees": 0,
      "ingredients": null,
      "allergens": null
    }
  ]
}
```

The three widths above are illustrative demo values, not measured restaurant portions. `targetWidthMeters` means the largest horizontal footprint dimension of the complete displayed model (plate included if present). Prices are fictional GBP values; format using locale-aware currency formatting and decimal arithmetic, not binary floating point for money. `ingredients` and `allergens` are optional arrays supplied by the restaurant; null = unknown, not empty/safe. `yawDegrees` is an asset orientation override; extend with a pitch/roll correction only if needed. Asset filenames must correspond to actual resources. Prefer models already containing their own plates; if adding a separate plate, include it when calibrating the footprint. Avoid mapping an unrelated model to a dish name simply to pad out the menu.

### Asset strategy

- Prefer 3 visually distinct, textured models. In order of usefulness: a broad main (pizza), a plated/bowl main (pasta or equivalent), and a compact dessert. Actual available models determine dish names.
- Use supplied, owned or appropriately licensed USDZ assets; record source/licence. Do not download random unlicensed restaurant models or introduce a runtime network dependency. If external asset retrieval is needed during development, bundle permitted assets and document provenance.
- Check every model opens in macOS Quick Look / Xcode or the app. Check orientation, scale, texture appearance, polygon count and material fidelity on the phone. Reduce heavy textures/geometry only when necessary. Preserve materials; do not flatten a photogrammetry hierarchy by default.
- Keep a lightweight first model and preload it, then neighboring assets. Prefer async loading APIs available on the installed SDK. Use a small bounded cache of loaded, normalized entity templates and clone a fresh instance when attaching; never attach the same mutable entity in multiple scenes. Store reusable source data separately from live scene entities. Cancel or ignore stale loads and release excess memory on warnings.
- Bundle matching thumbnails if available (can be legitimate renders of the actual models); missing thumbnails show a clean text fallback. Do not silently substitute a misleading food photo. If fewer than two real models are available, use a clearly labelled placeholder for development only and report the blocker. Do not claim a complete food demo until at least two genuine assets work.

### AR session and placement

1. Check `ARWorldTrackingConfiguration.isSupported` and camera authorization. Include camera usage description in the full app and Clip targets. Explicitly handle denied/restricted permission and unsupported devices.
2. Create one `ARView` with camera mode `.ar` and a manually managed session; configure `ARWorldTrackingConfiguration` with `.horizontal` plane detection, environment texturing `.automatic` if supported/appropriate, and normal lighting. Do not require LiDAR or scene reconstruction. Do not enable unnecessary frame semantics, occlusion or mesh reconstruction until basic performance is proven.
3. Use ARView raycast at the visible reticle or a user's actual tap point. Prefer `.existingPlaneGeometry` and `.horizontal`, falling back to `.estimatedPlane` only when tracking is normal and the result is plausible. No hit = continue scanning and provide guidance; never place at an arbitrary camera-relative position. Avoid floor placement by asking the diner to aim at the table and confirm placement; do not depend on tabletop classification (not all devices classify planes reliably). Rate-limit scanning/raycast updates instead of publishing every AR frame.
4. On valid placement, create a single persistent `AnchorEntity(world: result.worldTransform)` (verify actual API on SDK). Add a content root at the anchor and put the normalized model under it. Preserve a sensible upright orientation and a consistent yaw across dish swaps. Once placed, stop placement queries or ignore results until the user explicitly repositions.
5. When changing dish, load/normalize the new model, then replace the child of the persistent content root; do not replace the ARView, world anchor or session. Confirm the pending request is still current before committing. Commit model and dish metadata together on the main actor.
6. For repositioning, remove the current anchor and recreate only after a new valid hit. Repeated swaps or resets must never accumulate anchors or duplicate dishes.
7. Handle AR session interruption, tracking state changes and errors. On resume, attempt recovery; if the previous anchor is no longer reliable, return to scanning with the same selected dish. Pause AR when the experience is truly inactive or in fallback mode; resume/re-place as needed. Avoid restarting the session on every SwiftUI update or small sheet presentation.
8. Use natural materials, default RealityKit lighting and shadows where supported. Add a subtle contact shadow only if necessary and physically plausible. No flashy holographic effects.

Placement sketch (illustrative Swift):

```swift
let hits = arView.raycast(from: point,
                          allowing: .existingPlaneGeometry,
                          alignment: .horizontal)
let estimated = hits.isEmpty && trackingIsNormal
    ? arView.raycast(from: point, allowing: .estimatedPlane, alignment: .horizontal)
    : []
guard let result = (hits.isEmpty ? estimated : hits).first else {
    // Show scanning guidance. Do not place.
    return
}
let anchor = AnchorEntity(world: result.worldTransform)
anchor.addChild(contentRoot)
arView.scene.addAnchor(anchor)
// Keep this anchor + root, replace its dish child when selection changes.
```

### TrueScale normalization (core differentiator)

RealityKit world distances are in meters. A USDZ file may be authored at incorrect scale, contain a non-centered pivot, or be rotated. Normalize assets individually, rather than assigning every dish an identical scale. Never silently claim restaurant-measured accuracy from arbitrary asset geometry.

- Load the full entity hierarchy. Apply any orientation correction to a child inside a neutral, unit-scale wrapper. Measure visual bounds in a known coordinate space (`visualBounds(relativeTo:)` or equivalent available API) after correction. Keep the content root at unit scale and do not measure against an already-scaled placement transform.
- Compute horizontal footprint `max(extents.x, extents.z)`. Reject nonfinite/zero/invalid dimensions and invalid target values. Calculate a uniform factor `targetWidthMeters / footprint` and apply it to the normalization wrapper (or an equivalent clean transform). Do not scale individual axes independently.
- Recompute bounds after scale. In the content-root coordinate space, translate the model so the horizontal bounds center is at x=0,z=0 and the bottom of its geometry lies at y=0 (small epsilon only if necessary to avoid z-fighting). Keep any user-provided asset-specific offsets explicit. Test that swapping from a large pizza to a small dessert leaves the plate centers in the same real-world position and keeps the table contact believable.
- Use explicit known measurements if available. Display “Actual serving size” only when `scaleIsVerified` is true and there is a measured restaurant-provided reference; otherwise show “Illustrative serving size” or “Approx. 30 cm” with an illustrative label. In AR, users cannot pinch-resize; in non-AR 3D preview, zoom is allowed but clearly not a true-size view.
- Add a pure logic test for scale-factor calculation and invalid dimensions. On device, compare at least one model against a real ruler or measured plate to verify rendering scale and check vertical alignment. This verifies calibration against the chosen demo size, not real restaurant portion accuracy unless separately measured.

### Optional table marker recognition (P1)

QR launch and AR pose tracking are separate functions. The operating system's QR scan does not automatically pass a persistent world pose into the app. Once ARKit is running, recognize the printed artwork as a known reference image.

- Use a flat, matte, high-contrast asymmetric card, with a QR code and distinctive surrounding art. Print at a measured size; for example, a 10 cm wide card, with reference image physical width matching its real printed width. Use the exact final card artwork (including the actual QR) in the AR reference image asset catalog; a different QR or stretched print will reduce reliability. Check the Xcode reference image quality warning.
- Load the reference images into the same world-tracking configuration's `detectionImages`. Use `ARSessionDelegate` to receive `ARImageAnchor`. Accept only the intended marker and a plausible flat pose. Use its transform as a starting reference to compute a nearby tabletop position, leaving space for the plate and keeping the table surface horizontal. Capture a world-space placement once; do not bind the dish permanently to a moving physical card or create a new dish on every detection.
- If marker pose is uncertain, let the user confirm with the normal table raycast. If no marker is detected after a few seconds, simply continue the normal scanning/placement path. Marker recognition must never block browsing.
- Do not spend time on custom QR pose estimation or NFC writing unless the P0 and local Clip demo are already stable.

## 6. App Clip integration (P1 only)

The app's code should already support a single restaurant route and shared experience. Implement a simple `InvocationRouter` that accepts the example URL path `/foodar/r/demo-restaurant` and defaults to the bundled menu if the invocation is missing or unsupported. Validate the route and don't execute arbitrary URLs. For a future multi-restaurant release, the URL selects a restaurant manifest; this demo does not fetch anything.

1. Add an App Clip target using Xcode. Share the main SwiftUI screen, model/data code and only needed resources. Set a unique bundle identifier and correct signing team/entitlements; add camera usage description to the Clip target. Keep full app build working independently.
2. Receive invocation context using SwiftUI `onContinueUserActivity(NSUserActivityTypeBrowsingWeb)` or the SDK-supported equivalent and read `webpageURL`. Test missing and unknown invocation URLs. In the main app, default to the demo menu. For development, configure `_XCAppClipURL` in the App Clip scheme. A direct Xcode run tests routing, not the system App Clip card.
3. Keep the Clip's uncompressed size small. Aim under 15 MB as a conservative broad-device target for standard physical invocations; actual limits depend on OS and invocation configuration, so check Apple's current docs. If the assets exceed budget, keep the offline native app as the primary demo; only use a subset in the Clip or remote assets in a later release. Do not sacrifice attractive core models or reliability just to fit a size target.
4. For a genuine local QR demonstration: build and run the signed Clip on the physical iPhone to cache it. On that phone, enable the developer setup required by Xcode and open Settings → Developer → Local Experiences → Register Local Experience (menu wording may vary). Enter the invocation URL/prefix, actual Clip bundle ID, title, subtitle, Open action and header image. Generate a QR encoding that exact registered URL. Scan using the native Camera or Code Scanner. Confirm the real iOS card appears, Open launches the Clip, and the correct menu loads. Check the result again after closing the Clip.
5. A prepared local QR experience is not a publicly downloadable App Clip. A production rollout requires the appropriate App Store Connect configuration, signing/distribution and website association where applicable. Do not imply judges can scan on their own unprepared phones today. No public domain is supplied, so use the reserved example URL for local testing or a real developer-controlled domain only if available and configured.

Suggested system card copy:
- Title: `See our food in 3D`
- Subtitle: `Explore the menu at your table.`
- Action: Open
- Header: a clean licensed food image or an accurate render of a demo dish.

## 7. Robustness and fallback

| Scenario | Required behavior |
|---|---|
| First launch | Ask only for camera permission; keep menu accessible. |
| Camera permission denied | Explain briefly, offer “Browse without AR”; optional settings action for full app if supported. No prompt loop. |
| Unsupported device / simulator | Present the same local menu in preview mode; no AR crash; make UI testable. |
| No plane / dark or reflective table | Give scanning guidance and keep retry possible; offer menu preview; do not fabricate placement. |
| Missing or corrupt USDZ | Keep last successfully displayed dish if any; show retry/skip or menu fallback for unavailable item. Never trap the user or crash. |
| Fast swipes | Latest valid requested selection wins; old asynchronous loads cannot override it; model/metadata stay matched. |
| Tracking interrupted | Keep selection; recover placement if possible or ask for a new placement. |
| App backgrounded | Pause/recover as appropriate; no duplicate anchors, model or camera session on return. |
| No internet | Full app loads all bundled demo dishes and can place them. Local Clip launch requires its prepared/cached configuration. |
| No QR/App Clip access | Launch the already-installed native app; present the same AR experience and describe the actual demo state accurately. |

Non-AR fallback should reuse dish navigation and card content, with matching bundled food photos or renders where available and text-only fallback where not. Clearly label “Menu preview” / “AR unavailable”. Do not mimic AR with a static background while calling it live. Optional P1 interactive 3D fallback may use a RealityKit non-AR scene or supported native preview (e.g. Quick Look in object mode if appropriate); don't let a separate viewer derail P0.

## 8. Parallel implementation order and time budget

Use these as elapsed-time checkpoints, not promises. The lead must ask the user only for essential physical actions (connecting/unlocking the iPhone, signing, supplying missing real assets). Begin useful work immediately even if those actions are pending. The time budget is a maximum of approximately three hours; compress it to actual time remaining and protect the final 20–30 minutes for rehearsal.

| Elapsed | Lead / integration | AR worker A | UI worker B | Data worker C | QA worker D / gate |
|---|---|---|---|---|---|
| 0–10 min | Baseline, project, shared contract, launch workers | Inspect SDK, plan minimal AR bridge | Confirm view-state contract | Quick asset inventory | Test matrix, device prerequisites |
| 10–30 min | Root screen, permissions, project registration, integration stubs | Stable session, raycast, first model | Core dish card and overlay using fixtures | Validated menu and first real assets | Smoke-build setup, review missing assets |
| 30–55 min | Integrate menu, UI and AR; first device deployment | Place and normalize a real model; maintain anchor | Swipe and accessible controls, fallback UI | Remaining models, calibration and thumbnails | **Gate 1:** real first dish on phone if available |
| 55–85 min | Integrate latest-wins selection transaction; test | Same-anchor swap, reposition, recovery | Loading, status polish and accessibility | Validate every filename and bundle | **Gate 2:** at least two different genuine dishes with matching metadata |
| 85–120 min | Full integrated build, device fixes and offline check | Resolve stability/performance defects | Polish without changing contracts | Fix asset mismatch/size issues | **Gate 3:** P0 stable; verified demo path and fallback |
| 120–145 min | Device testing, final integration; optional stretch only if P0 passes | Fix blockers or take explicitly assigned marker work | Fix UI defects | Verify any Clip resource subset | Run remaining acceptance cases, demo rehearsal |
| 145–160 min | Optionally test local App Clip/QR on prepared device; abandon if unstable | Support only the chosen stretch | Final polish only if safe | Update asset provenance | Record actual status of QR/marker; no false claims |
| 160–180 min | Freeze, install known-good build, complete README, rehearse | No new features | No new features | No new features | **Gate 4:** working demo, fallback and truthful handoff |

**Integration gates are stronger than the clock.** Do not wait for all agents to finish before merging a usable component. Do not start App Clip work if placement, swapping or offline launch is failing. Gate 1 requires real-device AR verification, not just compilation. If device access/signing is blocked, finish source/build checks and clearly mark physical AR unverified; the lead must resolve that blocker before claiming the live demo is ready. Gate 2 is not met with two primitives or duplicate models. Gate 3 requires the main app to remain runnable without internet. At Gate 4 keep the last verified working build; only fix demo-blocking issues.

If time is short, skip P1 completely, use two distinct available models, simplify transitions, and keep the four essential behaviours: reliable placement, persistent anchor, swipe with matched metadata, and safe fallback. When real assets are missing, the menu and AR pipeline can be built using explicitly labelled development fixtures, but do not present them as real food or claim a complete food demo. Follow the handoff rules in §0A.

## 9. Acceptance and test checklist

Mark PASS only after actual verification; distinguish simulator from real iPhone. Performance timings are goals, not claims: record observed times on the actual device and connection. Suggested targets: first dish on table within 10 seconds of opening under good lighting with camera permission already granted and local assets; warmed swaps under ~300 ms or a brief loading indicator; stable smooth camera rendering without noticeable frame stalls. Cold Clip download time is separate and not guaranteed.

### Build and launch

- [ ] Xcode project builds cleanly for a simulator and/or generic iOS destination using actual scheme. Record build command and result.
- [ ] Signed native app installs and opens on the physical demo iPhone (or document signing/device blocker).
- [ ] Launch enters the correct demo restaurant, no unnecessary screen or account.
- [ ] All available bundled models and manifest are included in the correct target; no missing-resource crash.
- [ ] Native app runs with Wi-Fi/mobile data off.

### Real AR

- [ ] On a well-lit tabletop, scanning finds a horizontal surface and places a genuine food asset.
- [ ] Object is upright and rests on the table; move camera around and demonstrate stable parallax.
- [ ] Swipe through at least two distinct real models (three preferred) with metadata matching the rendered model.
- [ ] Model center and physical anchor remain fixed across 10 successive swaps; no accumulated anchors or duplicates.
- [ ] Different footprints render at their configured sizes; measure against ruler/plate and record whether source portion sizes are verified or illustrative.
- [ ] Pinch does not change AR scale; reposition clears and permits a fresh valid placement without changing selection.
- [ ] Rapid swipes cannot commit stale models or crash; first/last navigation behaves consistently.
- [ ] No plane available: scanning prompt remains usable and menu fallback reachable.
- [ ] Denied camera and unsupported device lead to menu fallback rather than blank camera or crash.
- [ ] Background/foreground and tracking interruption recover or request reposition safely.
- [ ] Missing model test gives clear error/fallback without crashing.

### UI

- [ ] Main card is legible over the camera, price formatting correct, food unobstructed at ordinary text sizes.
- [ ] Buttons have 44 pt targets and accessibility labels; swipe alternative works; no clipping at a larger text size.
- [ ] Haptics subtle; Reduce Motion honored for discretionary transitions.
- [ ] Size wording is honest; unknown allergens are not represented as safe; no simulated order or misleading claims.

### Optional invocation and marker

- [ ] Direct Clip scheme with `_XCAppClipURL` routes correctly (if target created).
- [ ] Local QR on prepared phone opens the genuine Apple App Clip card and correct experience (if claimed).
- [ ] Marker artwork exact physical size measured and recognized, dish remains world-anchored after marker leaves frame; normal plane fallback works (if claimed).
- [ ] Final README distinguishes public rollout from local cached demo, and records actual asset/Clip sizes and tested hardware.

Suggested commands (discover actual scheme first; adapt to project/workspace and installed SDK):

```sh
xcodebuild -version
xcodebuild -list -project FoodAR.xcodeproj
xcodebuild -project FoodAR.xcodeproj -scheme FoodAR -configuration Debug \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
# Use Xcode's Run action on the connected physical iPhone with the appropriate team.
# If tests exist, use an available named simulator or its UDID with xcodebuild test.
```

Do not change global signing configuration, reset the repository, or delete unrelated user data just to get a green build. Document build issues that need a developer team, physical device or asset supply.

## 10. Live demo plan (approximately 60–90 seconds)

**Physical setup:** printed text-only menu with unfamiliar dish names, clean well-lit tabletop, real plate or ruler for scale, iPhone with charged battery, signed native build already installed, camera permission granted and models bundled. If genuine local App Clip works, have the registered QR card available; otherwise use native launch. Keep a second short, unedited screen recording of a previously successful real-device AR run as an honest backup, if possible. Do not rely on venue Wi-Fi for the native experience.

1. **Problem:** “You've sat down in an unfamiliar restaurant. You've got a menu, but you don't know what the food looks like, what the ingredients mean, or how much you'll get.” Show the text menu.
2. **Entry:** Scan the actual QR only if its App Clip flow was tested. Otherwise open FoodAR from the home screen and explain: “The production experience starts from a table QR; today this is the working native experience.”
3. **Wow moment:** Point at table, place the first dish, slowly move the phone around it so judges can see parallax. “This isn't a picture. It's sitting here in augmented reality.”
4. **Decision:** Swipe to a visibly different main and then a dessert if available. Keep the anchor in the same location. “Same spot, different portion sizes.” If sizes are demo-calibrated rather than restaurant-measured, say so. Show the dish name and optional original menu name.
5. **Close:** “You choose what looks good and order as normal. No account, no payment system, no change to how the restaurant works. FoodAR — see it before you order.”

## 11. Handoff expected from coding agent

The lead consolidates all sub-agent reports into one concise implementation report, not another speculative plan. Include the roles actually delegated, files integrated, final build status and each unresolved blocker. Never mark a worker change as shipped if it remains in a separate worktree. In particular:

- Location of runnable Xcode project, scheme, deployment target, and exact build/run steps.
- Real model assets available, filenames, size and licence/source, calibration measurements or illustrative values, and instructions to replace/add models by editing the manifest.
- Completed P0/P1 features; known bugs, omissions and any shortcuts or assumptions.
- Actual build/test results with hardware and OS; distinguish pass, fail and untested. State whether the QR/App Clip is a local prepared-device experience, a simulated concept, or not implemented.
- One exact sequence to rehearse and one fallback sequence. Mention anything requiring user intervention (Xcode signing team, phone trust, missing food models, marker printing, etc.).
- Keep the final repository in a working state. Do not promise work that has not been carried out.

## 12. Apple developer references

Use official docs and installed SDK signatures as the source of truth. Links are included for implementation and local testing; no additional external service is required for P0.

- ARKit world tracking: https://developer.apple.com/documentation/arkit/arworldtrackingconfiguration
- Device support and camera permission: https://developer.apple.com/documentation/arkit/verifying-device-support-and-user-permission
- RealityKit ARView raycast: https://developer.apple.com/documentation/realitykit/arview/raycast(from:allowing:alignment:)
- RealityKit AnchorEntity: https://developer.apple.com/documentation/realitykit/anchorentity
- Known reference image detection: https://developer.apple.com/documentation/arkit/detecting-images-in-an-ar-experience
- ARReferenceImage: https://developer.apple.com/documentation/arkit/arreferenceimage
- App Clip overview: https://developer.apple.com/documentation/appclip
- App Clip size limits and framework availability: https://developer.apple.com/documentation/appclip/choosing-the-right-functionality-for-your-app-clip
- Local App Clip launch testing: https://developer.apple.com/documentation/appclip/testing-the-launch-experience-of-your-app-clip
- App Clip invocation configuration: https://developer.apple.com/documentation/appclip/configuring-the-launch-experience-of-your-app-clip

---

**Final instruction to the lead:** inspect and scaffold immediately, dispatch the parallel workers with the exact ownership and contracts in §0A, and integrate continuously. Build the smallest real experience that makes someone instinctively want to use FoodAR at a restaurant. Prioritize real food on a real table, a smooth swipe, honest physical scale, and a dependable demo. Do not return only a plan. Start coding now.
