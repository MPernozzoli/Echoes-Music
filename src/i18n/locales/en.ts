import type { Dictionary } from "../types";

export const en: Dictionary = {
  lang: "en",
  ogLocale: "en_GB",
  languageName: "English",

  common: {
    skipToContent: "Skip to content",
    languageLabel: "Language",
    comingSoon: "Coming soon to the App Store",
    download: "Download on the App Store",
    comingSoonNote: "Echoes isn’t on the App Store yet. It’s on its way.",
    updated: "Last updated",
    missing: "to be completed: {field}",
    nav: { feel: "How it feels", privacy: "Privacy", pricing: "Price", faq: "Questions" },
    footer: {
      tagline: "Write what kind of moment it is. The song follows.",
      legalHeading: "Legal and support",
      trademark:
        "Apple, Apple Music, Apple Intelligence, iPhone, iPad, Mac, Apple Vision Pro, iCloud and App Store are trademarks of Apple Inc. Echoes Music is an independent app, not affiliated with or endorsed by Apple.",
    },
    pages: {
      home: "Echoes Music",
      support: "Support",
      privacy: "Privacy",
      terms: "Terms of use",
      cookies: "Cookies",
      legal: "Legal notice",
      acknowledgements: "Acknowledgements",
    },
    notFound: {
      title: "This page isn’t here",
      body: "The address has changed, or never existed.",
      back: "Back to the home page",
    },
  },

  home: {
    meta: {
      title: "Echoes Music: write the moment, get the song that fits",
      description:
        "Write a feeling, a memory, or add a photo. Echoes suggests real songs on Apple Music and refines them as you talk. For iPhone, iPad, Mac and Apple Vision Pro. Coming soon to the App Store.",
    },
    hero: {
      name: "Echoes Music",
      lede: "Like having a friend who’s obsessed with music: you say what’s on your mind, and they hand you the right song.",
      phrase: { lead: "Walking alone through the city,", last: "at night" },
      reading: "A steady pace, with softer synths as the streets empty out.",
      songsLabel: "Songs suggested in the example",
      songs: [
        { title: "Midnight City", artist: "M83" },
        { title: "Nightcall", artist: "Kavinsky" },
        { title: "A Real Hero", artist: "College & Electric Youth" },
        { title: "Space Song", artist: "Beach House" },
        { title: "Intro", artist: "The xx" },
      ],
      note: "An example. The songs change with the words, and with who writes them.",
    },
    feel: {
      title: "Write the way you’d talk to a friend",
      items: [
        {
          h: "Your own words are enough",
          p: "A feeling, a memory, one particular evening. No genres, no right names to know: write what you’d say to someone who knows you well.",
        },
        {
          h: "Every conversation is a moment",
          p: "Echoes remembers what it has already suggested and doesn’t repeat itself. Write “slower”, “no vocals”, “more like these” and it adjusts, without losing the thread.",
        },
        {
          h: "From a photo, too",
          p: "Add a picture. Echoes looks at the scene, the light and the colours, and starts from there.",
        },
        {
          h: "Surprise me",
          p: "For when you don’t know what to write. One tap, and something you didn’t ask for turns up.",
        },
        {
          h: "It learns your taste",
          p: "From what you ask, from answering “This is it” or “Not this”, from the songs you keep and play. If you like, from your Apple Music library and listening history too. You can read what it has learned, and clear it, whenever you want.",
        },
        {
          h: "Real songs, on Apple Music",
          p: "Every suggestion is a song in the Apple Music catalogue: play it straight away, keep it, add it to your library.",
        },
      ],
    },
    examples: {
      title: "Things you can write",
      intro: "A few ways to begin, and the kind of answer to expect.",
      items: [
        {
          prompt: "A summer evening I still remember, warm and a little bitter",
          result: "Songs that hold the warmth and the ache together. The closest one comes first.",
        },
        {
          prompt: "Something like Dreams by Fleetwood Mac, but slower",
          result: "It starts from a song you know and moves the way you point.",
        },
        {
          prompt: "Rain on the window, nothing to do",
          result: "Music for staying exactly where you are.",
        },
        {
          prompt: "The album Kind of Blue by Miles Davis",
          result: "When you already know what you want, it simply finds it. And it doesn’t use up a request.",
        },
      ],
    },
    screens: {
      title: "What it looks like",
      shots: [
        {
          file: "iphone-en-dark-player",
          alt: "The Echoes player on iPhone: Midnight City playing, with “This is it” and “Not this” buttons and, at the top, the moment the song came from.",
          caption: "While you listen, say whether it’s the right song. Echoes takes it in.",
        },
      ],
    },
    privacy: {
      title: "Your words stay yours",
      items: [
        {
          h: "On your device",
          p: "What you write is interpreted by Apple Intelligence on the device. Photos are read there too, and never leave it.",
        },
        {
          h: "To find the music",
          p: "Apple Music receives artist names, titles and keywords drawn from your request. When lyrics need checking, titles, artists and keywords go to LRCLIB, a free and open lyrics archive. When a song’s subject stays uncertain, the theme and short song summaries may go through Apple Private Cloud Compute.",
        },
        {
          h: "In your private iCloud",
          p: "Moments, kept songs and your taste sync between your devices. No sign-up: there is no such thing as an Echoes account.",
        },
        {
          h: "Only if you choose",
          p: "Usage counts by category, and crash reports. They are sent only if you turn them on, and never contain your words, photos, songs or artists.",
        },
      ],
      link: "Read the privacy policy",
    },
    pricing: {
      title: "Ten requests a day, free. One purchase to stop counting.",
      body: [
        "Echoes includes 10 requests a day interpreted by Apple Intelligence. Only the ones that bring you songs count, and they renew at midnight. Looking up a specific title, artist or album doesn’t use any.",
        "A one-time purchase makes requests unlimited. No subscription: it works on iPhone, iPad and Mac with the same Apple Account. The price is shown on the App Store.",
      ],
    },
    requirements: {
      title: "What you need",
      items: [
        "An iPhone, iPad, Mac or Apple Vision Pro running iOS, iPadOS, macOS or visionOS 26.4 or later.",
        "Apple Intelligence turned on, to interpret what you write. Without it, Echoes searches by keyword and results are less precise.",
        "An Apple Music subscription to play songs in full. Without one, you hear 30-second previews.",
        "iCloud, if you want everything on your other devices too.",
      ],
    },
    faq: {
      title: "Questions",
      items: [
        {
          q: "When is it out?",
          a: "Echoes is coming to the App Store. There’s no date yet: once the app is available, the download link appears on this page.",
        },
        {
          q: "Is it free?",
          a: "Yes: it’s free to download and you get 10 requests every day. To remove the limit there is a single purchase, paid once. No subscriptions.",
        },
        {
          q: "Do I need an Apple Music subscription?",
          a: "To play songs in full, yes. Without one Echoes still works and plays 30-second previews.",
        },
        {
          q: "Does it work with Spotify or other services?",
          a: "No. Echoes works with Apple Music.",
        },
        {
          q: "Do I have to create an account?",
          a: "No. There is nothing to sign up for. With iCloud, moments and kept songs sync in your private space; otherwise they stay on the device.",
        },
        {
          q: "Does Echoes listen to the music to choose?",
          a: "No. It works from what you write, from catalogue information (style, genre, year) and, when needed, from lyrics. The audio isn’t analysed.",
        },
        {
          q: "Are the suggestions always right?",
          a: "No, and they couldn’t be: they come from an AI model, which sometimes misreads you. That’s why you can answer “Not this” or explain yourself better. Echoes tries again, taking what you said into account.",
        },
        {
          q: "Which languages is the app in?",
          a: "English and Italian.",
        },
        {
          q: "Where does my data go?",
          a: "Almost all of it stays on your device and in your private iCloud. The details are in the [privacy policy](~/privacy/).",
        },
      ],
    },
    closing: {
      phrase: "What kind of moment is it?",
      body: "That’s the question on Echoes’ blank page. The rest is yours to write.",
    },
  },

  support: {
    meta: {
      title: "Support – Echoes Music",
      description:
        "How to contact Echoes Music support, and answers to the most common problems: Apple Intelligence, Apple Music, purchases, iCloud and your data.",
    },
    title: "Support",
    intro: [
      "Something not working, or not clear? The most common cases are answered below. If that’s not enough, write to us.",
    ],
    contactHeading: "Write to us",
    contact: [
      "E-mail: {owner.supportEmail}",
      "We reply in English and Italian. To help us help you, mention your device, the system version and what you were doing. There’s no need to send what you wrote in the app: we can’t see it, and we don’t need it.",
    ],
    topicsHeading: "Common cases",
    topics: [
      {
        q: "Echoes says it is searching by keyword",
        a: [
          "This happens when Apple Intelligence is off, still getting ready, or not available on the device. Turn it on in Settings › Apple Intelligence & Siri (on Mac: System Settings › Apple Intelligence & Siri). If you have just turned it on, the model can take a while to download.",
        ],
      },
      {
        q: "I only hear 30 seconds of each song",
        a: [
          "Without an active Apple Music subscription, Echoes plays previews. With a subscription, songs play in full. The subscription is managed with Apple, not with Echoes.",
        ],
      },
      {
        q: "Echoes finds no songs or can’t reach Apple Music",
        a: [
          "Check that you have allowed access to Apple Music: Settings › Apps › Echoes Music. Without that permission Echoes can’t search the catalogue or read your library.",
        ],
      },
      {
        q: "I bought unlimited requests but still see the limit",
        a: [
          "Open Echoes’ settings and tap “Restore purchases”, using the same Apple Account you bought with.",
        ],
      },
      {
        q: "I’d like a refund",
        a: [
          "Purchases go through Apple, which also handles refunds: request one at [reportaproblem.apple.com](https://reportaproblem.apple.com). We can’t issue refunds or see your payment details.",
        ],
      },
      {
        q: "My moments don’t appear on my other devices",
        a: [
          "Syncing uses your iCloud. Check that you are signed in with the same Apple Account on every device, that iCloud is on for Echoes Music and that there is storage available. If iCloud is off, moments stay on the device you wrote them on.",
        ],
      },
      {
        q: "I want to delete my data",
        a: [
          "You can do it all from the app: delete single moments from the Collection, and clear what Echoes has learned about your taste in Settings › Memory. Clearing applies to all your devices.",
          "To remove everything from iCloud as well: Settings › [your name] › iCloud › Manage Storage › Echoes Music. Deleting the app removes the data on the device.",
          "We keep no copies of your moments, requests or photos. The details are in the [privacy policy](~/privacy/).",
        ],
      },
      {
        q: "I want to stop sharing usage data",
        a: [
          "In Echoes, open Settings › Privacy and turn off “Share usage and crash reports”. Uploads stop at once and the counters on the device are cleared.",
        ],
      },
    ],
  },

  legal: {
    privacy: {
      title: "Privacy policy",
      description:
        "How Echoes Music handles data: what stays on your device and in your iCloud, what is sent to find music, and what is shared only with your consent.",
      intro: [
        "This policy covers the Echoes Music app and the website echoesmusic.it. It is written under Articles 13 and 14 of Regulation (EU) 2016/679 (the “GDPR”).",
        "In short: Echoes has no accounts, no advertising, and doesn’t track you. What you write is interpreted on your device; your moments live on the device and in your private iCloud, where we can’t read them. The only things that reach us, and only if you turn them on, are usage counts by category and crash reports.",
      ],
      sections: [
        {
          h: "1. Controller",
          body: [
            "The data controller is {owner.legalName}, {owner.address}, VAT no. {owner.vatNumber} (“we”, “us”).",
            "For any request about your data, write to {owner.privacyEmail}. No data protection officer (DPO) has been appointed, as the conditions that require one are not met.",
          ],
        },
        {
          h: "2. Data that stays on your device and in your iCloud",
          body: [
            "This data makes the app work and is not transmitted to us: we don’t receive it, can’t read it and keep no copies.",
            [
              "**What you write.** Requests are interpreted by Apple Intelligence, Apple’s language model, on your device.",
              "**Photos you add.** They are analysed on the device to draw a few cues about the scene (for example “sunset”, “city”, “warm light”). No faces, text, places or identities are recognised, and the photo doesn’t leave the device.",
              "**Moments, kept songs, plays and answers.** Your conversations (“moments”), the songs you keep, the ones you play in Echoes, and your “This is it” / “Not this” answers.",
              "**What Echoes learns about your taste.** A profile of musical preferences only, drawn from what you ask, answer, keep and play. You can read it and clear it in the app’s settings.",
              "**Apple Music library and listening history.** If you allow access to Apple Music, Echoes reads your library; if you turn on the dedicated option, your listening history as well. Reading happens on the device and is reduced to artists, genres, years and play counts.",
              "**The count of the day’s requests**, to apply the free limit.",
            ],
            "If iCloud is on, this data syncs between your devices through the private iCloud (CloudKit) database tied to your Apple Account. That space is yours: Apple runs it under its own privacy policy, and we, as developers, can’t access its contents. If iCloud is off, everything stays on the device.",
          ],
        },
        {
          h: "3. Data sent to find music",
          body: [
            "To answer you, the app has to consult a few services. The requests go straight from your device and don’t pass through servers of ours.",
            [
              "**Apple Music (Apple).** Artist names, titles and keywords drawn from your request, to search the catalogue; and the actions you ask for, such as playing a song or adding it to your library. Your relationship with Apple Music is governed by Apple’s terms and privacy policy.",
              "**LRCLIB.** When a song’s lyrics need checking, the app sends titles, artist names and keywords to LRCLIB (lrclib.net), a free and open lyrics archive. The request carries no name, account or identifier of yours; like any internet connection, it makes your IP address visible to LRCLIB.",
              "**Apple Private Cloud Compute.** When a song’s subject stays uncertain, the theme of your request, any setting, and short song summaries may be processed by an Apple model through Private Cloud Compute, the infrastructure Apple uses to run Apple Intelligence requests and which, as Apple states, does not store them or make them accessible to Apple. Your photos are never sent.",
            ],
          ],
        },
        {
          h: "4. Purchases",
          body: [
            "Unlimited requests are bought through the App Store. Payment is handled by Apple: we don’t receive your name, payment details or address. The app checks on the device, through Apple’s systems, whether the purchase is present. From Apple we receive only aggregated sales reports.",
          ],
        },
        {
          h: "5. Data we receive only with your consent",
          body: [
            "In the app’s settings, under Privacy, there is an option called “Share usage and crash reports”. It is off until you turn it on. If you do:",
            [
              "**Usage counts.** The app sends events by category to a server of ours: app launch; the kind of request you made and whether it included a photo (yes/no); whether Apple Intelligence was used; the outcome (success, empty, error); the time band it took; the band of how many songs were found; plays, skips, songs kept or removed and playback errors; “This is it” / “Not this” answers with the band of the song’s position; the operating system. The text of your requests, photos, titles, artists and any identifier of you or your device are never sent. The server is hosted with Supabase, which acts as our processor. As with any connection, the server receives the IP address the upload comes from: we don’t attach it to the counts or use it to identify you.",
              "**Crash reports.** If the app quits unexpectedly, the next time it opens it sends a report to Firebase Crashlytics (Google), our processor. The report contains technical information: the error trace, the device model, the system and app versions, and a random installation identifier generated by Crashlytics. It doesn’t contain your requests, photos or songs.",
            ],
            "You can withdraw consent at any time by turning the same option off: uploads stop, the counters on the device are cleared and crash reports not yet sent are deleted. Withdrawal doesn’t affect the lawfulness of earlier processing.",
          ],
        },
        {
          h: "6. The website echoesmusic.it",
          body: [
            "The site uses no cookies, no analytics or tracking tools, and loads nothing from third parties (the typeface, too, is served by the site itself). The details are in the [cookie notice](~/cookies/).",
            "As with any website, the provider that hosts it ({owner.hostingProvider}) processes on our behalf the technical data of the connection (IP address, date and time, page requested, browser type) in server logs, for as long as security and operation require.",
            "If you write to us for support, we process your e-mail address and the content of your message in order to reply.",
          ],
        },
        {
          h: "7. Purposes and legal bases",
          body: [
            [
              "**Providing the app and its features** (finding songs, checking lyrics, syncing, the daily limit, the purchase): performance of the contract you are party to, Art. 6(1)(b) GDPR. For this processing, carried out on the device or directly with the services listed in section 3, we receive no data.",
              "**Improving the app through usage counts and crash reports**: your consent, Art. 6(1)(a) GDPR.",
              "**Answering support requests**: steps taken at your request, Art. 6(1)(b) GDPR.",
              "**Security and operation of the website**: our legitimate interest, Art. 6(1)(f) GDPR.",
              "**Complying with legal obligations**, such as tax duties or requests from authorities: Art. 6(1)(c) GDPR.",
            ],
            "We make no decisions based solely on automated processing that produce legal effects on you, and we do no profiling for advertising. The profile of your musical taste only serves to choose songs, lives on your device and in your iCloud, and is not visible to us.",
          ],
        },
        {
          h: "8. Who receives data",
          body: [
            [
              "**Apple** (Apple Distribution International Ltd., Ireland, and Apple Inc., United States), for Apple Music, iCloud, the App Store, Apple Intelligence and Private Cloud Compute. Apple acts as an independent controller under its own [privacy policy](https://www.apple.com/legal/privacy/).",
              "**LRCLIB** ([lrclib.net](https://lrclib.net)), an independent service that receives the lyrics lookups described in section 3.",
              "**Supabase** (Supabase, Inc., United States), processor for the server that receives usage counts, hosted in the European Union, only if you have consented.",
              "**Google** (Google Ireland Ltd. and Google LLC), processor for Firebase Crashlytics, only if you have consented.",
              "**The website’s hosting provider**, processor for the server logs.",
            ],
            "We don’t sell data and don’t share it with third parties for marketing.",
          ],
        },
        {
          h: "9. Transfers outside the European Economic Area",
          body: [
            "Supabase and Google may also process data in the United States. Where they do, the transfer relies on the adequacy decision for the EU–US Data Privacy Framework, for participating companies, or on the standard contractual clauses approved by the European Commission (Arts. 45 and 46 GDPR).",
            "LRCLIB is an independent service whose servers may be located outside the European Economic Area: sending lyrics lookups is necessary to perform the service you ask of us (Art. 49(1)(b) GDPR).",
          ],
        },
        {
          h: "10. How long",
          body: [
            [
              "**Data on the device and in iCloud:** until you delete it, from the app or from iCloud settings, or until you delete the app.",
              "**Usage counts:** they carry no identifiers and are kept in aggregate form for {owner.analyticsRetention}.",
              "**Crash reports:** Firebase Crashlytics keeps them for 90 days.",
              "**Support messages:** for as long as it takes to answer you and, afterwards, for the period in which they may be needed to protect our rights.",
              "**Website logs:** for the period set by the hosting provider, normally a few weeks.",
            ],
          ],
        },
        {
          h: "11. Your rights",
          body: [
            "At any time you can ask us for access to your data, rectification, erasure, restriction of processing and portability, and you can object to processing based on legitimate interest (Arts. 15–22 GDPR). You can withdraw consent whenever you like, as described in section 5. Write to {owner.privacyEmail}: we reply within one month.",
            "Bear in mind that usage counts carry no identifiers and that your moments are not in our possession: for this data we may be unable to identify you (Art. 11 GDPR), and the most direct way to exercise your rights is to use the app and iCloud controls described on the [Support](~/support/) page.",
            "If you believe the processing breaches the law, you can lodge a complaint with the Italian data protection authority, the Garante per la protezione dei dati personali ([www.garanteprivacy.it](https://www.garanteprivacy.it)), or with the supervisory authority of the country where you live or work.",
          ],
        },
        {
          h: "12. Children",
          body: [
            "Echoes is not directed at children under 14, and we don’t knowingly collect children’s data. If you believe a child has sent us data, write to us and we will delete it.",
          ],
        },
        {
          h: "13. Security",
          body: [
            "The app and the site communicate over encrypted connections. Leaving your content on your device and in your iCloud is, above all, a security measure: what we never receive can’t be lost or used by us.",
          ],
        },
        {
          h: "14. Changes",
          body: [
            "If the app or the site change the way they handle data, we update this page and the date at the top. For significant changes we tell you in the app.",
          ],
        },
      ],
    },

    terms: {
      title: "Terms of use",
      description:
        "The conditions for using Echoes Music: licence, free requests and purchase, refunds through Apple, AI-generated suggestions, liability and governing law.",
      intro: [
        "These terms govern the use of the Echoes Music app (“Echoes”, “the app”) and of the website echoesmusic.it. By using the app you accept them. If you don’t agree, don’t use it.",
        "The app is provided by {owner.legalName}, {owner.address}, VAT no. {owner.vatNumber} (“we”, “us”).",
      ],
      sections: [
        {
          h: "1. What Echoes is",
          body: [
            "Echoes is an app that, starting from what you write or from a photo, suggests songs in the Apple Music catalogue and lets you play them, keep them and find them again. Conversations are called “moments”.",
          ],
        },
        {
          h: "2. Requirements",
          body: [
            "To use Echoes you need a compatible Apple device running iOS, iPadOS, macOS or visionOS 26.4 or later, and access to Apple Music. Interpreting requests needs Apple Intelligence: if it is off or unavailable, the app searches by keyword, with less precise results. Playing songs in full needs an Apple Music subscription, which is an Apple service, separate from Echoes and not included in its price.",
          ],
        },
        {
          h: "3. Licence",
          body: [
            "We grant you a personal, non-exclusive, non-transferable, revocable licence to use the app on Apple devices you own or control, within the usage rules of the Apple Media Services Terms and Conditions. The app is licensed, not sold.",
            "You may not copy, modify, decompile or distribute the app, or transfer, rent or sublicense it, except where the law gives you a right that can’t be waived.",
          ],
        },
        {
          h: "4. Free requests and purchase",
          body: [
            "The app includes 10 requests a day interpreted by Apple Intelligence. Only requests that return songs count; the count restarts at midnight, local time. Lookups of a specific title, artist or album, and keyword searches, are not counted.",
            "A one-time in-app purchase (“Unlimited requests”) removes the daily limit. It is not a subscription and doesn’t renew. The price is the one shown on the App Store at the time of purchase, including applicable taxes.",
            "The purchase is tied to your Apple Account and can be restored from the app’s settings on your other compatible devices.",
            "We may change the number of free requests in future; anyone who has already bought unlimited requests keeps them.",
          ],
        },
        {
          h: "5. Payment, withdrawal and refunds",
          body: [
            "Payment is handled by Apple through the App Store, under Apple’s conditions. We don’t receive your payment details.",
            "If you are a consumer in the European Union you have the right to withdraw within 14 days of buying digital content, within the limits set by law and by Apple’s terms. Withdrawal and refunds are requested from Apple, at [reportaproblem.apple.com](https://reportaproblem.apple.com): we can’t issue refunds directly.",
          ],
        },
        {
          h: "6. Acceptable use",
          body: [
            "Use Echoes for your own listening. You may not:",
            [
              "use the app for unlawful purposes or to infringe anyone’s rights;",
              "get around the daily limit, the app’s protections or those of Apple Music;",
              "extract data by automated means from the app or the services it connects to;",
              "use the app to train artificial intelligence models or to build a competing service.",
            ],
          ],
        },
        {
          h: "7. AI-generated suggestions",
          body: [
            "Echoes’ suggestions, the sentences that accompany them and what the app learns about your taste are generated by artificial intelligence models. They may be inaccurate, incomplete or not what you meant, and may include songs with explicit content if your Apple Music account allows it.",
            "Indications of a song’s mood, energy and subject are estimates based on style, catalogue information and, where available, lyrics: the app doesn’t analyse audio. They are not professional advice of any kind, and Echoes is not a medical or therapeutic tool.",
          ],
        },
        {
          h: "8. Apple Music and other third-party services",
          body: [
            "The catalogue, playback, library and previews are provided by Apple Music, an Apple service subject to Apple’s terms. Which songs are available depends on your country and subscription and may change without notice.",
            "To check lyrics the app consults LRCLIB, an independent archive. We don’t control these services and are not responsible for their availability or content.",
          ],
        },
        {
          h: "9. Intellectual property",
          body: [
            "The app, its name, design and texts belong to us or our licensors. Music, artwork and lyrics belong to their respective owners: Echoes transfers no rights in them to you and doesn’t allow downloading them.",
            "What you write remains yours. We don’t receive it and acquire no rights in it.",
            "Third-party components used in the app and the site are listed in the [Acknowledgements](~/acknowledgements/).",
          ],
        },
        {
          h: "10. Availability and changes to the app",
          body: [
            "We work to make Echoes run well, but we don’t guarantee that it will always be available or free of errors. We may update, change or withdraw features, including to follow changes in Apple’s systems or third-party services. If a change significantly reduces what you bought, the rights the law gives you are unaffected.",
          ],
        },
        {
          h: "11. Warranties and liability",
          body: [
            "If you are a consumer, you have the rights provided by law, including the legal guarantee of conformity for digital content and services (in Italy, Arts. 135-octies ff. of the Consumer Code). Nothing in these terms limits them.",
            "Subject to the above, and to the extent the law allows, the app is provided “as is” and we are not liable for indirect or unforeseeable damage, or for damage caused by third-party services, by use contrary to these terms, or by events beyond our reasonable control. We don’t exclude or limit liability for wilful misconduct or gross negligence, or any liability the law doesn’t allow to be excluded.",
          ],
        },
        {
          h: "12. Duration and termination",
          body: [
            "The licence lasts for as long as you use the app. You can stop at any time by deleting it. If you seriously breach these terms, the licence ends and you must stop using the app.",
          ],
        },
        {
          h: "13. Terms relating to Apple",
          body: [
            "These terms are an agreement between you and us, not with Apple. As regards use of the app on Apple devices:",
            [
              "Apple is not responsible for the app or its content, and has no obligation to provide maintenance or support for the app.",
              "If the app fails to conform to an applicable warranty, you may notify Apple, which will refund the purchase price, if any; to the maximum extent permitted by law, Apple has no other warranty obligation with respect to the app.",
              "Apple is not responsible for addressing claims by you or third parties relating to the app or your possession and use of it, including product liability claims, claims that the app fails to conform to a legal requirement, and claims under consumer protection or privacy law.",
              "If a third party claims that the app infringes its intellectual property rights, we, not Apple, are responsible for handling the claim.",
              "You represent that you are not located in a country subject to a US Government embargo or designated by it as a “terrorist supporting” country, and that you are not on any US Government list of prohibited or restricted parties.",
              "Apple and its subsidiaries are third-party beneficiaries of these terms: on your acceptance, Apple has the right to enforce them against you.",
            ],
          ],
        },
        {
          h: "14. Governing law and courts",
          body: [
            "These terms are governed by Italian law. If you are a consumer, the mandatory protections of the law of the country where you live still apply, and the competent court is that of your place of residence or domicile. In all other cases the Court of Milan has exclusive jurisdiction.",
          ],
        },
        {
          h: "15. Changes to these terms",
          body: [
            "We may update these terms, for example when the app changes. We publish the new version on this page with its date and, for significant changes, tell you in the app. If you keep using the app after the new version takes effect, you accept it.",
          ],
        },
        {
          h: "16. Contact",
          body: [
            "For questions about these terms: {owner.supportEmail}. For help, see the [Support](~/support/) page.",
          ],
        },
      ],
    },

    cookies: {
      title: "Cookie notice",
      description:
        "echoesmusic.it uses no cookies and no tracking tools. Here is what is stored in your browser, and why there is no banner.",
      intro: ["This site uses no cookies. That’s why there is no banner to accept."],
      sections: [
        {
          h: "What we don’t do",
          body: [
            [
              "No cookies, ours or anyone else’s.",
              "No visit analytics, no advertising pixels, no tracking.",
              "Nothing loaded from other domains: pages, images and the typeface all come from echoesmusic.it.",
            ],
          ],
        },
        {
          h: "What is stored in your browser",
          body: [
            "One thing, and only if you use the language switcher: the language you picked, saved in the browser’s local storage under the name “echoes.lang”. It lets the site offer you that language again when you return to its main address. It contains no personal data, is never sent to a server, and stays until you clear the site’s data from your browser.",
            "It is technical storage, needed to provide a feature you asked for, so it requires no consent (Art. 5(3) of the ePrivacy Directive; in Italy, Art. 122 of the Privacy Code and the Garante’s guidelines of 10 June 2021).",
          ],
        },
        {
          h: "Server logs",
          body: [
            "Like any website, the server hosting these pages logs the technical data of requests (IP address, date and time, page, browser type). This is covered in the [privacy policy](~/privacy/).",
          ],
        },
        {
          h: "The app",
          body: [
            "The Echoes Music app is not a website and uses no cookies. What it processes, and where, is explained in the [privacy policy](~/privacy/).",
          ],
        },
        {
          h: "If something changes",
          body: [
            "If the site ever uses cookies or tools that need your consent, we will update this page and ask you first.",
          ],
        },
      ],
    },

    legal: {
      title: "Legal notice",
      description: "Who publishes Echoes Music and the website echoesmusic.it: publisher details, contacts, trademarks and rights.",
      intro: ["Information about who publishes the Echoes Music app and this website."],
      sections: [
        {
          h: "Who we are",
          body: [
            "{owner.legalName}",
            "{owner.address}",
            "VAT no.: {owner.vatNumber}",
            "E-mail: {owner.supportEmail}",
            "{owner.pec?Certified e-mail (PEC): }",
          ],
        },
        {
          h: "Rights in the content",
          body: [
            "The texts, design and images of this site and of the app belong to us or our licensors and may not be reproduced without permission, except for uses the law allows.",
            "Song titles and artist names mentioned on the site appear only as examples and belong to their respective owners. The screenshots show the app with sample data.",
          ],
        },
        {
          h: "Trademarks",
          body: [
            "Apple, Apple Music, Apple Intelligence, iPhone, iPad, Mac, Apple Vision Pro, iCloud and App Store are trademarks of Apple Inc., registered in the U.S. and other countries. Echoes Music is an independent app: it is not affiliated with, approved by or sponsored by Apple.",
          ],
        },
        {
          h: "Links",
          body: [
            "The site contains links to third-party websites (for example Apple and LRCLIB). We don’t control their content and are not responsible for it.",
          ],
        },
        {
          h: "Other documents",
          body: [
            "[Privacy policy](~/privacy/), [Terms of use](~/terms/), [Cookie notice](~/cookies/), [Acknowledgements](~/acknowledgements/), [Support](~/support/).",
          ],
        },
      ],
    },

    acknowledgements: {
      title: "Acknowledgements",
      description: "The third-party components and services used by the Echoes Music app and by this website, with their licences.",
      intro: ["Echoes exists thanks to other people’s work too. Here is the list, with the licences."],
      sections: [
        {
          h: "Bricolage Grotesque",
          body: [
            "The typeface of your words, in the app and on this site. Copyright 2022 The Bricolage Grotesque Project Authors, used under the SIL Open Font License 1.1.",
            "[Licence text](/fonts/OFL.txt) · [Project](https://github.com/ateliertriay/bricolage)",
          ],
        },
        {
          h: "LRCLIB",
          body: ["Lyrics are checked against LRCLIB, a free and open lyrics archive. [lrclib.net](https://lrclib.net)"],
        },
        {
          h: "Apple",
          body: [
            "The app uses MusicKit for the Apple Music catalogue and playback, Apple Intelligence models to interpret requests, Vision to read photos on the device, CloudKit for syncing and StoreKit for the purchase.",
          ],
        },
        {
          h: "Firebase Crashlytics",
          body: [
            "For crash reports, only if you turn them on. A Google SDK distributed under the Apache 2.0 licence. [firebase.google.com](https://firebase.google.com/docs/crashlytics)",
          ],
        },
        {
          h: "This website",
          body: [
            "Built with [Vite](https://vite.dev) and [React](https://react.dev) (MIT licence) and published as static pages, with no third-party scripts.",
          ],
        },
      ],
    },
  },
};
