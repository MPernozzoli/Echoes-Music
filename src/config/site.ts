/**
 * Site-wide constants. Nothing here is translated copy.
 */

/** Canonical origin, no trailing slash. */
export const SITE_URL = "https://echoesmusic.it";

/**
 * The App Store page of Echoes Music. No country in the address: Apple opens the visitor's own store.
 * The download buttons and the structured data use it.
 */
export const APP_STORE_URL: string = "https://apps.apple.com/app/id6850272104";

/** Google Search Console ownership tag (kept from the previous site). */
export const GOOGLE_SITE_VERIFICATION = "rRwCE0AK9X67ZCVpAxxAP_lxirPWjlMJM6jFGmcQU7w";

/** ISO date of the last revision of the legal texts, shown on every legal page. */
export const LEGAL_UPDATED = "2026-12-27";

/** localStorage key that remembers a language picked with the switcher. Nothing else is stored. */
export const LANG_STORAGE_KEY = "echoes.lang";

/** Facts about the app that the copy and the structured data quote. Source: the Xcode project. */
export const APP = {
  name: "Echoes Music",
  minOS: "27",
  freeRequestsPerDay: 10,
} as const;
