# Prompt for the presentation-generation agent — FoodAR, 60-second hackathon pitch

> Copy everything below this line into the presentation agent. Attach the asset files listed in §8.

---

## 0. Your role and what to deliver

You are a world-class keynote designer and product storyteller, in the tradition of Apple product launches, and you also understand premium hospitality brands. Build the presentation materials for **FoodAR**, an iPhone app built at a hackathon. The presenter has **exactly 60 seconds** in front of a panel of judges, including a live demo on a real iPhone. The goal is not to explain FoodAR. **The goal is to make the judges want to use it.**

Deliver four things:

1. **An editable 16:9 PowerPoint deck (.pptx)** at 13.333 × 7.5 in. It has three presentation slides and one hidden backup slide, exactly as specified in §5. Use real text boxes, not flattened images of text, so the presenter can edit the copy. Put the speaker notes for each slide in the slide's notes field.
2. **A PDF export** of the same deck. Include the hidden backup slide as the last page.
3. **A 60-second speaker script** as a one-page document (Markdown or PDF), with timestamps, the exact words, and stage directions.
4. **A live-demo checklist** as a one-page document. It covers setup, the run sheet, and the fallback procedure from §6.

Hard rules:
- **Do not invent anything.** No statistics, market sizes, traction, users, partners, performance numbers or features beyond what §2 lists as working. If a placeholder is needed, label it clearly (for example `[SCREENSHOT S2 — pancakes placed]`) and never fake it.
- **Ruthless minimalism.** No bullet lists on screen, no feature grids, no team slide, no "problem / solution / market / ask" template, no stock "startup" illustrations, no decorative gradients, no clip-art icons. The food and the app are the heroes.
- **The whole thing must fit in 60 seconds**, including the live demo and natural pauses. The script in §5 is about 110 spoken words. Do not add words.

---

## 1. The product in one breath

**FoodAR: see it before you order.**
At a restaurant, you point your iPhone at the table and the dishes on the menu appear on it in augmented reality, at their real serving size. You swipe between dishes in the same spot, read what's in them, and then order from the waiter as usual. It's designed to launch from a QR code on the table as an **Apple App Clip**, so there's no app to install, no account and no payment. It sits on top of the restaurant's existing menu and changes nothing about how service works.

**The problem it solves.** Menus are text. Abroad, or with unfamiliar dishes, words don't tell you what will arrive or how big it is. Photos help with appearance but not with scale or presence. FoodAR lets diners **choose with their eyes**.

**Business model** (one sentence, if time allows): restaurants pay for the service; diners use it free. Do not invent pricing.

---

## 2. Verified facts about the build (use only these)

FoodAR is a **native iPhone app**: Swift, SwiftUI, RealityKit and ARKit, with no third-party code, no server, no account and no network dependency. Everything is bundled and works offline. It is installed and running on the presenter's **iPhone 15 Pro (iOS 27)**.

**Confirmed working on the presenter's iPhone:**
- **Launch:** the app opens straight into the restaurant, with no login or onboarding.
- **Placement:** the live camera finds the table, and a dish is placed in AR on the real table.
- **Design:** the Liquid Glass interface (Apple's iOS 26+ design language).
- **Clip sharing:** a **5-second clip** records only the AR scene (camera plus dish, with none of the app's buttons) and opens the iOS share sheet. Instagram, X, Threads, Reddit, Messages and AirDrop appear there for whatever is installed.

**Implemented and installed; the presenter will confirm these in rehearsal:**
- **Swipe browsing:** swipe the dish card or the camera view, or tap ‹ ›. The next dish replaces the current one **on exactly the same spot on the table**. The world anchor stays fixed and only the dish changes. The name and price on the card always match the dish on the table.
- **TrueScale:** each 3D model is normalised to a set real-world footprint and rests on the table surface. Sizes are labelled honestly as *"Illustrative size · approx. 29 cm"*. The app never says "Actual size" unless the restaurant has measured the dish. Pinch-to-resize is deliberately disabled, so the size you see is the size on the menu.
- **Original menu names:** each dish shows its English name plus its name as printed on the local menu, for example *Kanelbulle*.
- **Ingredients & details sheet:** ingredients and allergens, always followed by "confirm with staff" wording. The app never implies a dish is allergen-free.
- **Share Photo:** captures the clean AR scene. **Share [Restaurant] · App Clip link** shares the restaurant's link.
- **Ratings (sample data):** every dish card shows stars out of 5 with a review count (pancakes ★ 4.7 · 1,284, kanelbulle ★ 4.9 · 2,113, bagel ★ 4.2 · 404). **These numbers are invented for the demo.** The app's details sheet says "Sample ratings for this demo, not real diner reviews." Never call them Google reviews or real reviews, never show them as evidence on a slide, and never quote them as traction. The *feature* (social proof that helps with decision paralysis) is real; the numbers are placeholders.
- **Reposition:** a button for re-placing the dish, plus calm guidance such as "Finding your table…", "Tap to place" and "Move your phone slowly".
- **Fallback:** a "Menu preview" with dish renders if camera access is off or the device can't do AR.

**Built but NOT demonstrable today — do not claim these work live:**
- **App Clip.** The App Clip target compiles and a QR table card exists, but the App Clip was not signed or launched from the QR today. Signing needs a paid developer team that wasn't active in time. Talk about it as the **product design** ("built to launch as an App Clip") and never say "scan this now".
- **Multiplayer.** A shared-table prototype (seeing friends' dishes) exists on a branch but is untested. Do not mention it, except optionally as one word of vision on the closing slide (see §5, slide 3).

**The demo menu** for the restaurant **"Lilla Fika"** ("little fika", the Swedish coffee-and-pastry break) is fictional sample data with real 3D models:

| # | English name (card) | Local menu name (shown in italics) | Price | Illustrative size | 3D model |
|---|---|---|---|---|---|
| 1 | Blueberry & Walnut Pancakes | *Amerikanska pannkakor med blåbär & valnötter* | £9.50 | approx. 29 cm | Photorealistic photogrammetry: a tall stack with blueberries and walnuts on a plate with a fork |
| 2 | Cinnamon Bun | *Kanelbulle* | £3.75 | approx. 10 cm | Photogrammetry scan of a glazed, twisted bun |
| 3 | Hackathon Bagel | *Sista minuten-bagel* ("last-minute bagel") | £4.04 (a "404 / price not found" joke) | approx. 14 cm | A salt beef bagel with pickles and rocket, **scanned on an iPhone at this hackathon, today, by the presenter** |

That third dish is a real asset that judges will love. It proves a restaurant can digitise a dish in minutes with the phone in its pocket, using Apple's Object Capture. That makes the product feel ready for the real world rather than a lab demo.

---

## 3. What makes FoodAR different (use these, in this order of importance)

1. **Scale is the point, not the effect.** A photo can't tell you whether the pancakes are a snack or a meal. On your actual table, next to your actual glass, you know instantly. Because pinch-zoom is disabled, the size you see is the honest size.
2. **"Same spot, different portion."** Swiping keeps the anchor fixed and swaps only the dish. That makes direct, physical comparison effortless, and it's the hero interaction.
3. **It respects the language barrier.** The local name (*Kanelbulle*) sits next to a plain-language description, so you learn what the word means by seeing it.
4. **Zero friction (by design).** It's an App Clip from a table QR code: no download, no account, no ordering or payment system to change. The restaurant keeps its menu, waiters and service.
5. **Restaurants can create content with an iPhone.** The bagel was scanned today.
6. **Every share is marketing.** Clean AR photos and clips go straight to Instagram, X, Threads or Reddit through the native share sheet.
7. **Apple-native craft.** Liquid Glass, controls within thumb reach, VoiceOver labels, Dynamic Type, Reduce Motion, haptics, honest allergen and size wording.

---

## 4. Visual identity and style guide (taken from the actual app)

**Positioning:** an Apple keynote meets a calm, premium Scandinavian café. Lots of negative space, one idea per slide, confident type, real food.

### Colour (exact values from the app's design system)
| Token | HEX | Use in the deck |
|---|---|---|
| Forest | `#344B38` | Primary brand colour; full-bleed background of the brand and closing slides |
| Forest (icon gradient) | `#4A684F` → `#2E4733` → `#1A2C1E` | Only behind the app icon or as a very subtle vignette, never as decoration |
| Cream | `#F6F4EC` | Light slide background (menu slide), cards |
| Oat | `#C6A786` | Thin rules, small accents. Never body text (low contrast) |
| Charcoal | `#242824` | Primary text on cream |
| Secondary | `#62685E` | Secondary text on cream |
| Sage | `#B2CFAA` | The app's brand accent on dark glass; small highlights on Forest backgrounds |
| White | `#FFFFFF` | Text on Forest |
| Golden crust | `#F0CB92` / `#D9A468` / `#A8713F` | From the icon's cinnamon bun. Only if a warm accent is unavoidable |

No other colours. No purple, blue or neon "AR" gradients.

### Typography
- The app uses Apple's system font, **SF Pro**. In the deck, use **SF Pro Display** for headlines and **SF Pro Text** for small copy. If those aren't installed where the deck is built, fall back to **Inter**, then **Helvetica Neue**, and say in the delivery notes which font was used.
- The app's own scale is: dish name 25 pt semibold, price 22 pt semibold with monospaced digits, body 15 pt regular, metadata 12 pt semibold uppercase, buttons 17 pt semibold. Translate that hierarchy to slide sizes:
  - Hero headline: 60–72 pt, Semibold, tight tracking (−1 to −2%), sentence case, no full stop on single-line headlines unless stated.
  - Supporting line: 24–28 pt, Regular, Secondary colour on cream, or white at 80% on Forest.
  - Small labels (captions, slide 3 footer): 14–16 pt, Semibold, uppercase, letter-spaced +6%.
- **The menu prop on slide 1** may use a restrained serif to feel like a real printed café menu: **New York** (Apple's serif), falling back to **Georgia**. This is the only serif in the deck.

### Logo and brand
- There is no wordmark file. The brand mark is the **app icon** (§8, A1): a frosted-glass plate holding a golden kanelbulle, framed by four cream AR viewfinder corners, on a forest-green gradient. Always show it as an iOS-style rounded square (continuous corner radius of about 22.4% of its width) with a soft shadow. Never recolour or crop it.
- Wordmark: type "FoodAR" in SF Pro Display Semibold, with "Food" and "AR" in the same weight and colour, no special treatment.
- Tagline: **"See it before you order."** It always closes the pitch.

### Shape, spacing and styling
- **Corner radii** match the app: large panels 26 px, inner elements 16 px, buttons capsule-shaped.
- **Spacing** follows the app's 8 / 12 / 16 / 24 rhythm. Outer slide margins are at least 96 px on a 1920 × 1080 canvas (about 0.67 in).
- **Liquid Glass:** where a caption has to sit over a photo, use one frosted-glass panel: about 20 px blur, a white fill at 10–14% opacity, a 1 px white hairline at 25%, radius 26. At most once per slide.
- **Device mockups:** iPhone 15 Pro, Natural Titanium. Use Apple's official product bezels from Apple Design Resources if available; otherwise a clean, accurate, flat bezel. No angled or floating 3D phone renders, and no fake reflections.
- **Imagery:** real food, real tables, warm natural light. Only use the provided renders and screenshots. If a photo is missing, leave a labelled placeholder rather than using stock imagery of other food.

### Motion
- Default transition: **Fade**, 0.4 s. Use **Morph** where specified in §5. No cube, flip, zoom-bounce or particle transitions.
- Build animations: only where specified, 0.3–0.5 s, ease-out.

---

## 5. The 60-second presentation

**Creative concept: "The menu is the hook, the phone is the pitch."** The deck only bookends the demo. Three slides, about 20 seconds of slides and about 34 seconds of live AR. The judges first feel the problem, reading a menu they can't understand, then watch it solved on a real table.

Timing budget (a spoken pace of about 2.3 words per second, with pauses built in):

| Time | Moment | Screen |
|---|---|---|
| 0:00–0:08 | Hook: the unreadable menu | Slide 1 |
| 0:08–0:13 | The promise | Slide 2 |
| 0:13–0:47 | Live demo (34 s) | iPhone mirrored full screen |
| 0:47–1:00 | Close | Slide 3 |

### Slide 1 — "Menyn" (the hook) · 0:00–0:08
- **Purpose:** make every judge feel the problem in under five seconds. No logo and no English on screen, on purpose.
- **Visual:** full-bleed **Cream `#F6F4EC`**. Centred, a café menu typeset like a real printed menu in **New York/Georgia**, Charcoal:
  - Top, small caps, letter-spaced, Secondary: `LILLA FIKA`
  - A thin Oat rule, 120 px wide.
  - Three lines, each with the dish on the left and the price aligned right, joined by dot leaders, 34–40 pt:
    - `Amerikanska pannkakor med blåbär & valnötter ······ 9,50`
    - `Kanelbulle ······ 3,75`
    - `Sista minuten-bagel ······ 4,04`
  - Nothing else. No headline, no images.
- **Build:** the menu fades in at 0.4 s.
- **Speaker notes (say exactly):** "You're in Stockholm. You're hungry. This is the menu. *[beat]* What are you ordering… and how big is it?"
- **Transition to slide 2:** Morph. The menu text drifts up and fades out while the Forest background floods in from the bottom (about 0.6 s).

### Slide 2 — "Choose with your eyes." · 0:08–0:13
- **Purpose:** name the product and its promise in one line, then hand over to the phone immediately.
- **Visual:** full-bleed **Forest `#344B38`**. The app icon (A1) centred at about 220 px with a soft shadow. Below it, 48 px gap, the headline in white SF Pro Display Semibold 64 pt: **Choose with your eyes.** Below that, Sage `#B2CFAA` 22 pt Semibold, letter-spaced: **FoodAR**.
- **Speaker notes:** "FoodAR lets you choose with your eyes. *[lift the phone]* Watch."
- **Transition:** the presenter switches to the mirrored iPhone (see §6 for the switch). The deck stays on slide 2 underneath.

### Live demo — 0:13–0:47 (34 s, on the mirrored iPhone)
The app is already open on the AR camera, pointed at the table, in the **"Tap to place"** state (see the §6 prep). The dish card shows the pancakes.

| Time | Action on the phone | Say |
|---|---|---|
| 0:13–0:19 | Tap **Tap to place**. The pancake stack appears on the table, with a subtle haptic. | "Amerikanska pannkakor — blueberry pancakes. On my table, at real size." |
| 0:19–0:25 | Slowly move the phone in a half-circle around the plate, low and close. | "It's not a photo. It's sitting right here." |
| 0:25–0:32 | **Swipe left** on the card. The **Kanelbulle** replaces the pancakes in the same spot and is much smaller. Pause for one second on the size difference. **This is the wow moment.** | "Kanelbulle — a cinnamon bun. Same spot. Totally different portion." |
| 0:32–0:40 | **Swipe left** again. The **Hackathon Bagel** appears, with the card showing £4.04 and *Sista minuten-bagel*. | "And this bagel? We scanned it here, this afternoon, with an iPhone." *(expect a laugh; let it land)* |
| 0:40–0:47 | **Optional, only if at or before 0:38:** tap **Share → Share Photo**. The iOS share sheet slides up with Instagram, Messages and more. Close it. **If behind time, skip this beat** and go straight to slide 3. | "Every photo a diner shares is marketing for the restaurant." |

Demo principles: let the AR do the talking. The presenter's eyes stay on the phone, and the words follow the action, never ahead of it. Never apologise for tracking; if the dish takes a moment, say "finding the table…" calmly.

### Slide 3 — "See it before you order." · 0:47–1:00
- **Purpose:** turn the demo into a product that could exist tomorrow: how diners get it, who pays, and the line they'll remember.
- **Visual:** full-bleed **Forest**. Left half: the **table card** image (A2), small, about 38% of slide height, tilted 6–8° and resting on a subtle cream "tabletop" shadow, as if it's on a table. It must **not** be large enough to scan comfortably, because the QR points at a placeholder domain. Right half, left-aligned:
  - Label, Sage, 15 pt uppercase letter-spaced: `APP CLIP · NO DOWNLOAD · NO ACCOUNT`
  - Headline, white, 64 pt Semibold, two lines: **See it before / you order.**
  - Supporting line, white at 75%, 24 pt: **Restaurants pay. Diners just look.**
  - Bottom right: the app icon at 64 px plus "FoodAR" in 20 pt Semibold.
  - Optional, and only if it doesn't crowd the slide: a final tiny line in Sage 16 pt, **Next: the whole table, together.** It points at the multiplayer vision without claiming it. Cut it if anything feels busy.
- **Builds:** the card fades in first, then the headline at +0.3 s, then the supporting line at +0.6 s.
- **Speaker notes:** "In a restaurant, it's one QR code on the table — an App Clip. No download, no account. Restaurants pay; diners just look. *[beat]* FoodAR. See it before you order."
- **End:** hold on this slide in silence. Don't say "thank you" until the judges react.

### Hidden backup slide B — "Recorded run" (not part of the 60 s)
- Full-bleed black with the backup screen recording (V1) centred in an iPhone 15 Pro bezel. Set it to play automatically and muted. Its speaker notes repeat the demo script.
- Use it only if live AR or the mirroring fails (see §6, fallback).

### Spoken script on one page (about 110 words; the exact text for deliverable 3)
> **0:00** You're in Stockholm. You're hungry. This is the menu. … What are you ordering — and how big is it?
> **0:08** FoodAR lets you choose with your eyes. Watch.
> **0:13** Amerikanska pannkakor — blueberry pancakes. On my table, at real size.
> **0:19** It's not a photo. It's sitting right here.
> **0:25** Kanelbulle — a cinnamon bun. Same spot. Totally different portion.
> **0:32** And this bagel? We scanned it here, this afternoon, with an iPhone.
> **0:40** *(optional)* Every photo a diner shares is marketing for the restaurant.
> **0:47** In a restaurant, it's one QR code on the table — an App Clip. No download, no account. Restaurants pay; diners just look. … FoodAR. See it before you order.

---

## 6. Live-demo checklist (deliverable 4: format it as a one-page checklist)

**Prepare (T-minus 15 min):**
- [ ] The iPhone 15 Pro is charged above 80%, with Do Not Disturb on, notifications silenced, and brightness and volume at 100%.
- [ ] Screen mirroring uses **QuickTime Player over a USB-C cable** (File → New Movie Recording → the ⌄ next to Record → choose the iPhone as camera). It's reliable without venue Wi-Fi. Set the window to full screen on the presentation display and hide the controls. As a second choice, use AirPlay to the venue screen.
- [ ] FoodAR has camera permission granted (open it once beforehand).
- [ ] The **table** is matte, well lit, with no glass or mirror top and no busy pattern. Put a real plate, cup or fork next to the placement spot for scale.
- [ ] Force-quit and reopen FoodAR 2 minutes before you're on. Let it find the table until **"Tap to place"** shows, with the pancakes on the card. If the screen dims, keep the phone awake by gently moving it.
- [ ] **Rehearse the whole 60 seconds three times with a stopwatch**, including swiping to the bagel and back to the start. Reset with **Reposition** (left button above the card) or by swiping back to the pancakes.
- [ ] Record the backup video **V1** during the final rehearsal: a 25–30 s iPhone screen recording of the full demo path. Put it on hidden slide B.

**Switching between deck and demo:**
- The deck runs full screen in PowerPoint and QuickTime is open behind it. At "Watch.", press **⌘-Tab** to QuickTime. At 0:47, press **⌘-Tab** back to PowerPoint and advance to slide 3. Rehearse this switch and nothing else for two minutes.
- No-switch alternative, if the venue gives you a document camera or a phone-friendly display: hold the phone toward the judges and skip mirroring entirely.

**If something fails (decide in under 2 seconds and never debug on stage):**
- **AR doesn't find the table within about 4 s:** say "Let me show you one I recorded earlier, on this table, today" and jump to hidden slide B (V1). Narrate it with the same script.
- **Mirroring fails:** hold the phone up to the judges, keep the same script, then go to slide 3.
- **Dish loads slowly:** keep talking ("finding the table…"). The card already shows the dish name.
- **If a judge asks about the star ratings:** "Those are sample numbers for the demo; in a restaurant they'd come from its own diners."
- **Never** scan the QR on stage or invite judges to scan it. It points at a placeholder domain, and the App Clip isn't signed yet.

---

## 7. Judge's-eye review (already applied: keep these decisions)

- **Cut on purpose:** the feature list, the allergen sheet, the App Clip QR scan, multiplayer, accessibility details and the team slide. Each was true but would cost seconds without increasing desire. If a judge asks afterwards, the presenter can show allergens (tap "Ingredients & details") or the share sheet in five seconds.
- **The hook is felt, not explained:** no English on slide 1 forces every judge into the tourist's position.
- **One wow moment:** swiping pancakes to kanelbulle in the same spot shows scale, which is the reason AR is genuinely useful here. Make sure the deck and script never compete with that moment.
- **Credibility beat:** "scanned here this afternoon, with an iPhone" answers the judges' unspoken question, "where does the 3D content come from?", and gets a laugh.
- **Commercial clarity in five words:** "Restaurants pay. Diners just look."
- **Honesty:** sizes are called *real size* in speech, while the app labels them *illustrative*. Do not put "actual size", "true size" or any accuracy claim on a slide. "On my table, at real size" describes how the experience feels, and the app shows its own honest label.

---

## 8. Assets (the presenter will attach these files)

| ID | File | What it is | Use |
|---|---|---|---|
| A1 | `Branding/FoodAR-AppIcon-1024.png` (1024×1024) | The app icon: glass plate, kanelbulle and AR corners on forest | Slides 2 and 3 |
| A2 | `Demo/foodar-table-card.png` (1240×1748, cream) | Printed table card: "Lilla Fika — See our food in 3D", QR code, "Point your iPhone camera at the code" | Slide 3, small and tilted. Never scannable-large. |
| A3 | `FoodAR/Resources/Thumbnails/pancakes.png` (512×512) | Render of the real pancake model on cream | Backup or optional |
| A4 | `FoodAR/Resources/Thumbnails/cinnamon-bun.png` (512×512) | Render of the real kanelbulle model | Backup or optional |
| A5 | `FoodAR/Resources/Thumbnails/hackathon-bagel.png` (512×512) | Render of the bagel scanned today | Backup or optional |

All paths are relative to the FoodAR repository: `/Users/danielbe/Code/FoodAR/` on the presenter's Mac, or `github.com/bernardodr/FoodAR` on branch `main`.

**Screenshots and video the presenter will capture on the iPhone during rehearsal** (side button + volume up for stills, Control Center → Screen Recording for video). Create clearly labelled placeholders with these IDs:
- **S1** Scanning: reticle on the real table, "Tap to place" button, pancakes card (Liquid Glass UI).
- **S2** Pancakes placed on the table, with the card visible: hero image.
- **S3** Kanelbulle placed in the same spot: size contrast.
- **S4** Hackathon Bagel placed, card showing "£4.04" and *Sista minuten-bagel*.
- **S5** Share menu open: *Share Photo · Share 5-Second Clip · Share Lilla Fika (App Clip link)*.
- **V1** A 25–30 s screen recording of the full demo path, for hidden slide B.
- **C1** One 5-second clip exported from the app's own **Share → 5-Second Clip** (AR scene only, no UI). Optional b-roll for slide B.

The three main slides must work **without** S1–S5. They're only needed for the backup slide and any appendix. Do not create an appendix unless asked.

---

## 9. Quality bar before you hand over

- [ ] Three presentation slides plus one hidden backup. Every slide passes the "three-second glance" test.
- [ ] Only the colours and fonts in §4; nothing is decorative without a purpose.
- [ ] Spoken words come to 110 ± 10, and the script with timestamps adds up to 60 s.
- [ ] No invented numbers, claims or features. App Clip and multiplayer are worded exactly as in §2 and §5.
- [ ] The speaker notes in the .pptx match the script word for word.
- [ ] Deliverables: `FoodAR-Pitch.pptx`, `FoodAR-Pitch.pdf`, `FoodAR-Script.md` (or .pdf), and `FoodAR-Demo-Checklist.md` (or .pdf).
