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

/** Short copy on the home page: "\n" is where a line may end, so sentences are never cut at random. */
export type Lines = string;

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
  alt: string;
  /** The photo this screen answers to, laid on the phone. A 3:4 file in public/shots/, with its size. */
  photo?: { file: string; alt: string };
}

/** The colour and the shape a moment takes in the hero. Defined in src/client/sky.ts and site.css. */
export type SceneId = "night" | "summer" | "rain" | "slow" | "free";

/** One moment played in the hero. Only `last` gets the echo and never wraps: keep it under 18 characters. */
export interface Moment {
  scene: SceneId;
  lead: string;
  last: string;
  /** What the friend says when handing over the songs. */
  reading: string;
  songs: { title: string; artist: string }[];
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
    /** The top bar's button on narrow screens. */
    downloadShort: string;
    updated: string;
    /** Label of the marker shown where an owner fact is still empty. {field} is replaced. */
    missing: string;
    footer: {
      examples: string;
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
      title: string;
      moments: Moment[];
      songsLabel: string;
      dock: { label: string; placeholder: string; send: string; surprise: string; pause: string; play: string };
      /** Shown on the page while the visitor's field is empty. */
      blank: string;
      /** Waiting lines, the same the app says. */
      waiting: string[];
      /** The answer to what a visitor writes: the site cannot search, so it says where the song is. */
      reply: { soon: string; live: string };
    };
    wall: { title: string; lines: string[]; after: string };
    story: { h: string; p: Lines; shot: Shot }[];
    price: { word: string; body: Lines };
    privacy: {
      title: string;
      /** Private words as someone writes them, and what gets to the maker of the app meanwhile: nothing. */
      yours: string;
      ours: string;
      nothing: string;
      words: string;
      facts: { h: string; p: Lines }[];
      /** What does go out, said plainly right before the link to the policy. */
      leaves: string;
      link: string;
    };
    faq: { title: string; items: { q: string; a: Rich }[] };
    closing: { phrase: string; body: string };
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
