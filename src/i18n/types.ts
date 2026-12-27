/**
 * The shape of one translation file. Every locale must provide all of it:
 * TypeScript fails the build if a key is missing.
 *
 * Inline markup allowed in any `Rich` string:
 *   **bold**, [link text](https://… or /path), and {owner.field} tokens
 *   that are filled from src/config/owner.ts (or flagged when empty).
 * Internal links start with "~/" and are resolved to the current locale, e.g. [Privacy](~/privacy/).
 */
export type Rich = string;

/** A paragraph, or a bulleted list of paragraphs. */
export type Block = Rich | Rich[];

export interface LegalSection {
  h: string;
  body: Block[];
}

export interface LegalDoc {
  /** Page title and <h1>. */
  title: string;
  /** Meta description. */
  description: string;
  /** Short introduction under the title. */
  intro: Block[];
  sections: LegalSection[];
}

export interface Shot {
  /** File name without size and extension, in public/shots/. */
  file: string;
  /** Optional variant shown when the visitor's system is in dark mode. */
  dark?: string;
  alt: string;
  caption: string;
}

export interface Dictionary {
  /** BCP 47 tag for <html lang> and hreflang, e.g. "it". */
  lang: string;
  /** Open Graph locale, e.g. "it_IT". */
  ogLocale: string;
  /** The language's own name, shown in the switcher. */
  languageName: string;

  common: {
    skipToContent: string;
    languageLabel: string;
    comingSoon: string;
    download: string;
    comingSoonNote: string;
    updated: string;
    /** Label of the marker shown where an owner fact is still empty. {field} is replaced. */
    missing: string;
    nav: { feel: string; privacy: string; pricing: string; faq: string };
    footer: {
      tagline: string;
      legalHeading: string;
      trademark: string;
    };
    pages: {
      home: string;
      support: string;
      privacy: string;
      terms: string;
      cookies: string;
      legal: string;
      acknowledgements: string;
    };
    notFound: { title: string; body: string; back: string };
  };

  home: {
    meta: { title: string; description: string };
    hero: {
      name: string;
      lede: string;
      /** The example phrase. Only `last` gets the echo, so keep it short: it never wraps. */
      phrase: { lead: string; last: string };
      reading: string;
      songsLabel: string;
      songs: { title: string; artist: string }[];
      note: string;
    };
    feel: {
      title: string;
      items: { h: string; p: string }[];
    };
    examples: {
      title: string;
      intro: string;
      items: { prompt: string; result: string }[];
    };
    screens: {
      title: string;
      shots: Shot[];
    };
    privacy: {
      title: string;
      items: { h: string; p: string }[];
      link: string;
    };
    pricing: {
      title: string;
      body: string[];
    };
    requirements: {
      title: string;
      items: string[];
    };
    faq: {
      title: string;
      items: { q: string; a: Rich }[];
    };
    closing: {
      /** Short headline that gets the echo. */
      phrase: string;
      body: string;
    };
  };

  support: {
    meta: { title: string; description: string };
    title: string;
    intro: Block[];
    contactHeading: string;
    contact: Block[];
    topicsHeading: string;
    topics: { q: string; a: Block[] }[];
  };

  legal: {
    privacy: LegalDoc;
    terms: LegalDoc;
    cookies: LegalDoc;
    legal: LegalDoc;
    acknowledgements: LegalDoc;
  };
}
