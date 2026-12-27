/**
 * WHO PUBLISHES ECHOES — the facts the legal pages need.
 *
 * Fill every field. An empty string is rendered on the pages as a highlighted
 * "to be completed" marker and listed as a warning by `npm run dev` / `npm run build`,
 * so nothing here is ever silently missing or invented.
 *
 * The four values marked (*) were copied from the privacy policy of the previous
 * site (src/legal/privacyContent.ts, April 2026). Confirm they are still right.
 */
export const OWNER = {
  /** (*) Legal name of the controller / licensor (person or company). */
  legalName: "Pernozzoli Massimo",
  /** (*) Registered address. */
  address: "via Gino Severini 1, 20138 Milano (Italia)",
  /** (*) VAT number (Partita IVA). */
  vatNumber: "13577530960",
  /** (*) E-mail for privacy requests (the old policy used this address). */
  privacyEmail: "massimo.pernozzoli@widipec.it",
  /** E-mail shown on the Support page and given to App Store Connect. */
  supportEmail: "echoes@pynkstudio.eu",
  /** Certified e-mail (PEC), if you want it in the legal notice. Optional: leave "" to omit the line. */
  pec: "",
  /** Company that hosts this website (name and country), e.g. "Vercel Inc. (USA)". */
  hostingProvider: "Vercel Inc. (USA)",
  /** How long the opt-in usage counts are kept on the server, as a phrase, e.g. "24 mesi" / "24 months". */
  analyticsRetention: { it: "90 giorni", en: "90 days" },
} as const;

/** Fields that may stay empty without a warning. */
export const OPTIONAL_OWNER_FIELDS = ["pec"] as const;
