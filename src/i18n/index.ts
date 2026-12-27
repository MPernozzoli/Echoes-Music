import type { Dictionary } from "./types";
import { it } from "./locales/it";
import { en } from "./locales/en";

/**
 * Every language of the site.
 * To add one: copy a file in ./locales, translate it, and add one entry here.
 * The key is the URL prefix (/it/, /en/, …).
 */
export const locales = { it, en } satisfies Record<string, Dictionary>;

export type Locale = keyof typeof locales;

/** Served at "/" to visitors without JavaScript. Its own address (/en/) is the canonical and the x-default for crawlers. */
export const defaultLocale: Locale = "en";

export const localeCodes = Object.keys(locales) as Locale[];

/**
 * Language prefixes the previous site published and this one no longer has.
 * They get a redirect page to the default language. An entry is ignored as soon
 * as the language is added to `locales`.
 */
export const retiredLocales = ["fr", "de", "es", "pt"];
