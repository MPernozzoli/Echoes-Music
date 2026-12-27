# Echoes Music

Echoes Music is a native app for iPhone, iPad, Mac and Apple Vision Pro: you write a feeling, a memory or a moment
(or add a photo) and it suggests real songs on Apple Music.

This repository holds two things:

| Folder | What it is |
|---|---|
| `Echoes Music/` | The app (SwiftUI, Xcode project). The product. |
| `src/`, `public/`, `vite.config.ts` | The showcase website published at **echoesmusic.it**: home page, legal pages, support. |
| `docs/` | Design direction, app screenshots, the App Store Connect notes (`docs/app-store-connect.md`), site screenshots (`docs/site/`). |

The old web app (Supabase, Spotify, Stripe) has been removed. The site has no backend, no accounts and no environment variables.

## The website

Static HTML, generated at build time. No JavaScript framework reaches the browser: React is used only as the
template language while building. The home page adds one small script (`src/client/`) for the animated hero and the
scroll effects; without it, or with reduced motion, the page is complete and still. No cookies, no trackers, no third-party requests.

```sh
npm install
npm run dev      # http://localhost:8080 — pages are rendered on each request
npm run build    # type-check, then write the whole site to dist/
npm run check    # verify dist/: links, hreflang, sitemap, no third-party resources
npm run preview  # serve dist/ locally
```

### Where things are

| File | Purpose |
|---|---|
| `src/config/site.ts` | Site URL, **`APP_STORE_URL`**, Search Console tag, date of the legal texts. |
| `src/config/owner.ts` | Who publishes Echoes: legal name, address, VAT, e-mails, hosting provider. Empty fields are flagged on the pages and listed by the build. |
| `src/i18n/locales/*.ts` | All copy, one file per language (home, support, legal texts). |
| `src/i18n/index.ts` | The list of languages. |
| `src/components/`, `src/render.tsx` | Page templates, `<head>`, sitemap, redirects for old addresses. |
| `src/client/home.ts` | The home page in motion: moments that write themselves, the visitor's own moment (never sent anywhere), scroll. |
| `src/client/sky.ts` | The beating disc and its echo: colour and shape of every scene. Grounds are repeated in `site.css`. |
| `src/styles/site.css` | The whole stylesheet. Colours and type follow `docs/design/direzione-design.md`. |
| `public/` | Font (with its licence), icons, Open Graph images, app screenshots (`public/shots/`). |

### When the app is on the App Store

Paste its link into `APP_STORE_URL` in `src/config/site.ts`. Every "coming soon" notice becomes a download button
and the structured data gains the link. Then update the "When is it out?" answer in each locale file.

### Adding a language

1. Copy `src/i18n/locales/en.ts` to, say, `fr.ts`, rename the export and translate it. TypeScript reports any missing key.
2. Add it to `locales` in `src/i18n/index.ts`.

Routes (`/fr/…`), the language switcher, hreflang, the sitemap and the browser-language redirect on `/` all follow.
Optional: add `public/og-fr.png` (1200×630) and localised screenshots in `public/shots/`.

### URLs

Every page lives under its language: `/it/`, `/it/privacy/`, `/en/support/`, …
`/` sends browsers to their language (the choice made with the switcher wins) and serves the English page to anything
without JavaScript. Old addresses of the web app (`/privacy`, `/terms`, `/pricing`, `/chat`, `/fr`, …) are small redirect pages.

### Screenshots

`public/shots/<name>-420.webp` and `-840.webp`, made from `docs/design/screens/`:

```sh
magick docs/design/screens/NAME.png -resize 840x -strip tmp.png && cwebp -q 82 tmp.png -o public/shots/NAME-840.webp
```

Which screenshots each language shows is set in `home.story` of its locale file.
