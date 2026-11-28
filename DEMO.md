# FoodAR: QA matrix, device scenarios and live demo

Owner: worker D (QA/demo). Lead controls the physical iPhone and all device installs.

**Honesty rule:** a row is PASS only after someone actually ran it, on the stated hardware, and wrote down the date, device and build. A simulator run never counts as AR proof. Nothing in §1 has run yet: Xcode is not installed and no iPhone is connected (13:56, 2026-11-28).

Status values: `UNTESTED` · `PASS (device, iOS x, build, time)` · `FAIL (what happened)` · `BLOCKED (why)` · `N/A (not built)`.

## 0. Commands

| What | Command | Needs |
|---|---|---|
| Pure-logic checks (selection, TrueScale, menu/manifest, asset files) | `scripts/run-logic-checks.sh`. Add `--strict` at the final gate so skipped groups fail. | Command Line Tools only |
| Simulator compile check | `scripts/build.sh`. Output goes to `build/DerivedData-qa`, the log to `build/qa-build.log`. | Xcode. Exits 2 with "Xcode not installed" if CLT is selected. To use Xcode without sudo: `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer scripts/build.sh` |
| Device install | Xcode → scheme `FoodAR` → the connected iPhone → Run | Lead only, with a signing team set |

Latest logic-check result: see the report to the lead (it is re-run after every handoff). Logic checks prove pure Swift logic on macOS. They do not prove the app builds for iOS or that AR works.

## 1. Acceptance matrix (CLAUDE.md §9)

Where: **Mac** = a Mac with Xcode, no device. **Sim** = iOS Simulator (there is no camera or world tracking, so the app takes the menu-preview path). **iPhone** = the physical demo phone.

### Build and launch

| # | Check | How to test | Where | Status |
|---|---|---|---|---|
| B1 | Xcode project builds cleanly with the real scheme | `scripts/build.sh`. Record warnings/errors and the command. | Mac | UNTESTED (BLOCKED: Xcode downloading) |
| B2 | Signed app installs and opens on the demo iPhone | Lead: Xcode Run with a team. Record device model and iOS version. | iPhone | UNTESTED (BLOCKED: no device, team unset) |
| B3 | Launch goes straight to the demo restaurant: no login, onboarding or landing page | Cold launch from the home screen. The first screen shows the restaurant name, the camera and the first dish card. | iPhone (layout also on Sim) | UNTESTED |
| B4 | All bundled models and the manifest are in the target; no missing-resource crash | `scripts/run-logic-checks.sh` (manifest ↔ files). After building, `scripts/build.sh` lists the `.usdz`/`.json` files in `FoodAR.app`. On device, swipe through every dish. | Mac + iPhone | UNTESTED |
| B5 | Runs with Wi-Fi and mobile data off | Scenario S6 | iPhone | UNTESTED |

### Real AR

| # | Check | How to test | Where | Status |
|---|---|---|---|---|
| A1 | Scanning finds a well-lit tabletop and places a genuine food asset | Aim at the table → "Tap to place" → tap. Time it from launch (target ≤ 10 s with permission already granted). | iPhone | UNTESTED |
| A2 | Model is upright, rests on the table, stable parallax when walking around | Walk a half circle around the dish at about 40 cm. Look for floating, sinking or drift. | iPhone | UNTESTED |
| A3 | Swipe through ≥ 2 distinct real models (3 preferred); metadata matches the rendered model | Swipe each dish and confirm the card name matches what is on the table, every time | iPhone | UNTESTED |
| A4 | Anchor and model centre stay fixed across 10 successive swaps; no accumulated anchors or duplicates | Scenario S2 | iPhone | UNTESTED |
| A5 | Footprints render at their configured sizes; verified vs illustrative recorded | Scenario S11 (ruler/plate) | iPhone | UNTESTED |
| A6 | Pinch does not change scale; Reposition clears and allows a fresh placement without changing the dish | Scenario S3 + S9 | iPhone | UNTESTED |
| A7 | Rapid swipes never commit a stale model and never crash; first/last bounds consistent | Scenario S1 + S10. Logic-level support comes from the SelectionSequencer checks (macOS, not device proof). | iPhone | UNTESTED |
| A8 | No plane available: scanning prompt stays usable and menu fallback is reachable | Scenario S8 | iPhone | UNTESTED |
| A9 | Denied camera and unsupported device lead to menu fallback, not a blank camera or crash | S5 (denied) on the iPhone. Unsupported: run on the Simulator, where `ARWorldTrackingConfiguration.isSupported == false`. | iPhone + Sim | UNTESTED |
| A10 | Background/foreground and tracking interruption recover or ask for repositioning safely | Scenario S7 | iPhone | UNTESTED |
| A11 | A missing model gives a clear error/fallback without crashing | Scenario S4 (scratch build) | iPhone | UNTESTED |

### UI

| # | Check | How to test | Where | Status |
|---|---|---|---|---|
| U1 | Card legible over the camera; price formatting correct; food unobstructed at default text size | Look at the card over a bright and a dark table. Price shows the currency symbol and correct pence ("£8.50", not "£8.5" or "850"). | iPhone (layout on Sim) | UNTESTED |
| U2 | 44 pt targets and VoiceOver labels; swipe alternative works; no clipping at a large text size | Accessibility Inspector on the Sim. VoiceOver on the iPhone (arrows, Place, Reposition, Browse without AR). Settings → Accessibility → Larger Text at max: name and price must not truncate. | Sim + iPhone | UNTESTED |
| U3 | Haptics subtle; Reduce Motion honoured | Placement plus one swap each give a single tap. Then turn on Settings → Accessibility → Motion → Reduce Motion and confirm swaps don't animate. | iPhone | UNTESTED |
| U4 | Honest wording: size, allergens, no order claims | Unverified dishes say "Illustrative size · approx. N cm" and never "Actual". Details sheet with null allergens says "Allergen information not provided. Ask restaurant staff." No order/checkout/payment wording anywhere. | Sim + iPhone | UNTESTED |

### Optional invocation and marker (only if built)

| # | Check | How to test | Where | Status |
|---|---|---|---|---|
| O1 | Clip scheme with `_XCAppClipURL` routes correctly | Only if a Clip target exists | iPhone | N/A (not built) |
| O2 | Local QR opens the genuine App Clip card | Only if claimed | iPhone | N/A (not built) |
| O3 | Marker recognised at its measured size; dish stays anchored after the marker leaves frame | Only if claimed | iPhone | N/A (not built) |
| O4 | README separates public rollout from the local demo; records asset sizes and tested hardware | Read README.md at Gate 4 | Mac | UNTESTED |

## 2. Manual device scenarios

General: use the installed build under test and write the build/time in the Status column. After any scenario that changes the phone (permissions, scratch build, airplane mode), restore the phone with the pre-demo checklist in §4.

**S1 Rapid swipes (A7).** Place dish 1. Swipe left 3× as fast as possible, then right 3× fast, then alternate L/R 6× fast. Also tap the › arrow 5× rapidly.
Expected: the dish that ends up on the table is the one the card shows, i.e. the last requested dish. A stale model must never stay on the table under a newer label. There is at most one loading indicator, no crash, and no second model. › disables on the last dish and ‹ on the first.
Record: any mismatch between card and model (even briefly after loading settles), any doubled model.

**S2 Ten swaps on the same anchor (A4).** Put a coin or sticker on the table, place the dish centred on it, and mark the plate edge with a pen line on paper. Swap next/previous 10 times, about 1 s apart.
Expected: every dish stays centred on the coin and rests on the table (no hovering or sinking). There is never more than one dish. The camera does not reset or flash white, and nothing jumps.
Record: drift in cm after 10 swaps, and any duplicates.

**S3 Reposition (A6).** With dish 2 placed, tap Reposition.
Expected: the dish disappears, the scanning prompt returns, and the card still shows dish 2. Aim at a different spot and place: dish 2 appears there (and not dish 1). Swap once: still one model, at the new spot. Repeat Reposition 3× and check no models are left behind.

**S4 Missing / corrupt asset (A11).** Never do this in the shared checkout or the known-good build.
1. `cp -R /Users/danielbe/Code/FoodAR /tmp/FoodAR-missing-asset`
2. In the copy only, edit `FoodAR/Resources/Menu/demo-menu.json` and change the second dish's `modelFile` to `missing-test.usdz`. For a corrupt-asset variant, overwrite that dish's `.usdz` in the copy with a 0-byte file of the same name.
3. Lead builds and runs the copy on the phone. Test: place dish 1, swipe to dish 2.
Expected: the menu still loads (a missing model file is not fatal). Dish 1 stays on the table with dish 1's card. An error banner offers Retry and Skip, and Skip moves to dish 3. There is no crash, no spinner that never ends, and dish 2's name is never shown over dish 1's model. Repeat with the broken dish first: there is no placement, a clear message appears, and "Browse without AR" is reachable.
4. **Reinstall the known-good build from the real checkout afterwards** and delete `/tmp/FoodAR-missing-asset`.

**S5 Denied camera (A9).** (a) Running app: Settings → FoodAR → Camera off. iOS terminates the app when a privacy permission changes; that is expected and not a crash. Relaunch. (b) First launch: delete the app, reinstall, then tap Don't Allow on the prompt.
Expected: a short explanation and "Browse without AR"/menu preview with the full dish list, card, prices and swipe, plus an Open Settings action. No repeated permission prompt and no black camera screen. A relaunch still goes straight to the fallback.
**Then turn Camera back on** (Settings → FoodAR → Camera).

**S6 Airplane mode (B5).** Control Center → Airplane Mode on. Check that the Wi-Fi icon is off too, because iOS remembers Wi-Fi-in-airplane mode. Force-quit FoodAR, cold launch, then place and swipe through every dish.
Expected: everything loads and places with no network wait or error.

**S7 Background / foreground / interruption (A10).** With a dish placed: (a) go Home, wait 5 s, return; (b) lock the screen for 30 s, unlock; (c) pull down Notification Center and Control Center over the app; (d) go Home for more than 60 s, return; (e) if possible, trigger Siri or an incoming call.
Expected: the same selected dish and card every time. Either the dish is still anchored at the same spot, or the app asks for a fresh placement ("Point your camera at the table"). There is never a second model, a second camera feed, or a dish floating at a random position. "Move your phone slowly" may appear briefly and must clear by itself.

**S8 No-plane surface (A8).** Aim at a blank white wall, the ceiling, a glossy black screen or glass table, and a dark room. Try the Place button.
Expected: guidance stays visible ("Point your camera at the table" / "Move your phone slowly"), Place is disabled or does nothing, nothing is placed in mid-air, and "Browse without AR" works. Aiming back at the textured table recovers without relaunching.

**S9 Pinch / drag (A6).** With a dish placed, pinch in and out, two-finger rotate, and drag on the dish.
Expected: no change in size, position or rotation.

**S10 Bounds (A7).** On dish 1, swipe right and tap ‹: nothing happens and the button is disabled. On the last dish, swipe left and tap ›: the same. The page indicator ("1 of N" and the dots) always matches the visible dish.

**S11 Scale vs ruler (A5).** Put a ruler or real dinner plate next to the placed dish and photograph it from above. Compare the dish's widest footprint with its `targetWidthMeters` in demo-menu.json and record it here.
Expected: within about 10 % of the configured width, sitting on the table. This verifies the demo calibration only. Unless `scaleIsVerified` is true, the card must say "Illustrative".

| Dish | configured width | measured | within 10 %? | label shown |
|---|---|---|---|---|
| Blueberry & Walnut Pancakes | 0.29 m | | | |
| Cinnamon Bun | 0.095 m | | | |

**S12 Simulator fallback (A9 unsupported).** Run on any iOS Simulator.
Expected: no AR crash and the menu preview is labelled "Menu preview"/"AR unavailable", with no fake camera background presented as live. The card, swipe and details sheet work. This is also where Dynamic Type and Accessibility Inspector are checked (U2).

## 3. Live demo (60–90 s)

**Dishes** come from `FoodAR/Resources/Menu/demo-menu.json` (read 13:58; re-check it before rehearsal). Restaurant: **Maple & Crumb**, 2 dishes. The card strings below are rendered by the app's own `formattedPrice`/`sizeLabel` (en_GB):

| # | Card name | Price | Size label | Model | Original name |
|---|---|---|---|---|---|
| 1 | Blueberry & Walnut Pancakes | £9.50 | Illustrative size · approx. 29 cm | `pancakes.usdz` (31.9 MB; Apple AR Quick Look sample) | none |
| 2 | Cinnamon Bun | £3.75 | Illustrative size · approx. 10 cm | `cinnamon-bun.usdz` (9.5 MB; source per ASSETS.md) | none |

Both are `scaleIsVerified: false` with `allergens: null`. Never say "actual size", never call either model a restaurant scan, and never imply either is allergen-free. With only 2 dishes, the "then a dessert" beat from CLAUDE.md §10 is replaced by the large-plate → small-bun size contrast.

Setup on the table: a printed text-only menu, a real plate or ruler, a well-lit matte textured tabletop (a napkin or the printed menu adds texture), and the phone unlocked with FoodAR already open in scanning state.

| Time | Do | Say |
|---|---|---|
| 0:00–0:12 | Hold up the printed text-only menu. | "You've sat down in an unfamiliar restaurant. You've got a menu, but you don't know what the food looks like or how much you'll get." |
| 0:12–0:20 | Show FoodAR already open, with the camera on the table and the restaurant name at the top. | "Normally this would start from a QR code on the table. Today this is the working native app." (Only mention App Clip/QR as working if O1/O2 passed.) |
| 0:20–0:40 | Aim at the table, wait for "Tap to place", tap. The Blueberry & Walnut Pancakes (plate about 29 cm) appear next to the real plate/ruler. Slowly walk the phone a quarter circle around the stack. | "This isn't a picture. It's sitting here on the table in augmented reality. I can walk around it." |
| 0:40–1:05 | Hold the phone still and swipe left once. The Cinnamon Bun (about 10 cm) appears in the same spot. Pause so the size change registers, then point at the card. | "Same spot, different dish, each at its own size: a full plate of pancakes versus a small bun. Name and price, £3.75, are right here. These sizes are demo-calibrated, not measured by a restaurant, and the card says so: 'Illustrative size'." |
| 1:05–1:20 | Swipe right back to the pancakes and lower the phone. | "You choose what looks good and order as normal. No account, no payment system, no change to how the restaurant works. FoodAR: see it before you order." |

### Fallback sequence (decide fast; don't debug on stage)

1. **No surface after about 10 s:** move closer (30–50 cm) and slide the printed menu under the reticle for texture. Tap Reposition once if something was half-placed.
2. **Still nothing at about 20 s, or a model fails to load:** if a Retry/Skip banner appears, tap Skip to the next dish once. Otherwise tap **Browse without AR**: "AR needs a bit of texture to lock on; here's the same menu without AR." Swipe through the cards (names, prices, illustrative size) and finish with the closing line.
3. **App crashes or won't launch:** play the **recorded backup**: "Here's an unedited recording of this exact app running on this phone earlier." Only use it if it really is an unedited real-device recording of this app, and never present it as live.

## 4. Pre-demo checklist

T-30 min:
- [ ] Known-good **signed build installed** from the integrated checkout. Note the build time and git commit. Cold-launches from the home screen into the demo restaurant.
- [ ] **Camera permission granted**: Settings → FoodAR → Camera **on**. This matters after S5.
- [ ] Not running a scratch build from S4 (reinstall the known-good build if unsure).
- [ ] **Airplane mode test** done on this exact build: cold launch, every dish places (S6). Decide whether to stay in airplane mode on stage; it avoids notifications and has no other effect.
- [ ] **Battery** ≥ 80 % or plugged in, Low Power Mode **off** (it throttles AR), phone not hot (let it cool if S2/S7 ran long).
- [ ] Focus / Do Not Disturb on, Auto-Lock set to Never (Settings → Display & Brightness), brightness high, True Tone off if the room is warm-lit.
- [ ] **Ruler or real plate on the table**, plus the printed text-only menu. Matte, well-lit, textured table (no glass or glossy black).
- [ ] Recorded backup video ready on the phone or laptop (unedited, real device).
- [ ] If projecting: screen mirroring tested over a cable adapter or QuickTime via USB. Don't depend on venue Wi-Fi/AirPlay.
- [ ] §3 dish table still matches `demo-menu.json` (names, prices, dish count); spoken prices match the cards.

T-5 min:
- [ ] Other apps force-quit; FoodAR freshly launched, in scanning state, aimed at the table.
- [ ] One dry run: place, then 2 swipes, then back. Then Reposition so the demo starts from a fresh placement.

## 5. Known limitations to state if asked (keep in sync with README)

- Sizes are illustrative demo calibrations (`scaleIsVerified: false`), not restaurant-measured portions.
- The models are not restaurant scans. Source and licence are in ASSETS.md once worker C has written it.
- No App Clip/QR unless O1/O2 pass. No ordering, payment or accounts, by design.
