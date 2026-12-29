Hello, here is the information requested. It is also added to the App Review notes.

1. SCREEN RECORDING
Attached: recorded on an iPhone 16 Pro Max running iOS 27.3. It starts by launching the app and shows a written request, playback, a request from a photo, settings and the in-app purchase screen. The app has no accounts, no registration or login, and no user-generated content shared with other people.

2. PURPOSE AND AUDIENCE
Echoes Music helps people find music for a moment. Instead of picking genres or filters, you describe a mood, a scene or a memory (or add a photo) and get songs from Apple Music with a short explanation. It is for anyone who listens to music and wants something that fits how they feel or what they are doing.

3. HOW TO USE IT
No sign-in or sample files are needed. Open the app, allow access to Apple Music, type a sentence or tap "Surprise me", then send. Tap a song to play it. The photo button next to the text field starts a request from a picture. Full songs need an Apple Music subscription; without one the app plays 30-second previews. The app requires iOS/iPadOS 27 or later and a device that supports Apple Intelligence, with it turned on: without it the app only shows a screen explaining why, so please test on such a device.

4. EXTERNAL SERVICES
- Apple Music (MusicKit and Apple Music API): catalogue, playback, library.
- Apple Intelligence on device (Foundation Models, Vision): interprets the request and the photo.
- Apple Private Cloud Compute (iOS 27): an optional second opinion when ranking songs; it receives short topic words and short summaries, never the user's messages, photos or identifiers.
- LRCLIB (lrclib.net), a free open lyrics database: when a request is about what songs say, the app sends song titles, artists and keywords and checks the text to choose songs. Lyrics are not shown or saved.
- iCloud (CloudKit and key-value storage): syncs the user's own data in their private account.
- Apple In-App Purchase (StoreKit): payments.
- Only if the user turns it on: Firebase Crashlytics (crash reports) and our own endpoint hosted on Supabase (anonymous usage statistics).

5. REGIONAL DIFFERENCES
The app works the same in every region where it is offered (it is not offered in China mainland). The Apple Music catalogue and the availability of Apple Intelligence depend on the user's region, language and device.

6. REGULATED INDUSTRY AND THIRD-PARTY MATERIAL
The app is not in a regulated industry. Music and artwork are provided by Apple Music through MusicKit under Apple's terms. Lyrics from LRCLIB are used only for matching and are never displayed.

7. IN-APP PURCHASE
One non-consumable, "Unlimited requests". The app is free and includes 10 interpreted requests a day (searching an exact title, album or artist does not count). The purchase removes that limit. To see it: Settings > "Unlimited requests", or make an 11th request in one day. Restore purchases and code redemption are on the same screen.
