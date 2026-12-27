# Echoes Music — App Store Connect: URLs and privacy answers

Draft prepared on 27 December 2026 from the code in `Echoes Music/` (see "Sources" at the end).
**These answers and the legal texts on the site are drafts: have a lawyer check them before you submit.**
Re-check this file whenever `Diagnostics.swift`, `ImprovementMetrics.swift`, `LyricResearch.swift`,
`CloudReview.swift` or `Settings/PrivacyPage.swift` change.

## 1. URLs to paste

| Field in App Store Connect | URL |
|---|---|
| Privacy Policy URL (App Privacy) | `https://echoesmusic.it/en/privacy/` |
| Privacy Policy URL, Italian localisation | `https://echoesmusic.it/it/privacy/` |
| Support URL (per localisation) | `https://echoesmusic.it/en/support/` · `https://echoesmusic.it/it/support/` |
| Marketing URL (per localisation) | `https://echoesmusic.it/en/` · `https://echoesmusic.it/it/` |
| License Agreement (custom EULA, App Information › License Agreement) | paste the text of `https://echoesmusic.it/en/terms/`, or keep Apple's standard EULA and link the terms from the description |
| User Privacy Choices URL (optional) | `https://echoesmusic.it/en/support/` (explains how to turn sharing off and delete data) |

Language-neutral addresses also work and send people to their language:
`https://echoesmusic.it/privacy`, `/terms`, `/support`, `/cookies`.
The app already links `https://echoesmusic.it/privacy` and `https://echoesmusic.it/terms` (`Settings/AboutPage.swift`, `EchoesLinks`): they keep working.
Its "Support" row opens `https://echoesmusic.it` (the home page): change it to `https://echoesmusic.it/support`.

App Review will also want (App Review Information): a contact e-mail and phone number, and a note that the
full experience needs a device with Apple Intelligence and an Apple Music subscription, with a sandbox way to see
the paywall (11th request of the day).

## 2. App Privacy ("nutrition label")

### Does the app collect data? — **Yes**

Apple counts as "collected" anything sent off the device where you or a partner can access it for longer than
it takes to answer the request. Opt-in collection still has to be declared.

What is **not** collected (stays on device or in the user's own iCloud, which the developer cannot read):
request text, photos, moments, kept songs, plays, answers, the taste profile, what is read from the Apple Music
library and listening history, the daily request counter.

### Data types to declare

| Data type (Apple's name) | Declare? | Why | Used for | Linked to the user? | Tracking? |
|---|---|---|---|---|---|
| **Usage Data › Product Interaction** | Yes | With "Share usage and crash reports" on, the app posts category events to the developer's endpoint (`echoes-ingest`, hosted on Supabase): launch, kind of request, photo yes/no, Apple Intelligence used or not, outcome, latency band, number-of-songs band, play / completed / skip / kept / removed / playback error, "This is it / Not this" with rank band, OS. | Analytics | **No** (no account, no identifier is sent; session is ephemeral, cookies off) | No |
| **Diagnostics › Crash Data** | Yes | With the same option on, Firebase Crashlytics sends crash reports at the next launch. | App Functionality (and Analytics, if you look at crash trends) | **No** | No |
| **Diagnostics › Performance Data** | No | Crashlytics is the only Firebase product; no performance SDK. The latency band above is already covered by Product Interaction. | – | – | – |
| **Identifiers › Device ID** | See note | Crashlytics attaches its own random *installation UUID* to crash reports. Google's guidance for App Store disclosures lists this as an identifier collected by Crashlytics. It is not the IDFA/IDFV and is not tied to an account. Declaring it is the cautious answer: **Yes, App Functionality, not linked, not tracking.** Check Google's current page "Prepare for Apple's App Store data disclosure requirements" before deciding. | App Functionality | No | No |
| Contact Info, Health, Financial Info, Location, Sensitive Info, Contacts, Browsing History, Purchases | No | Not collected. Purchases are handled by Apple (StoreKit); the developer gets no purchase history tied to a person. | – | – | – |
| **User Content › Photos or Videos** | No | Photos are analysed on device (Vision) and never leave it. | – | – | – |
| **User Content › Other User Content** (request text) | No | Interpreted on device. | – | – | – |
| **Search History** | Judgement call, see below | – | – | – | – |
| **User Content › Audio Data / Usage Data › Music listening** | No | Library and history are read on device and stored only on device / the user's iCloud. | – | – | – |

**Search History — the one judgement call.** The app sends search terms to third parties straight from the device:
artist names, titles and keywords to Apple Music (Apple's own API), and titles, artists and keywords to **LRCLIB**
(`lrclib.net/api/search`) when lyrics need checking. Nothing identifies the user in those requests beyond the IP address,
the developer never receives them, and they are needed to answer the request in real time. Under Apple's definition this is
normally *not* "collection". We don't control what LRCLIB logs, though. Recommended answer: **do not declare**, and keep
the plain description of LRCLIB in the privacy policy (it is there, section 3). If your lawyer prefers the stricter reading,
declare *Search History — App Functionality — not linked — not tracking*.

**Apple Private Cloud Compute.** When a song's subject stays uncertain, the theme, any setting and short song summaries go
through PCC (`CloudReview.swift`). This is an Apple system service; Apple states the data is not retained or accessible.
Not declared as collection. It is described in the privacy policy.

### Tracking — **No**
No advertising SDK, no IDFA, no data shared with data brokers, no cross-app or cross-site linking.
No `NSUserTrackingUsageDescription` is needed and no ATT prompt should appear.

### Privacy manifest (`PrivacyInfo.xcprivacy`)
Not part of this site task, but needed for submission: the app uses `UserDefaults` (required-reason API
`NSPrivacyAccessedAPICategoryUserDefaults`, reason `CA92.1`), and the Firebase SDK ships its own manifest.
Make sure the app target has a manifest that matches the table above
(`NSPrivacyCollectedDataTypeProductInteraction`, `NSPrivacyCollectedDataTypeCrashData`, both not linked, not tracking).
I did not check whether one exists.

## 3. Other App Store Connect answers that follow from the code

- **Age rating:** the app plays Apple Music content, which can include explicit songs depending on the account's
  restrictions. Answer the questionnaire accordingly (infrequent mature/suggestive themes via music lyrics is the usual choice).
  The privacy policy says the app is not directed at children under 14.
- **In-app purchase:** one non-consumable, `it.pernozzoli.Echoes-Music.unlimited` ("Unlimited requests").
  `Echoes.storekit` has Family Sharing off; the site makes no claim about Family Sharing.
- **Sign-in required:** No. There is no account.
- **Encryption / export compliance:** only standard HTTPS and Apple frameworks → exempt
  (`ITSAppUsesNonExemptEncryption = NO`).
- **Content rights:** the app shows third-party content (Apple Music catalogue through MusicKit, lyrics lookups on LRCLIB).
  You need to confirm you have the rights to use it: MusicKit is covered by the Apple Developer Program agreement;
  LRCLIB is consulted only to check lyrics and no lyrics are displayed (verify this stays true; why: `docs/testi-nel-player.md`).
- **Platforms:** iPhone, iPad, Mac, Apple Vision Pro; minimum OS 26.4 on each.

## 4. Things only the owner can confirm

1. That the analytics endpoint really stores **no IP address or other identifier** next to the counts.
   The policy says "we don't attach it to the counts or use it to identify you". I could not read the function's code
   (it lives in the studio's Supabase project, not in this repository).
2. The **region** of that Supabase project (EU or US) — section 9 of the policy is written to cover both.
3. **How long** the counts are kept → `analyticsRetention` in `src/config/owner.ts`.
4. A signed **data processing agreement** with Supabase and with Google (Firebase) — both offer one online.
5. The remaining empty owner facts listed by `npm run build`.

## Sources

`Echoes Music/Echoes Music/Settings/PrivacyPage.swift` (the app's own account of data flows) ·
`Diagnostics.swift` · `ImprovementMetrics.swift` · `LyricResearch.swift` · `CloudReview.swift` · `PhotoScene.swift` ·
`MusicLibraryInsight.swift` · `RequestAllowance.swift` · `PurchaseStore.swift` · `Echoes.storekit` ·
`Echoes_Music.entitlements` · `Info.plist` · `project.pbxproj` (deployment targets, usage description).
