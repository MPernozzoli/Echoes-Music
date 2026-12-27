/**
 * Site-wide constants. Nothing here is translated copy.
 */

/** Canonical origin, no trailing slash. */
export const SITE_URL = "https://echoesmusic.it";

/**
 * The App Store page of Echoes Music.
 * The app is not published yet, so this is empty and the site says "coming soon".
 * When the app is live, paste the link here (e.g. "https://apps.apple.com/app/id0000000000"):
 * every "coming soon" notice becomes a download button, and the structured data gains the link.
 */
export const APP_STORE_URL = "";

/** Google Search Console ownership tag (kept from the previous site). */
export const GOOGLE_SITE_VERIFICATION = "rRwCE0AK9X67ZCVpAxxAP_lxirPWjlMJM6jFGmcQU7w";

/** ISO date of the last revision of the legal texts, shown on every legal page. */
export const LEGAL_UPDATED = "2026-12-27";

/** localStorage key that remembers a language picked with the switcher. Nothing else is stored. */
export const LANG_STORAGE_KEY = "echoes.lang";

/** Facts about the app that the copy and the structured data quote. Source: the Xcode project. */
export const APP = {
  name: "Echoes Music",
  minOS: "26.4",
  freeRequestsPerDay: 10,
} as const;
