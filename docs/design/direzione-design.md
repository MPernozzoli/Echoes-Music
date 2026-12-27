# Echoes Music: design direction and specification

Target: SwiftUI, iOS / iPadOS / macOS / visionOS 26.4. Every string is given as **IT / EN**.
Sections: 1 Identity · 2 Tokens · 3 Navigation · 4 Screens · 5 Honesty · 6 Accessibility · 7 Implementation · 8 Open decisions.

---

## 1. Identity

**The governing principle, decided by the owner (27 December 2026). It overrides anything below that contradicts it.**
**Echoes is a friend who is obsessed with music, not a search tool.** You tell them what is on your mind and they hand you the perfect soundtrack. It has to feel like magic. So nothing on the moment page or in the player may expose the machinery: no modes, no selectors, no filters, no words the system "read" in the request, no names of pipeline steps, no labels about sources, indexes or ordering. What the engine understood stays inside the engine. When something has to be said for honesty's sake (a comparison made by style, Apple Intelligence not available), the friend says it, in a sentence, only when it matters. Settings, Privacy and the paywall are the places for plain facts, and they keep them.
In Italian, searching happens **su Apple Music**, never *in* (opening a song *in Apple Music*, the app, stays).

**The idea: a real echo gives you back the end of your own sentence.** Echoes is a page, not a chat. You write what you feel in large type directly on an empty page. When you send it, your words do not fly into a bubble: they stay where you wrote them, and *the last line repeats beneath itself, flatter and fainter each time*. The songs arrive where the echo fades out. The first song is the largest and the following ones step down in size, so a result has the same shape as the sound: strong, then decaying.

**What makes it unmistakable**
1. **The echo trail** (§2.7). It is the one signature. It appears in three places only: a sent phrase, the paywall headline, and the first-run page.
2. **The user's words are the headline.** Nothing else on screen is set as large. Apple Music leads with artwork; AI chats lead with the assistant. Here the person leads.
3. **Decay as layout.** Songs chosen for the person's words shrink from first to last. A song, album or artist that was simply asked for is a uniform list. The layout says it, so no label has to.

**Colour world:** the Dolomites at *enrosadira*, the minutes when cold rock turns ember at dusk. Cold blue-grey ground, night-blue ink, one ember light. It keeps the brand's orange and the icon's indigo night with a peach core.

**Rejected on purpose**
- The unused `EchoesPalette` (parchment, ember, warm charcoal, radial glows). Cream plus terracotta is today's default "tasteful" look, and it is unrelated to sound. Keep the ember, drop the cream.
- Purple gradients, sparkle icons, card grids, blurred-artwork backgrounds, chat bubbles, avatars, a typing indicator, emoji.

**Voice.** On the moment page Echoes speaks as that friend: first person, warm, specific, short, in the person's language, with a little wit while waiting ("Cerco la tua", "Non mollo"). That covers the waiting lines (§4.5), the reply that comes with the songs (§4.6) and what is said when something goes wrong (§4.15). Never a system summary, never tags, no exclamation marks, no emoji, no sparkles, and never a claim that is not true: no line says lyrics are being read unless they are, and none claims to listen to anything. Everywhere else (Raccolta, Settings, Privacy, paywall) the voice is plain, short, sentence case, without "I".

**Vocabulary (use these words and no synonyms)**

| Concept | IT | EN |
|---|---|---|
| a chat | momento | moment |
| the archive (sidebar) | Raccolta | Collection |
| favourite (verb / state / list) | Tieni / Tenuto / Brani tenuti | Keep / Kept / Kept songs |
| positive / negative feedback | È questo / Non è questo | This is it / Not this |
| what the person sends (the word is for Settings and the paywall only) | richiesta | request |
| random start | Sorprendimi | Surprise me |

*Keep* saves a song. *This is it* teaches the current moment. They are separate actions and never trigger each other.

---

## 2. Design tokens

### 2.1 Colour
Asset-catalogue colour sets with Any/Dark. Ratios are computed WCAG values against `ground / raised / sunken`.

| Role | Light | Dark | Use | Contrast light | Contrast dark |
|---|---|---|---|---|---|
| `ground` | `#E8EBF0` | `#141A33` | every main surface | – | – |
| `raised` | `#F6F7FA` | `#1F2747` | sheets, popovers, grouped rows | – | – |
| `sunken` | `#D9DEE7` | `#0E1328` | artwork placeholder, pressed row | – | – |
| `ink` | `#171C30` | `#EEF0F6` | primary text and icons | 14.1 / 15.7 / 12.5 | 15.0 / 12.8 / 16.1 |
| `ink2` | `#474E65` | `#B6BDD3` | artist, reading text | 6.9 / 7.7 / 6.1 | 9.2 / 7.8 / 9.8 |
| `ink3` | `#5A627A` | `#969EB9` | metadata, placeholder | 5.1 / 5.7 / 4.49 | 6.4 / 5.5 / 6.9 |
| `line` | `#BFC6D3` | `#343D63` | decorative hairline only | 1.4 | 1.6 |
| `edge` | `#7A8297` | `#747DA0` | outline that identifies a control | 3.2 / 3.6 / 2.8 | 4.2 / 3.6 / 4.5 |
| `glow` | `#A83A2C` | `#FF9A70` | the accent: tint, playing, echo, send fill | 5.3 / 5.9 / 4.7 | 8.3 / 7.0 / 8.9 |
| `onGlow` | `#FFFFFF` | `#171C30` | content on a `glow` fill | 6.3 | 8.1 |
| `danger` | `#A3172A` | `#FF8F8F` | destructive labels only | 6.5 | 7.8 |

Rules
- **`glow` means "alive":** the playing song, the send button, the one primary action, the echo, a positive mark. If more than about three things glow on a screen, something is wrong. Toolbar and overflow icons are `ink`, not tinted.
- No text in `ink3` on `sunken`. No control outlined in `edge` on `sunken` in light mode.
- `danger` and `glow` are close in hue in light mode, so destructive actions always carry a word and `role: .destructive`; never colour alone.
- Artwork is the only other colour. Never sample it to tint surfaces.
- No gradients anywhere, with one exception: the liquid of the wait (4.5), which is one continuous field of colour and nothing else on the page.
- Set `AccentColor` to `glow` and replace every `.tint(.pink)` / `.pink` (`ContentView`, `Echoes_MusicApp` preview branch, `EchoesViews`, `AppleMusicShell`).
- Increase Contrast variants: `ink2`→`ink`, `ink3`→`ink2`, `line`→`edge`.

### 2.2 Typography
Two voices: **the person's words** in a display face, **everything else** in SF Pro.

Display face: **Bricolage Grotesque** (Google Fonts, SIL Open Font License 1.1: free to embed in an app; ship the licence text and list it under Settings › Acknowledgements). Its irregular, slightly notched forms sound like a voice rather than a system, and its wide low letterforms stay readable when the echo flattens them. Bundle two static files only: Bold at the largest optical size, SemiBold at the 24pt optical size. Check the PostScript names inside the files; do not assume them.

Fallback, and what to build with until the font files are in the project: SF Pro Bold, tracking −0.4. Route all display text through one function so the swap is one line. The echo has been test-rendered in SF Pro and holds up.

| Role | Font | Default size | `relativeTo` | Use |
|---|---|---|---|---|
| `phraseXL` | display Bold | 40, line spacing −2 | `.largeTitle` | first phrase of a moment, up to 60 characters; the blank page |
| `phraseL` | display Bold | 30 | `.title` | 61–140 characters; paywall headline on compact width |
| `phraseM` | display SemiBold | 22 | `.title2` | over 140 characters; every refinement turn |
| `momentTitle` | display SemiBold | 17 | `.headline` | rows in Raccolta, "from this moment" in the player |
| `songLead` | SF Semibold | `.title3` | – | song 1 |
| `song` | SF Medium | `.body` | – | songs 2+ |
| `reading` | SF Regular | `.body` | – | the reply sentence |
| `meta` | SF Regular | `.subheadline` | – | artist |
| `fact` | SF Regular | `.footnote` | – | genre, year, status. `monospacedDigit()` for times |
| `action` | SF Medium | `.subheadline` | – | text buttons |

- The display face is **only** for words the person wrote, moment titles, and the few headlines written as such in §4. Never for buttons, songs or settings.
- Sizes scale with `Font.custom(_:size:relativeTo:)`. Cap `phraseXL`/`phraseL` at `.accessibility2`; body text is never capped.
- Choose the phrase size once, when sent. It never resizes afterwards.
- No all-caps, no letter-spaced labels.

### 2.3 Spacing and size
Scale: 4, 8, 12, 16, 20, 28, 44, 72. Page margin: 20 compact, 28 regular. Between turns: 72. Phrase to echo: 2. Echo to reading: 16. Reading to songs: 28. Minimum hit area 44×44 (iOS), 60×60 (visionOS), 28 high (macOS).

### 2.4 Radius (continuous)
Artwork: 14 at 148pt, 9 at 72pt, 7 at 52pt, 6 at 40pt or less. Dock and controls: capsule; the dock becomes radius 26 when multi-line. System sheets keep their own radius. Rows have **no** container.

### 2.5 Materials
- Glass belongs to things that float over scrolling content: system bars and **the dock**. Nothing else. No glass on rows, results, the paywall or Settings.
- `glassEffect(.regular)`, untinted. Player strip and composer sit in one `GlassEffectContainer(spacing: 8)`.
- Never put glass on glass: controls inside the dock are plain, except the filled send circle.
- Reduce Transparency: use the system's own adaptation. If a custom background is ever added, substitute solid `raised` with a 1pt `edge` stroke.

### 2.6 Icons (SF Symbols, `.medium` weight, monochrome)

| Meaning | Symbol |
|---|---|
| New moment | `square.and.pencil` |
| Photo | `photo` |
| Send / stop | `arrow.up` / `stop.fill` in a 36pt `glow` circle |
| Keep / kept | `bookmark` / `bookmark.fill` |
| This is it / not this | `checkmark` / `xmark`, always beside their words |
| Playing | `waveform`, `.symbolEffect(.variableColor.iterative, isActive: isPlaying)` |
| More | `ellipsis` |
| Apple Music library | `plus` |
| Catalogue | `magnifyingglass` |
| Settings | `gearshape` |
| Queue / AirPlay | `list.bullet` / system route picker |

Banned: `sparkles`, `wand.and.*`, `heart`, `shuffle` for Surprise me (nothing is being shuffled), `bubble.*`, `person.crop.circle` (there is no account). **"Sorprendimi" is a word, not an icon.**

### 2.7 The echo trail
Three copies of the **last rendered line only**, drawn downwards from its baseline.

| Copy | Height | Opacity |
|---|---|---|
| 1 | 0.62 × line | 0.60 |
| 2 | 0.38 × line | 0.34 |
| 3 | 0.23 × line | 0.19 |

Width never changes. Colour is `glow`. Total height is about 1.25 line heights; reserve it as real bottom padding.

This recipe was compiled and rendered in light and dark. Use two layers: tinting a single text with `.colorMultiply` works in dark mode but turns grey-brown on dark ink.

```swift
struct EchoTrail: TextRenderer {
    var strength: Double = 1            // animatable
    var animatableData: Double { get { strength } set { strength = newValue } }

    func draw(layout: Text.Layout, in ctx: inout GraphicsContext) {
        guard let last = layout.last else { return }
        let r = last.typographicBounds.rect
        var y = r.maxY + 2, h = 0.62, o = 0.60
        for _ in 0..<3 {
            var c = ctx
            c.opacity = o * strength
            c.translateBy(x: 0, y: y)
            c.scaleBy(x: 1, y: h)
            c.translateBy(x: 0, y: -r.minY)
            c.draw(last)
            y += r.height * h; h *= 0.61; o *= 0.56
        }
    }
    var displayPadding: EdgeInsets { .init(top: 0, leading: 0, bottom: 120, trailing: 0) }
}

Text(phrase).font(.phraseXL).foregroundStyle(.ink)
    .background(alignment: .topLeading) {
        Text(phrase).font(.phraseXL).foregroundStyle(.glow)
            .textRenderer(EchoTrail(strength: s))
            .accessibilityHidden(true)
    }
```
The back layer draws only the trail. `displayPadding` must exceed the trail height at the largest type size (scale it with `@ScaledMetric`).

**States**
- *Sent and working:* the trail pulses; each copy peaks 0.16s after the one above, one cycle every 1.8s.
- *Result arrived:* one last pass, then it rests at `strength` 0.45 on the newest turn.
- *Older turns:* `strength` 0, and the reserved space collapses to 0.
- *Paywall only:* 8 copies, height ×0.86 and opacity ×0.82 per step. "Unlimited" is drawn, not explained.

### 2.8 Motion

| Event | Animation |
|---|---|
| Standard state change | `.spring(duration: 0.35, bounce: 0.10)` |
| Dock morph, player expand | `.spring(duration: 0.45, bounce: 0.12)` |
| Songs arriving | each fades in from 12pt below, 0.40s ease-out, 60ms stagger, first five only; the rest arrive with the fifth |
| The waiting liquid into the first cover | 0.62s: its masses travel to the cover, the far ones leaving last; the shape rises where they land, round first, its corners last; the cover fades up through it from 0.37s (0.22s). Rows two to five wait 0.42s more. See 4.5 |
| The waiting liquid dispersing | 0.50s: it thins, spreads by a tenth and is gone |
| The liquid becoming what suits the request | 1.8s, every property travelling at once; never a cut |
| Trail in | 0.25s ease-out |
| Row folding after "Not this" | 0.30s ease-in-out |
| Stage text change | `.contentTransition(.opacity)`, 0.20s |

Content is interactive from the first frame. Nothing loops except the working trail and the playing waveform; the waiting liquid moves for as long as the wait lasts but does not repeat.

**Reduce Motion:** trail appears static at full strength with no pulse; the waiting liquid is one still form with a slow breath and fades instead of pouring; songs and stages cross-fade in 0.20s without offset or stagger; player uses the system's reduced transition; waveform is static.

### 2.9 Haptics (`sensoryFeedback`, iPhone only)

| Event | Feedback |
|---|---|
| Send | `.impact(weight: .light)` |
| Result arrived | **the echo:** three light impacts at intensity 0.7, 0.4, 0.2, 90ms apart |
| This is it / Not this / undo | `.selection` |
| Keep | `.impact(weight: .light, intensity: 0.6)` |
| Purchase complete | `.success` |
| Request failed | `.warning` |

No haptic for play, scroll, or stage changes. The arrival haptic plays only when the app is in the foreground.

---

## 3. Information architecture

**The four tabs go.** Home has no content of its own, Echoes is the product, Library and Search are secondary. The tab bar also makes the app read as Apple Music and causes the overlap bug in `TODO.md`, because three layers compete for the bottom edge.

**The app opens on the page. Everything else is one step behind it, in Raccolta.** One `NavigationSplitView` serves every platform:

```
Sidebar: RACCOLTA                         Detail
  Nuovo momento                    ->     Moment page (default)
  Brani tenuti            24       ->     Kept songs
  Ascoltati di recente             ->     Recently played
  Catalogo Apple Music             ->     Catalogue search
  ─ Oggi / Ieri / …                ->     that moment
  toolbar: gearshape               ->     Settings (sheet; Settings scene on Mac)
```

- **iPhone (compact):** `NavigationSplitView(preferredCompactColumn:)` set to `.detail`. The app opens on the page; the back button, or an edge swipe, reveals Raccolta. Toolbar: back at leading (VoiceOver "Raccolta / Collection"), `square.and.pencil` at trailing. The navigation title is empty on a blank page and is the moment title, inline, once there is a turn. Tapping the title opens Rename and Delete (`toolbarTitleMenu`).
- **iPad:** the same split view, sidebar visible in landscape and overlaid in portrait. Column 280 (240–340).
- **Mac:** the same, plus the menu commands in §4.14. Default window 1060×820, minimum 560×520.
- **visionOS:** the same. The dock becomes a bottom ornament.
- **iPhone Duo and resizable windows:** branch on size class and measured width only. Leave toolbar and side-control placement to the system.

**Wide spread.** When the detail column is at least 900pt wide, each turn becomes two columns: words (phrase, trail, reading, refinements) in the leading 38%, songs in the trailing 62%, gap 44, maximum total width 1120. Below 900pt, one column, maximum 680, centred.

**Which moment opens**
- Fresh page if the last activity in the active moment was more than **30 minutes** ago. Activity means a request, a play, or feedback.
- Exception: music from that moment is playing, so stay there.
- A blank page is never saved, listed or synced. Only one exists at a time.
- Sorprendimi always creates a new moment, wherever it is pressed.
- An unsent draft survives backgrounding for the same 30 minutes.

---

## 4. Screens

### 4.1 The blank page (this is Home, and the empty chat)

```
 ‹                                   ✎
 
 Che momento è?▏            <- placeholder and field, phraseXL
 
 
 Riprendi                    <- fact, ink3
 Camminare da solo in città, di notte
 Ieri, 21:40
 
 ┌────────────────────────────────────┐
 │ ▣                     Sorprendimi ↑│   dock
 └────────────────────────────────────┘
```

- The field **is** the page: a vertical `TextField` in `phraseXL`, 28pt below the toolbar, placeholder in `ink3`. It uses `glow` for the caret. While typing, it steps down at the §2.2 character limits.
- Tapping anywhere empty on the page focuses it. On launch it is **not** focused, so the page can be seen. After an explicit New moment it **is**.
- Placeholder: **Che momento è? / What kind of moment is it?**
- **With history:** the label *Riprendi / Pick up again* and the two latest moments (`momentTitle`, 2 lines, then `fact` with the time).
- **Without history:** the label *Per esempio / For example* and three examples in `reading`, `ink2`. Tapping fills the field and focuses it; it never sends.
  - Una sera d'estate che ricordo ancora, calda e un po' amara / A summer evening I still remember, warm and a little bitter
  - Qualcosa come Dreams dei Fleetwood Mac, ma più lento / Something like Dreams by Fleetwood Mac, but slower
  - L'album Kind of Blue di Miles Davis / The album Kind of Blue by Miles Davis
- **First run ever:** the placeholder carries a static echo trail until the first keystroke. Nothing explains how it works: the three examples show that a feeling, a comparison and a named album are all just written. There is no onboarding carousel. Apple Music permission is requested on the first send. (Where words are interpreted is said in Privacy, not here.)
- History and examples fade out when the field has text.

### 4.2 The dock
One floating object at the bottom of the page. Use `safeAreaBar(edge: .bottom)` if it behaves on all platforms, else `safeAreaInset`. Because it is part of the safe area, it can never cover content.

**Tools row** (all targets 44pt): photo · spacer · *Sorprendimi* (text, blank page only) · send. Nothing else: there is nothing to choose before writing.

**After the first turn** the dock also holds a text field above the tools row, in SF `.body`, 1 to 5 lines. Placeholder: **Più lento, senza voce, altri così… / Slower, no vocals, more like these…** When unfocused and empty it collapses to one row: photo, field, send.

**Player strip.** When something is loaded, a 52pt strip sits above the composer in the same glass container (§4.8). When the field is focused, the strip collapses into a 32pt artwork button with a play/pause glyph at the leading end of the tools row (44pt target). This closes the `TODO.md` bug by construction.

**Send**
- Disabled when empty: `edge` outline, `ink3` arrow. Enabled: `glow` fill, `onGlow` arrow.
- While working it becomes Stop: **Interrompi / Stop**. Stopping puts the words back in the field, and nothing is counted.
- A hardware Return sends; Shift-Return or Option-Return adds a line. The on-screen Return adds a line.
- Everything except sending stays usable while a request runs, including browsing Raccolta.

### 4.3 No openers, no modes
*Rewritten on 27 December 2026 by the owner's decision. The opener picker that stood here is gone, with its capsule, its placeholders and its footer.*

Nobody chooses how to start. The person writes, attaches a photo or taps *Sorprendimi*, and **the engine works out by itself what kind of request it is**:

- a feeling, memory, scene or description (the default);
- a named song, album or artist they simply want ("L'album Kind of Blue di Miles Davis", "Radiohead");
- music that resembles something they name, overall or for its melody, voice, genre or lyrics ("Qualcosa di simile a Dreams dei Fleetwood Mac ma più lento").

How: a small on-device model call reads the message (kind, title, artist, what should resemble), in any of the languages the app speaks. Its reading is used only as far as the message bears it out (a title or artist it gives must be words of the message), and a named song, album or artist counts only if Apple Music really has it; otherwise the words are taken as a description. Without Apple Intelligence, written rules do the same job less finely. `ListeningMode` remains the engine's and the store's name for the kind; it is never shown and its raw values are never renamed.

None of this appears on screen. The only visible trace is that the waiting lines suit the kind of request (§4.5) and that a named album arrives as its track list.

### 4.4 Photo
- Stock `PhotosPicker`. The chosen photo appears on the page above the phrase: 148pt high, original aspect ratio (width up to 220), radius 14, remove button in the corner (**Togli foto / Remove photo**).
- While analysing, below it: **Guardo la tua foto… / Looking at your photo…**
- When done, nothing is listed. What was seen in the photo stays inside the engine, like what is read in the words.
- Placeholder with a photo: **Che musica ci sta? (facoltativo) / What music fits? (optional)** Send is enabled without text. The phrase then reads **Musica per questa foto / Music for this photo**.
- Failure: **Questa foto non riesco a leggerla. Provane un'altra, o dimmi tu cosa c'è. / I can't make this photo out. Try another, or tell me what's in it.**
- The sent turn keeps a 72pt thumbnail only if the image is stored. Today only `hadPhoto` is saved; without storage show the text *Con una foto / With a photo* in `fact`.

### 4.5 Working
*Revised on 27 December 2026 by the owner's decision: the wait must be kept company, or people think the app is stuck.*

The phrase stays in place and its trail pulses. Below it, two things and nothing else:

1. **The waiting line**, `reading` in `ink`: a sentence in the friend's voice that changes every 3 seconds. The old one fades out (0.18s) before the new one fades in (0.35s, 5pt rise; plain fade under Reduce Motion), so two are never on screen together. It stands where the reply will stand.
2. **The liquid** (`Design/TakingShape.swift`, `LiquidForm.swift`, `LiquidRenderer.swift`), in everything that is left of the page: soft matter, like smoke in water, that gathers while the songs are looked for and at the end pours into the first cover. It replaced the cymatic dust on 27 December 2026, which had replaced the three-stroke echo mark the same day.

**The liquid, exactly**

- **What it is.** One continuous field, drawn in one pass: ten or so soft masses along a meandering stream (never a disc: it must not read as an orb), summed, bent by two slow currents, with smoke inside it that folds into fine threads. There are no layers, no outlines and no level at which it is cut: it feathers into `ground` over a long distance. On the night ground its body is `edge` let down into `ground` and its heart is `glow`, bleeding into the body. On the pale ground it is ink in water: a night blue made of `edge` and `ink` with its blue brought out, deeper where there is more of it, and the heart is a lit `glow`, a clean warm core; fine threads and streaks are drawn softer there, where they would read as scratches. In both the colours are mixed in Oklab so there is no grey between cold and warm; a soft light from the upper left shades it, with no glint. A fine dither keeps the dark gradients from banding. Never neon, never a rainbow, nothing that twinkles.
- **Where it lives.** It is drawn once, in the background of the page, behind every row. Its room runs from under the phrase to the bottom of the page and sideways past the column into the margins. In one column the waiting line is drawn over its top and the liquid thins out to nothing under the line, so the line reads on plain `ground` in both appearances and at every text size. In two columns (iPad, Mac) it is the trailing column, where the songs will be. In a follow-up it begins under the new phrase: earlier turns are above it and are never covered; the dock is always in front of it. Its room is never shorter than 260pt; with a long phrase or very large text the page scrolls. When a line wraps or the keyboard comes, it follows over 0.9s and never jumps.
- **Time.** A faint wisp in the first second, a body by 5s, full by about 10s, and it keeps travelling: every mass wanders on its own periods, none a multiple of another, so there is no loop to notice.
- **The engine.** When the engine's stage changes, a soft ring runs through the liquid and its masses rearrange over 2.4s, from wherever they are. Nothing says which stage it is.
- **The request.** The request's id seeds everything: two requests never look the same, the same request always does.
- **Calm.** Every frame the display has (120 a second on ProMotion: `CADisableMinimumFrameDurationOnPhone` is set), thirty in Low Power Mode. It stops when scrolled out of sight or when the app is not in front.

**What it is like follows the request** (`WaitingAtmosphere.swift`)

The wait begins before anything is understood, as a thin pale wisp. When the request has been read, the liquid flows over 1.8s into the character that suits it. That change is the only sign that something was understood: it is never named, captioned or read by VoiceOver, and the waiting line does not depend on it.

| Character | When | What is seen |
|---|---|---|
| Smoke | quiet, close, nocturnal; the default | slow even veils, a small warm heart |
| Ember | energy, release, dance, anger | it rises; the warm heart takes most of the body, cold only at the rims |
| Rain | melancholy, rain, windows, longing | cool, upright, falling in streaks; almost no warmth |
| Tide | sea, travel, open air | long silky currents lying across the page, running sideways |
| Dust | rhythm, electronics, pattern, precision, concentration; an exact lookup | fine grains standing in a thin mist of the liquid, gathered in bands along the still lines of a ringing surface (a Chladni figure); each stage change shakes them loose and they settle in a finer figure |
| Galaxy | stars, space, the night sky, wonder, vastness | a slow tilted spiral: two arms of the liquid with a lane of less beside each, a warm middle, fine stars at every depth that turn faster near the middle |

**The grains** (Dust and Galaxy) are drawn over the liquid in the same frame: one small soft quad each, placed by the clock alone, so nothing is remembered between frames. There is one for about every 48 square points of room (1,200 to 14,000), so an iPad or a Mac is as full as a phone. Three in four are `glow` in Dust; in Galaxy the warm ones are near the middle. The rest are nearly `ink`: pale on the night ground, dark on the pale one, like ink stars. They differ in size and strength (depth); the largest have a faint light of their own; one that moves fast leaves a short trail. They exist only where the liquid is, so the cloud always has the liquid's soft contour and never a rectangle, and they never twinkle. A change to or from these characters is the same 1.8s: grains come up out of the liquid as it thins to a mist, or sink back into it.

The choice costs nothing: it reads what the engine has already produced (energy, intimacy, catharsis, tension as fixed values; the words of mood and themes in the six languages only for what a request is about; the photo's cues), with the hour of the day as a tie-breaker only. A photo and Surprise choose at once (Surprise from the request's id); an exact lookup has no mood to read and gets Dust at once, unless something read says otherwise. Four more numbers bend the character: warmth, speed, density, restlessness.

**When the songs arrive** (0.62s, then the rows as in 2.8)

The masses travel to where the first cover stands, the far ones leaving last, and narrow as they go. Where they land the cover's shape rises like liquid in a mould: a circle first, its corners only at the end and never tighter than the cover's own, its edge soft until the last moment, so no rectangle is ever seen before it is the cover. Grains are drawn round and in with the liquid, each to its own place in a disc inside the shape, and are gone before the corners form; none leaves the liquid's path. The cover itself fades up through it from 0.37s; the last frame is the real artwork in its real place. The currents and the smoke calm as it pours. Rows two to five wait until the liquid has left the space they arrive in.

| Case | What happens |
|---|---|
| The artwork is not loaded yet | The liquid pours into the placeholder (`sunken`, music note); the image cross-dissolves in when it comes (0.25s) |
| Uniform rows (named artist, lyrics, keywords: 52pt covers) | The same, into the 52pt cover |
| One song | The same |
| An album listed by track number (no cover in the first row) | The liquid dissolves behind the arriving list |
| Stopped, failed, nothing found, allowance used up | The liquid dissolves: it thins, spreads a little and is gone (0.50s) |
| A follow-up while reading earlier results | If the reader was near the bottom the page moves to the new turn; if not, the *New songs* pill appears and nobody is moved. The first turn of a moment never shows the pill |
| Another moment is opened during the wait | Nothing of the liquid stays |

**Accessibility.** Reduce Motion: one composed form, still, with a slow breath of opacity (2.8s each way), drawn again four times a second so a new layout never leaves it stale; no gathering, no current, no change of character in motion; the grains stand still; on arrival it is gone in 0.16s, before the songs cross-fade in, so nothing of it lies behind them. Increase Contrast: a denser body, `ink2` in place of `edge`, the heart and the grains at full strength. Reduce Transparency: nothing to change, it uses no material. It is hidden from VoiceOver and takes no touches. Nothing flashes: the fastest change of brightness is the 0.50s dissolve.

**Cost.** One full-surface triangle and a fragment shader, then the grains as one instanced draw when there are any, compiled from its source when the app first needs it (no build-time shader tools), into a `CAMetalLayer` driven by `TimelineView(.animation)` and presented with the page's own transaction. No state changes per frame. It is drawn at no more than two pixels to a point and about 1.1 million pixels in all, so a large iPad or Mac column is drawn a little coarser, not slower. Measured on an M2 Max GPU: 1.5 to 2.5ms a frame at iPhone size (402×560 to 700pt @2x) for every character, the grains included (about 0.3ms of it). Not measured on a phone or tablet. Where Metal cannot be had, `LiquidDrawing` draws the same masses in a `Canvas` as blurred bells of colour: no currents, no smoke and no grains, but the same places, pour and dissolve.

Recordings of every case are in `docs/design/motion/` (`waiting-*.mp4`; one per character in each appearance, five transitions) and stills in `docs/design/screens/` (`*working*`).

No name of a step ("Reading your words", "Searching Apple Music"…), no words that were understood, no spinner, no skeleton rows, no percentage, no clock: elapsed time is acknowledged by what the lines say, never counted. Where the engine really is stays internal: it only decides which lines the friend may truthfully say (a line about reading lyrics appears only while lyrics are being read).

- The stop button stays in the composer for the whole wait.

**How a line is chosen** (`WaitingLines.swift`, pure; checked by `Tests/WaitingChecks.swift`):

- The kind of request comes first from the words alone (Surprise me; a photo; a follow-up; what the written rules see) and is then corrected by what the engine understood (a named song, album or artist; melody, voice, genre, lyrical theme, similar; a plain description, which without Apple Intelligence is followed word by word).
- Under 6 seconds: the kind's own set. From 6 seconds: lines that are true of what is really running, alternating with "still at it". From 12: "taking longer". From 20: "a tough one". A line never comes twice in one wait until every fitting line has been said, and never twice in a row.
- The first line depends on the request's id, so the same kind of request does not always open with the same sentence.
- VoiceOver hears the first line, not every rotation.
- Sample states: `--ui-scene working --ui-wait <kind> --ui-waited <seconds> --ui-stage <stage> --ui-seed <text>`.
- Sample endings (DEBUG): `--ui-arrive <seconds>` ends the wait after that long, with `--ui-then <scene>` (the result that arrives; `offline` and the other problem scenes for a failure; `cancel` for a stop) and `--ui-art-late <seconds>` (covers that load late); `--ui-follow` makes it a follow-up under an earlier turn. Without `--ui-stage` the stages advance at ¼, ½ and ¾ of the wait.

**The lines.** Edit them in `Localizable.xcstrings` (Italian) and `WaitingLines.swift` (English, which is also the key).

**Mood or memory (`mood`)**

| IT | EN |
|---|---|
| Cerco il brano giusto per questo momento. | Looking for the song that fits this moment. |
| Mi rigiro le tue parole tra le mani. | Turning your words over. |
| Seguo la sensazione, non il genere. | Following the feeling, not the genre. |
| Certi momenti hanno già una canzone. Cerco la tua. | Some moments already have a song. I’m looking for yours. |

**Photo (`photo`)**

| IT | EN |
|---|---|
| Parto da quello che si vede nella foto. | Starting from what the photo shows. |
| Provo a capire che suono avrebbe questa immagine. | Working out what this picture would sound like. |
| Luce, luogo, colori. Adesso la musica. | Light, place, colours. Now the music. |
| Cerco una colonna sonora per questo scatto. | Looking for a soundtrack for this shot. |

**Similar music (`similar`)**

| IT | EN |
|---|---|
| Cerco i suoi parenti stretti. | Looking for its close relatives. |
| Parto da quel brano e allargo il giro. | Starting from that song and widening the circle. |
| Vicini, ma non la stessa cosa. | Close, but not the same thing. |
| Guardo chi abita lo stesso mondo. | Seeing who shares its world. |

**Melody (`melody`)**

| IT | EN |
|---|---|
| Cerco brani che si muovono come quello. | Looking for songs that move like that one. |
| Cerco lo stesso tipo di melodia. | Looking for the same kind of tune. |
| Stesso passo, altri brani. | Same pace, other songs. |
| Qualcosa che si canticchia con la stessa facilità. | Something you could hum just as easily. |

**Voice (`voice`)**

| IT | EN |
|---|---|
| Cerco una voce di quel tipo. | Looking for a voice of that kind. |
| Stessa grana, altri interpreti. | Same grain, other singers. |
| Passo in rassegna chi canta così. | Going through who sings like that. |
| Una voce così non si eguaglia facilmente. Ci provo. | A voice like that is not easy to match. Trying. |

**Genre (`genre`)**

| IT | EN |
|---|---|
| Resto in quel territorio. | Staying in that territory. |
| Stessa scena, altri nomi. | Same scene, other names. |
| Faccio il giro dei vicini di quel genere. | Going through the neighbours of that genre. |
| Cerco quello che sta sullo stesso scaffale. | Looking for what sits on the same shelf. |

**Lyrical theme (`lyrics`)**

| IT | EN |
|---|---|
| Cerco canzoni che parlano di questo. | Looking for songs that talk about this. |
| Prima il tema, poi il suono. | The theme first, the sound after. |
| Qualcuno l’ha già messo in una canzone. Lo cerco. | Someone has already put this in a song. Finding them. |
| Cerco parole che somigliano alle tue. | Looking for words that resemble yours. |

**Exact song, artist or album (`exact`)**

| IT | EN |
|---|---|
| Credo di aver capito quale. Lo prendo. | I think I know the one. Getting it. |
| Controllo di aver preso quello giusto. | Checking I have the right one. |
| Titolo, artista, versione. Metto ordine. | Title, artist, version. Sorting them out. |
| Qui dovrei fare presto. | This should be quick. |

**Surprise me (`surprise`)**

| IT | EN |
|---|---|
| Scelgo qualcosa che non hai chiesto. | Picking something you didn’t ask for. |
| Guardo un po’ fuori dal tuo solito giro. | Looking a little off your usual path. |
| Stavolta nessun indizio. Mi piace. | No hints this time. I like that. |
| Scelgo una direzione. | Choosing a direction. |

**Follow-up in an existing moment (`refine`)**

| IT | EN |
|---|---|
| Tengo il momento, cambio angolazione. | Keeping the moment, changing the angle. |
| Aggiusto il tiro partendo da quello che c’era. | Adjusting from what was already here. |
| Stesso filo, passo successivo. | Same thread, next step. |
| Prendo nota della correzione. | Taking your correction on board. |

**Without Apple Intelligence (`keyword`)**

| IT | EN |
|---|---|
| Vado dietro alle tue parole, così come sono. | Going by your words, just as they are. |
| Prendo le tue parole una per una. | Taking your words one by one. |
| Stavolta la faccio semplice: le tue parole e quello che trovo. | Keeping it simple this time: your words and what I can find. |
| Cerco quello che risponde a queste parole. | Looking for whatever answers to these words. |

**While it is really looking on Apple Music**

| IT | EN |
|---|---|
| Sto cercando su Apple Music. | Looking around on Apple Music. |
| Lì dentro ci sono tantissimi brani. Restringo. | A lot of songs in there. Narrowing down. |
| Ne tiro fuori qualcuno per guardarlo meglio. | Pulling a few out for a closer look. |

**While it is really reading lyrics**

| IT | EN |
|---|---|
| Leggo i testi, per sicurezza. | Reading the lyrics, to be sure. |
| Controllo cosa dicono davvero le canzoni. | Checking what the songs actually say. |
| Un bel titolo può ingannare. Controllo le parole. | A good title can lie. Checking the words. |

**While it is really choosing**

| IT | EN |
|---|---|
| Metto davanti i più vicini. | Putting the closest ones first. |
| Ci siamo quasi. Scelgo. | Almost there. Choosing. |
| Tolgo quelli che c’entrano solo a metà. | Leaving out the ones that only half fit. |

No line quotes back anything the engine understood, and none names a step, an index or a filter. `Tests/WaitingChecks.swift` enforces both.

**From 6 seconds: still at it**

| IT | EN |
|---|---|
| Ci sto lavorando. | Still on it. |
| Non mi accontento del primo che capita. | Not settling for the first thing that comes up. |
| Ancora un attimo. | A moment more. |
| Questa merita un po’ di cura. | This one deserves some care. |

**From 12 seconds: taking longer**

| IT | EN |
|---|---|
| Ci vuole un po’ di più. Sto ancora lavorando. | It’s taking a little longer. Still working. |
| Le cose buone, con calma. | Good things, slowly. |
| Non si è bloccato niente. Sto facendo le cose per bene. | Nothing is stuck. I’m just being thorough. |
| Cerco ancora. Se non vuoi aspettare, puoi interrompermi qui sotto. | Still looking. You can stop me below if you’d rather not wait. |

**From 20 seconds: a tough one**

| IT | EN |
|---|---|
| Questa è tosta. | This is a tough one. |
| Bella sfida. Non mollo. | A real challenge. I’m not giving up. |
| Più del solito, lo so. Sto ancora lavorando. | Longer than usual, I know. Still working. |
| Sono ancora qui, e cerco ancora. | Still here, still searching. |
| Spero che l’attesa ne valga la pena. | Worth the wait, I hope. |

### 4.6 A turn (result block)

```
 Camminare da solo in città, di notte        phraseXL
 città, di notte                             trail
 
 Per una camminata così terrei un passo      reading, ink: the friend's reply
 regolare sotto i piedi, con sintetizzatori
 che si ammorbidiscono mentre le strade
 si svuotano.
 
 ┌──────────┐  Midnight City                 songLead
 │  148pt   │  M83                           meta
 │          │  Elettronica · 2011            fact
 └──────────┘  Altre 2 versioni              action
 ┌─────┐ Nightcall                       …
 │ 72  │ Kavinsky · 2010
 └─────┘
 ┌─────┐ A Real Hero                     …
 └─────┘
 ┌───┐ Space Song                        …   52pt from the fourth on
 
 Altri così · Più intimo · Più liberatorio   refinements
```

The order is fixed: **phrase and echo → the friend's reply → the songs → where to go next.** Nothing else: no label between them.

- **Phrase:** `phraseXL`/`phraseL` in the first turn, `phraseM` in refinements. Full width, leading. Selectable. Long press: Copia / Copy, Riscrivi / Edit and resend (puts it in the field).
- **The friend's reply:** `narrativeReply`, `reading` in `ink`, shown whole (it is short by construction: one or two sentences, plus at most one honest aside). First person, warm, specific to what was written, in the person's language; never a summary of what the system did, never tags, no exclamation marks, no emoji. It is the only place where the app says anything about the result.
- **What was understood is never shown.** No "Letto come / Read as", no mood or theme words, no menus on them, not in VoiceOver either. To steer, the person writes ("più lento") or taps a refinement.
- **Songs:** sizes 148, 72, 72, then 52. No dividers and no "Songs 5" header; 12pt between rows. A single result shows only the 148pt lead.
- **No order label and no source label.** The decay of the sizes is the only sign of order.
- **A named song, album or artist:** no trail at rest; the reply is one line handing it over (**Eccolo: Kind of Blue, Miles Davis. / Here it is: Kind of Blue, Miles Davis.**; for an artist **Ecco Radiohead, a partire dai brani più ascoltati. / Here's Radiohead, starting with the songs people play most.**). All rows 52pt. Albums show track numbers, because that order is real.
- **Comparison results** ("something like…", a voice, a melody): laid out like any other result. When the comparison was made from style and what is known of the artists, the reply ends by saying so, as a friend would: **Mi sono basato sullo stile e su quello che so di questi artisti, non su un confronto diretto delle registrazioni. / I went by style and by what I know of these artists, not by comparing the recordings themselves.**
- **When the songs could not be weighed one by one** (`metadataOnly`): uniform 52pt rows, and the reply ends with **Stavolta non sono riuscito a soppesarli uno per uno: te li do più o meno come li ho trovati. / I couldn't weigh these one by one this time, so they come roughly as I found them.**
- **Without Apple Intelligence:** uniform rows, no trail at rest, and the reply is **Per ora posso seguire solo le tue parole così come sono: prendila come una prima scelta alla buona. / I can only go by your words as they are right now, so take this as a rough first pass.**, on the first turn of a moment only.

The reply is written by its own small on-device call (`friendReply`), started as soon as the request has been interpreted and running while Apple Music is searched, so it adds no waiting of its own and its wording cannot bend the interpretation. It is given the person's words and the kind of music that was chosen, never song titles or artist names (the final songs are not known yet, and it must not promise any). If that call fails, the interpretation's own plainer sentence is used. A named song, album or artist is handed over in the language of the words around the name, or in the app's language when there are none ("Radiohead").

These asides are composed by the engine (`FriendVoice`, in six languages) and stored with the reply in `narrativeReply`; the views add nothing.

**Refinements.** Wrapping text buttons in capsules with a 1pt `edge` stroke, only on the newest turn. The first is always **Altri così / More like these**, followed by the model's two suggestions. Tapping writes the text in the field, selects nothing, and focuses it; send stays one tap away. This protects a limited daily allowance and lets people adjust.

**Older turns** keep their reply and songs and lose the trail and the refinements. When a new turn starts, it scrolls so its phrase sits 28pt below the toolbar. If the user has scrolled up, do not move them; show **Nuovi brani / New songs** above the dock.

**Never repeating** is a behaviour. Do not advertise it and do not count what was held back. Only when it leaves little to give, the reply ends with **È quasi tutto quello che c'è di abbastanza vicino e che qui non era ancora uscito. / That's nearly everything close enough that hasn't already come up here.**

### 4.7 Song row and feedback
Tap the row: play or pause, queueing the turn's songs in order. The playing row has its title in `glow` and the `waveform` symbol after it.

Trailing: `ellipsis` in `ink3`, 44pt. The same menu opens on long press and right click:
1. **È questo / This is it** · **Non è questo / Not this**
2. **Tieni / Keep** (or **Togli dai tenuti / Remove from kept**)
3. **Aggiungi alla libreria di Apple Music / Add to Apple Music library**
4. **Altre versioni / Other versions** (if any)
5. **Apri in Apple Music / Open in Apple Music**
6. **Condividi / Share**

**The question.** After a song has played for 20 seconds, one line opens under *that row*:

> **È quello che cercavi?**  Sì  ·  No
> **Is this what you were looking for?**  Yes  ·  No

- At most one is visible, on the current song. Two 44pt text buttons. No pop-up, no badge, no sound.
- If ignored, it leaves when the song changes and is not asked again for that song in that moment.
- If two questions in a row are ignored, stop asking in that moment. The menu always remains.
- It is part of every moment for everyone. It is not a setting.

| State | Appearance |
|---|---|
| Yes | the question becomes a small `checkmark` and **È questo / This is it** in `glow`. Tap it to undo |
| No | the row folds to a single 44pt line: title and artist in `ink3`, trailing **Annulla / Undo**. Other rows keep their size and place; nothing is promoted |
| First answer in a moment | one `fact` line, once: **Conterà dalla prossima richiesta in questo momento. / It will count from your next request in this moment.** |

A "No" on the playing song does not stop it. If at least two songs in a turn are "No", the first refinement becomes **Altri, più lontani da questi / Others, further from these**.

**Other versions.** `Altre 2 versioni / 2 other versions` under the artist expands in place: 40pt artwork, version title, album and year, indented to the text edge. Playing one replaces the main recording in the queue. If a version is chosen, the row remembers it for that moment.

**Can't be played** (no catalogue access and no preview): title in `ink3`, **Non disponibile nel tuo Paese o con il tuo abbonamento / Not available in your country or with your subscription**, and "Apri in Apple Music" still works. Use a more specific reason when MusicKit gives one.

### 4.8 Player strip
52pt high in the dock: 36pt artwork · title and artist (one line each) · play/pause · next. A 2pt `glow` progress line runs along the bottom edge, inset 16. **Remove the slider from the strip**: it competes with the row and is too small to use. Previous lives in the expanded player.
- Tap or swipe up: expand. Swipe left or right: next or previous.
- On a preview: **Anteprima di 30 secondi / 30-second preview** in place of the artist.
- On other screens the strip stands alone at the bottom of the detail column. In compact width it also appears in Raccolta.

### 4.9 Expanded player
iPhone: full-height sheet with `.navigationTransition(.zoom)` from the strip's artwork. iPad and Mac: a 380pt trailing `inspector`, so the moment stays visible.

Top to bottom on plain `ground`:
1. **Why it is here:** `fact` *Da questo momento / From this moment*, then the phrase in `momentTitle`, up to 2 lines. Tapping returns to that turn. **This is the element no other player has; it always comes first.** For a song played from the catalogue search the place stays empty: no label names where it came from.
2. Artwork, full width minus margins, maximum 420, radius 14. No shadow, no blurred background.
3. Title (`.title2` semibold), artist, album and year.
4. Stock `Slider` in `glow` with elapsed and remaining time.
5. Previous, play/pause (64pt `glow` circle), next.
6. **È questo** · **Non è questo** as two equal capsules; the chosen one is filled. Only for songs that came from an interpreted request.
7. Row: Tieni · Altre versioni · AirPlay · Coda.
8. Queue, below the fold: **A seguire / Up next**, 52pt rows.

At accessibility sizes the artwork shrinks to 148pt so controls stay on the first screen.

**Without an active subscription:** below the slider, **Stai ascoltando un'anteprima. Con un abbonamento ad Apple Music i brani si ascoltano interi. / You're hearing a preview. With an Apple Music subscription, songs play in full.** Offer Apple's own subscription sheet (`musicSubscriptionOffer`) as **Scopri Apple Music / See Apple Music**. Keep this clearly apart from Echoes' own purchase.

### 4.10 Raccolta (moments)
Stock `List`, `.sidebar` style, `scrollContentBackground(.hidden)` on `ground`. Large title **Raccolta / Collection**. Search prompt: **Cerca nei tuoi momenti / Search your moments** (matches titles, phrases, songs and artists).

- Destinations first: Nuovo momento, Brani tenuti (count), Ascoltati di recente, Catalogo Apple Music.
- Then moments by last activity: **Oggi / Today**, **Ieri / Yesterday**, **Ultimi 7 giorni / Last 7 days**, **Ultimi 30 giorni / Last 30 days**, then month names.
- **Row:** title in `momentTitle`, up to 2 lines; `fact` "21:40 · 8 brani"; trailing, the first three artworks at 40, 28 and 20pt, bottom-aligned, 4pt apart: decay in miniature. Hidden at accessibility sizes.
- Swipe: Elimina / Delete, Rinomina / Rename. Context menu the same. No full-swipe delete.
- **Rename:** a stock alert with a text field: **Rinomina momento / Rename moment** · Annulla / Cancel · Salva / Save. It replaces the current sheet.
- **Delete:** confirmation dialog: **Eliminare questo momento? / Delete this moment?** — **Sparirà da tutti i tuoi dispositivi. I brani tenuti restano. / It will disappear from all your devices. Kept songs stay.** — Elimina / Delete. If the open moment is deleted, show a blank page, not another moment.
- Default title: the first phrase, cut at a word boundary. Surprise moments: **Sorpresa del 26 dicembre / Surprise, 26 December**.
- Empty: **I momenti che scrivi restano qui. / The moments you write stay here.** One line, no illustration.
- No search match: stock `ContentUnavailableView.search`.

### 4.11 Kept songs and recently played
- **Brani tenuti:** uniform 52pt rows. The second line is the artist; the third, in `fact`, is the moment's phrase, one line ("da: Camminare da solo…"), tappable. That memory is the reason to keep songs here and not only in Apple Music. Songs kept from the catalogue have no third line.
- Toolbar: **Riproduci / Play** and a sort menu (Più recenti / Newest, Titolo / Title, Artista / Artist). Swipe to remove, with a 5-second **Annulla / Undo**.
- Empty: **Tieni un brano e lo ritrovi qui, insieme al momento da cui è arrivato. / Keep a song and find it here, along with the moment it came from.**
- **Ascoltati di recente:** the same rows grouped by day. Toolbar menu: **Cancella cronologia / Clear history**, with confirmation.

### 4.12 Catalogue search
Deliberately plain, because it is a lookup.
- Title **Catalogo Apple Music / Apple Music catalogue**. Prompt: **Brani, artisti e album / Songs, artists and albums**.
- Search as you type, with a 300ms debounce, plus on submit. Results in stock sections *Brani*, *Artisti*, *Album*; the current code searches songs only, so do not promise the others until they exist.
- 52pt rows, no trail, no feedback, no order label. First context-menu item: **Parti da questo brano / Start from this song**, which opens a blank page with plain words already written: **Qualcosa di simile a Dreams di Fleetwood Mac / Something similar to Dreams by Fleetwood Mac**. An artist row writes the name, an album row **L'album Kind of Blue di Miles Davis**. It never sends and selects no mode: the engine reads those words like any others. That is the bridge back to the product.
- Idle: **Cerca un titolo preciso. Per una sensazione, scrivi un momento. / Look up an exact title. For a feeling, write a moment.** The second sentence is a button to a new moment.
- Errors appear inline with **Riprova / Try again**, never as an alert.

### 4.13 Settings
Stock grouped `Form` on `ground`, rows on `raised`. Sheet on iPhone and iPad, `Settings` scene on Mac.

**1. Richieste / Requests**
- Free: **Oggi: 7 di 10 rimaste / Today: 7 of 10 left**; footer **Si rinnovano a mezzanotte. / They renew at midnight.** Button **Richieste illimitate, 4,99 € / Unlimited requests, €4.99** and **Ripristina acquisti / Restore purchases**.
- Purchased: **Richieste illimitate / Unlimited requests** — **Acquistate il 26 dicembre 2026 / Purchased 26 December 2026**. No thank-you card, no badge.

**2. iCloud** — status, never a switch

| Real state | IT | EN |
|---|---|---|
| idle, last sync known | Aggiornato alle 21:40 | Up to date at 21:40 |
| importing or exporting | Aggiornamento in corso… | Updating… |
| no iCloud account | iCloud non è attivo. I momenti restano su questo dispositivo. | iCloud is off. Moments stay on this device. |
| restricted | iCloud è limitato su questo dispositivo. | iCloud is restricted on this device. |
| storage full | Lo spazio iCloud è esaurito. Le novità restano su questo dispositivo. | iCloud storage is full. New changes stay on this device. |
| offline or last sync failed | In attesa di connessione. Nulla va perso. | Waiting for a connection. Nothing is lost. |

Show "Aggiornato" only after a successful sync event, never as a default. Before the first event: **In attesa del primo aggiornamento / Waiting for the first update**. Footer: **Momenti, brani tenuti e ascolti si sincronizzano nel tuo iCloud privato. Non serve registrarsi. / Moments, kept songs and plays sync in your private iCloud. No sign-up needed.**

**3. Apple Music** — status and one action: **Collegato / Connected**, **Consenti accesso / Allow access**, or **Apri Impostazioni / Open Settings**. Then the existing playlist switch: **Copia i brani tenuti in una playlist "Echoes" / Copy kept songs to an "Echoes" playlist**.

**4. Aspetto e lingua / Appearance and language** — Tema / Theme (Sistema, Chiaro, Scuro / System, Light, Dark); Lingua delle risposte / Reply language.

**5. Privacy** — a pushed page. Headline in `phraseL`: **Le tue parole restano tue. / Your words stay yours.** Then plain text in three groups. This is the accurate account from today's code; update it whenever the code changes.

*Su questo dispositivo / On this device*
> L'interpretazione di quello che scrivi e la lettura delle foto. Le foto non lasciano il dispositivo.
> Interpreting what you write and reading photos. Photos never leave the device.

*Cosa viene inviato per trovare la musica / What is sent to find music*
> Ad Apple Music: nomi di artisti, titoli e parole chiave ricavati dalla richiesta. A LRCLIB, un archivio di testi: titoli, artisti e parole chiave, quando serve controllare un testo. Quando il tema di un testo resta incerto, il tema, l'eventuale ambientazione e brevi riassunti dei brani possono passare da Apple Private Cloud Compute.
> To Apple Music: artist names, titles and keywords drawn from your request. To LRCLIB, a lyrics archive: titles, artists and keywords, when lyrics need checking. When a song's subject stays uncertain, the theme, any setting and short song summaries may go through Apple Private Cloud Compute.

*Solo se lo scegli / Only if you choose*
> the existing usage and crash report switch, with its current factual description translated.

**6. Informazioni / About** — version, acknowledgements (font licence, LRCLIB), support, privacy policy. Move "Improvement report" here.

### 4.14 Mac and keyboard
Commands: New moment ⌘N · Search moments ⌘F · Write (focus the field) ⌘L · Settings ⌘, · Keep ⌘D. Controls menu: Play/Pause Space, Next ⌘→, Previous ⌘←. Disable Space and the arrows while a text field has focus. Everything in a row's menu is also in the menu bar for the selected song. Row hover: `sunken` background at radius 9; the ellipsis is always visible. iPad with a hardware keyboard gets the same shortcuts.

### 4.15 Errors and empty results
Always inline, in the place of the songs, under the phrase, which stays. The rest of the moment remains usable. Never an alert. Format: one `reading` sentence in the friend's voice and one or two actions. Failed, empty and stopped requests are **not counted** (§8).

| Case | IT | EN | Actions |
|---|---|---|---|
| No results | Non ho trovato niente che stia bene con queste parole. Prova a togliere un dettaglio. | I couldn't find anything that fits these words. Try leaving out a detail. | Riscrivi / Edit |
| Nothing new left in this moment | Di così vicini non me ne vengono altri. Cambia una parola e guardo altrove. | I've run out of songs this close. Change a word and I'll look somewhere else. | Riscrivi / Edit · Nuovo momento / New moment |
| Offline | Sei offline: senza connessione non arrivo ad Apple Music. | You're offline, and I need a connection to reach Apple Music. | Riprova / Try again |
| Apple Music not responding | Apple Music non risponde in questo momento. | Apple Music isn't responding right now. | Riprova / Try again |
| The model declines or fails | Questa non l'ho capita bene. Prova a dirmela in un altro modo. | I didn't quite get this one. Try saying it another way. | Riscrivi / Edit |
| Lyric theme without Apple Intelligence | Per seguire quello che dicono le canzoni mi serve Apple Intelligence. | To go by what the songs say, I need Apple Intelligence. | see below |

**Apple Music not authorised.** On first send the system prompt appears. If denied, inline: **Echoes cerca e riproduce i brani su Apple Music. Per farlo ha bisogno del tuo permesso. / Echoes finds and plays songs on Apple Music. It needs your permission to do so.** — **Apri Impostazioni / Open Settings**. On return with permission granted, resume the pending request automatically.

**Apple Intelligence unavailable.** The app still answers, so never block it. This is one of the things that matter, so the friend says it once, on the blank page, above the examples:

| Reason (`SystemLanguageModel.availability`) | IT | EN |
|---|---|---|
| Not enabled | Apple Intelligence è disattivata: per ora riesco a seguire le tue parole solo a grandi linee. | Apple Intelligence is off, so for now I can only follow your words roughly. |
| Model not ready | Apple Intelligence si sta ancora preparando. Nel frattempo riesco a seguire le tue parole solo a grandi linee. | Apple Intelligence is still getting ready. Until then I can only follow your words roughly. |
| Device not eligible | Questo dispositivo non ha Apple Intelligence: riesco a seguire le tue parole solo a grandi linee. | This device doesn't have Apple Intelligence, so I can only follow your words roughly. |

For "not enabled", add **Come attivarla / How to turn it on** with the path in Settings. Results use uniform rows and no trail at rest, and the reply says the same thing once (§4.6). They are never counted. No label such as "Found by keyword".

### 4.16 Allowance indicator
Words only: no ring, bar, coin or badge.
- 10 to 4 left: nothing on the page. Settings always has the number.
- 3 to 1 left: in the dock's tools row, before send, in `fact`: **Ancora 3 oggi / 3 left today**; the last one: **Ultima di oggi / Last one today**. Tapping it opens the paywall.
- 0 left: the field still accepts text, and the tools row reads **Finite per oggi / None left today**. Pressing send opens the paywall with the phrase kept. Asking for a named song, album or artist still works, and nothing on screen says so: the engine decides after reading the words.
- The paywall never opens by itself: not after a result, not at launch.

### 4.17 Paywall
Sheet: large detent on iPhone, 480pt wide form sheet on iPad and Mac. Plain `ground`.

```
                                        ✕
 Senza contare.               phraseXL with the 8-step trail
 contare. contare. contare. …

 Echoes include 10 richieste al giorno.
 Con un solo acquisto non hanno più limite.

 4,99 €, una volta sola       title3 semibold
 Nessun abbonamento.
 Vale su iPhone, iPad e Mac con lo stesso account Apple.

 [        Sblocca a 4,99 €        ]   glow
          Non ora
   Ripristina acquisti · Condizioni · Privacy
```

| Element | EN |
|---|---|
| Headline | Stop counting. |
| Body | Echoes includes 10 requests a day. One purchase removes the limit. |
| Price | €4.99, once |
| Terms | No subscription. Works on iPhone, iPad and Mac with the same Apple Account. |
| Primary | Unlock for €4.99 |
| Secondary | Not now |
| Links | Restore purchases · Terms · Privacy |

- The price always comes from `Product.displayPrice`; 4,99 € is only a placeholder. While it loads, the button reads **Sblocca / Unlock** and is disabled. If it fails: **Il prezzo non è disponibile al momento. / The price isn't available right now.** with Riprova.
- When opened at 0, one line goes above the body: **Le 10 richieste di oggi sono finite. Domani ne avrai altre 10. / Today's 10 requests are used up. You'll have 10 more tomorrow.** The free way out is stated on the same screen as the price.
- When Apple Intelligence is not available on this device, add: **Su questo dispositivo Apple Intelligence non è disponibile: qui l'acquisto non cambierebbe i risultati. / Apple Intelligence isn't available on this device, so the purchase wouldn't change results here.**
- No feature checklist, crossed-out price, countdown, testimonials, "best value", or delayed close button. Mention Vision Pro only if it ships there, and Family Sharing only if enabled for the product.

| Store state | Behaviour |
|---|---|
| Purchasing | button shows `ProgressView`; the sheet can't be dismissed by swipe |
| Cancelled | back to the sheet, no message |
| Awaiting approval | **In attesa di approvazione. Si sbloccherà da solo. / Waiting for approval. It will unlock by itself.** |
| Failed | **L'acquisto non è andato a buon fine. Riprova. / The purchase didn't go through. Try again.** |
| Restore, nothing found | **Nessun acquisto da ripristinare con questo account Apple. / No purchase to restore with this Apple Account.** |
| Refunded | quietly return to 10 a day |

**After purchase** the same sheet cross-fades to **Fatto. Nessun limite. / Done. No limit.** (`phraseL`, trail at rest) and one button: **Invia la richiesta / Send the request** if one was waiting, otherwise **Continua / Continue**. From then on every count disappears from the app. No "Pro" label anywhere.

---

## 5. Honesty rules

1. **Honesty is spoken, not labelled.** What must be true stays true, but it is said by the friend, inside the reply, and only when it matters (a comparison made by style; songs that could not be weighed; Apple Intelligence not available; little left to propose). No caption names a source, an ordering, an index or a step: not "Interpreted with Apple Intelligence", not "From the Apple Music catalogue", not "Found by keyword", not "Closest first", not "Ordered by catalogue data", not "Read as". Not in VoiceOver either.
2. **No match percentage**, in the UI or in VoiceOver. `relevanceScore` is a hand-tuned sum that measures nothing a person could check. Order is shown by size decay alone. Keep the score internally.
3. Decay is allowed only when Apple Intelligence chose the order. Every other list has uniform rows.
4. Never state why a *single* song was chosen: the engine does not know. Show facts only (genre, year).
5. Never claim to have listened to audio. Claim lyrics were checked only when `requiresLyricsCheck` actually ran.
6. "On this device" may describe interpretation and photos, in Settings and Privacy only. **Never write "nothing leaves your device"**: catalogue terms, LRCLIB lookups and some Private Cloud Compute checks do.
7. A sync time or a count is shown only when a real event produced it. Stages are never shown; a waiting line that depends on one is said only while it is real.
8. Privacy, Settings and the paywall keep plain factual language: what is sent where, what counts towards the daily number.

---

## 6. Accessibility

- **Row, VoiceOver:** one element: "Midnight City, M83, elettronica, 2011. 1 di 5." The value adds "in riproduzione", "è questo", "tenuto". Default action plays. Custom actions: È questo, Non è questo, Tieni, Altre versioni, Aggiungi alla libreria.
- **Phrase:** a heading ("La tua richiesta: …"), so the rotor jumps between turns. The echo is always hidden.
- **Working:** the liquid is decoration, and which kind of liquid it is is never said: hidden from VoiceOver, untouchable, still under Reduce Motion. Announce the first waiting line politely, not every rotation and never a step; on arrival announce "5 brani trovati / 5 songs found" and leave the focus where it is.
- **The question** is announced once at low priority and never takes focus.
- **Colour is never alone:** playing has a symbol; feedback has a word.
- **Accessibility text sizes:** the lead song stacks (artwork above text) and every other artwork becomes 52pt; rows wrap freely, with no line limit; refinements stack in one column; the dock's tools row wraps to two lines and *Sorprendimi* goes on its own row; the player strip drops the artist, then next.
- **Voice Control:** visible words equal accessible names. Icon buttons get `accessibilityInputLabels`.
- **Differentiate Without Colour, Button Shapes, Bold Text:** text buttons gain an underline or shape from the system; do not suppress it.
- **Full keyboard access:** visible focus ring in `glow`. Order: phrase, songs, refinements, dock.
- Test at `.accessibility5`, in Italian, on the smallest iPhone and with both appearances.

---

## 7. Implementation notes

### Suggested files
| File | Contents |
|---|---|
| `Design/Tokens.swift` | colours, type roles, spacing, radii, springs. Delete `EchoesPalette` |
| `Design/EchoPhrase.swift` | phrase plus trail, its states, Reduce Motion |
| `Design/Artwork.swift` | one artwork view (size, radius, placeholder) |
| `Shell/RootSplitView.swift` | split view, destinations, fresh-moment rule, commands |
| `Moment/MomentPage.swift` | blank page and turns |
| `Moment/TurnView.swift` | phrase, the friend's reply, songs, refinements; one- and two-column layouts |
| `Moment/WorkingLine.swift`, `TurnProblem.swift` | the waiting line; inline errors |
| `Design/TakingShape.swift` | the waiting liquid on the page, its handoff to the first cover and its dispersal |
| `Design/LiquidForm.swift` | what the liquid is at each instant: masses, characters, the pour (numbers only) |
| `Design/LiquidRenderer.swift` | the palette and the shader that draws it |
| `WaitingAtmosphere.swift` | which character a request gets, from what is already known of it |
| `Dock/Dock.swift`, `Composer.swift`, `PlayerStrip.swift` | the floating object |
| `Songs/SongRow.swift`, `SongMenu.swift`, `FeedbackLine.swift`, `VersionsList.swift` | shared by every list |
| `Player/ExpandedPlayer.swift` | sheet and inspector |
| `Collection/CollectionSidebar.swift`, `KeptSongs.swift`, `RecentSongs.swift`, `CatalogueSearch.swift` | |
| `Settings/…`, `Store/Paywall.swift` | |

### Keep stock
`NavigationSplitView`, `List`, `Form`, `searchable`, toolbars, `Menu`, swipe actions, confirmation dialogs, `PhotosPicker`, `Slider`, route picker, `ContentUnavailableView.search`, StoreKit's purchase sheet. **Custom work is limited to:** the phrase, the dock, the turn layout, the song row and the paywall content.

### Data the engine and store must supply
- A progress callback from `NativeDiscoveryEngine.discover`: the stage and the kind of request it understood. Both only choose waiting lines; neither is displayed.
- `ordering` as a field, for the layout (decay or uniform rows). What has to be said about a result is part of `narrativeReply`, written by the engine in the friend's voice.
- Per-moment feedback by song ID, the chosen version, and last activity date.
- The originating moment and phrase on kept songs.
- Typed errors delivered to the turn instead of `globalError`, which currently raises an app-wide alert.
- A cancellable request task.
- Real CloudKit account status and sync events.

New `Codable` fields must be optional: `EchoesStorage.load` returns the fallback when decoding fails, so a new required field would silently empty the user's saved moments.

### Risks
1. **Italian does not exist yet.** The project has only `en` and `en-GB` `.strings` files with 9 keys, and many labels are plain `String` values that never localise (`ListeningMode.rawValue`, section titles, `matchPercent` label, `hint`, errors). Move to a String Catalog with `it` and `en`, with plural variants (1 brano / 2 brani, 1 altra versione / 2 altre versioni).
2. **Do not rename `ListeningMode` raw values.** They are saved inside moments. Add a separate localised name.
3. **`TextField` to `Text` swap.** Wrapping can differ slightly at the moment of sending. Use the same font, width and line spacing in both; if a line still jumps, cross-fade over 0.15s.
4. **`TextRenderer` cost.** Pulse only the newest phrase. Never apply the renderer to rows.
5. **`preferredCompactColumn`** must survive rotation, folding and window resizing without losing the open moment or the draft. Keep the draft in the store, not in view `@State`.
6. **Keyboard and dock:** test photo attached, five lines of text, the largest type and an active player together.
7. **Glass over artwork:** check the strip's text contrast over bright covers in both appearances.
8. **Font fallback:** Cyrillic, Greek and CJK phrases use system glyphs. Check that the trail still aligns.
9. **`Duo` layouts:** system controls can sit at the side; hard-coded bottom or trailing offsets will break.

### Everything ships on
No feature flags, pilot modes or per-user activation. Each screen replaces its predecessor for everyone. The daily allowance is the only limit, as requested by the owner.

### Suggested order
Tokens and strings → root navigation and dock (this closes the `TODO.md` bug) → phrase, trail and turn → waiting lines and inline errors → row, feedback and versions → player → Raccolta → allowance and paywall → Settings → Mac commands and accessibility pass.

### Acceptance check
- Hide the logo: is it still obviously Echoes from one screenshot of a result?
- Is the person's phrase the largest thing on screen?
- At most three uses of `glow`, and no percentage, sparkle, gradient or bubble?
- Nothing covered by the dock, at any size, with the player active?
- Every sentence true according to the code?
- Is there anything on the moment page or in the player that a friend would not say: a mode, a filter, a label about source or order, a word the system "read"? If so, remove it.

---

## 8. Decisions for Massimo
The defaults below are what this specification assumes.

| Question | Default here |
|---|---|
| Bundle Bricolage Grotesque (free, OFL)? The files must be downloaded and added | Yes; SF Pro until then |
| What counts towards the 10? | Only requests interpreted by Apple Intelligence that returned songs. A named song, album or artist that is simply handed over, requests answered without Apple Intelligence, failed, empty and stopped ones do not. The engine decides which is which; nothing on the moment page mentions it |
| When do they renew? | Midnight, local time |
| How long until a fresh page? | 30 minutes |
| App icon | Keep it for now. Its shape and indigo-peach core fit, but the purple neon glow is the most generic part of the brand. A later redraw could use the same five capsules, flat, in night blue and ember |
