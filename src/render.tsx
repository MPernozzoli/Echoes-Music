/**
 * Turns the translations into static HTML. Runs only at build time (and in the dev server):
 * no React reaches the browser. See vite.config.ts for how it is called.
 */
import type { ReactNode } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { APP, APP_STORE_URL, GOOGLE_SITE_VERIFICATION, LANG_STORAGE_KEY, LEGAL_UPDATED, SITE_URL } from "./config/site";
import { defaultLocale, localeCodes, locales, retiredLocales, type Locale } from "./i18n";
import { Home } from "./components/Home";
import { Layout, pageIds, pagePath, type PageId } from "./components/Layout";
import { LegalPage, NotFoundPage, SupportPage } from "./components/Doc";
import { missingOwnerFields } from "./lib/rich";

export interface Assets {
  /** Stylesheet URLs. */
  css: string[];
  /** Module script of the home page. */
  homeJs: string;
}

export interface Page {
  /** URL path, e.g. "/it/privacy/". */
  path: string;
  /** File written to the output folder, e.g. "it/privacy/index.html". */
  file: string;
  html: string;
  status: number;
}

const abs = (path: string) => SITE_URL + path;

/**
 * Old addresses of the previous web app, and where they go now.
 * Each gets a small redirect page, so links and search results keep working on any static host.
 * Value: [page, hash].
 */
const legacyRoutes: Record<string, [PageId, string]> = {
  privacy: ["privacy", ""],
  terms: ["terms", ""],
  "user-agreement": ["terms", ""],
  cookies: ["cookies", ""],
  support: ["support", ""],
  legal: ["legal", ""],
  acknowledgements: ["acknowledgements", ""],
  pricing: ["", "#pricing"],
  "pricing/plan": ["", "#pricing"],
  "pricing/tokens": ["", "#pricing"],
  chat: ["", ""],
  discover: ["", ""],
  history: ["", ""],
  favorites: ["", ""],
  profile: ["", ""],
  insights: ["", ""],
  auth: ["", ""],
  "auth/callback": ["", ""],
  "spotify-callback": ["", ""],
  admin: ["", ""],
  "music-for-emotions": ["", ""],
  "musik-fuer-emotionen": ["", ""],
};

/**
 * Picks the visitor's language: the one chosen with the switcher, else the browser's, else the default.
 * `target` is the path after the locale ("" or "privacy/"), `hash` an optional fragment.
 * Only "/" and the old addresses run this. Pages under /it/, /en/… never redirect, so nobody is trapped
 * and crawlers always get the language they asked for.
 */
function redirectScript(target: string | null, hash: string, onlyIfKnown = false): string {
  const pick = `var s=${JSON.stringify(localeCodes)},d=${JSON.stringify(defaultLocale)},l=null;try{var p=localStorage.getItem(${JSON.stringify(
    LANG_STORAGE_KEY,
  )});if(p&&s.indexOf(p)>-1)l=p}catch(e){}if(!l){var n=navigator.languages&&navigator.languages.length?navigator.languages:[navigator.language||""];for(var i=0;i<n.length&&!l;i++){var c=String(n[i]).toLowerCase().split("-")[0];if(s.indexOf(c)>-1)l=c}}l=l||d;`;
  if (target !== null) {
    return `(function(){${pick}location.replace("/"+l+"/"+${JSON.stringify(target)}+(${JSON.stringify(hash)}||location.hash))})();`;
  }
  // The address decides: used by "/" and by the 404 page, for hosts that answer unknown
  // or slash-less addresses (/privacy, /it) with one of those two files.
  const map: Record<string, string> = {};
  for (const [old, [page, h]] of Object.entries(legacyRoutes)) map[old] = (page ? `${page}/` : "") + h;
  for (const code of retiredLocales) if (!(code in locales)) map[code] = "";
  const known = pageIds.filter((p) => p !== "");
  return `(function(){${pick}var m=${JSON.stringify(map)},g=${JSON.stringify(known)},k=location.pathname.replace(/^\\/+|\\/+$/g,""),a=k.split("/"),t=null;if(k==="")t="";else if(m.hasOwnProperty(k))t=m[k];else if(s.indexOf(a[0])>-1&&(a.length===1||(a.length===2&&g.indexOf(a[1])>-1))){l=a[0];t=a[1]?a[1]+"/":""}${
    onlyIfKnown ? 'if(t===null||location.pathname==="/"+l+"/"+t)return;' : 'if(t===null)t="";'
  }location.replace("/"+l+"/"+t+(t.indexOf("#")>-1?"":location.hash))})();`;
}

/** Remembers the language when the visitor picks one. The only thing the site ever stores. */
const rememberLanguageScript = `document.addEventListener("click",function(e){var a=e.target&&e.target.closest?e.target.closest("a[data-lang]"):null;if(a){try{localStorage.setItem(${JSON.stringify(
  LANG_STORAGE_KEY,
)},a.getAttribute("data-lang"))}catch(x){}}});`;

/**
 * Titles start hidden only when the script that reveals them is on its way.
 * If it fails to load, the page goes back to being complete and still.
 */
const homeGate = (src: string) =>
  `(function(d){d.classList.add("js");addEventListener("error",function(e){var t=e.target;if(t&&t.tagName==="SCRIPT"&&t.getAttribute("src")===${JSON.stringify(src)})d.classList.remove("js")},true)})(document.documentElement);`;

interface Head {
  locale: Locale;
  page: PageId | "404";
  title: string;
  description: string;
  /** Root "/" only: the default-language home, with the language redirect. */
  root?: boolean;
}

function structuredData(locale: Locale): string {
  const t = locales[locale];
  const graph = [
    {
      "@type": "Organization",
      "@id": `${SITE_URL}/#organization`,
      name: APP.name,
      url: `${SITE_URL}/`,
      logo: abs("/icon-512.png"),
    },
    {
      "@type": "WebSite",
      "@id": `${SITE_URL}/#website`,
      url: `${SITE_URL}/`,
      name: APP.name,
      publisher: { "@id": `${SITE_URL}/#organization` },
      inLanguage: localeCodes.map((c) => locales[c].lang),
    },
    {
      "@type": "SoftwareApplication",
      "@id": `${SITE_URL}/#app`,
      name: APP.name,
      description: t.home.meta.description,
      url: abs(pagePath(locale, "")),
      image: abs("/icon-512.png"),
      applicationCategory: "MusicApplication",
      operatingSystem: `iOS ${APP.minOS}, iPadOS ${APP.minOS}, macOS ${APP.minOS}, visionOS ${APP.minOS}`,
      inLanguage: ["it", "en"],
      publisher: { "@id": `${SITE_URL}/#organization` },
      // Free to download; the unlimited purchase is priced on the App Store, so no figure is stated here.
      offers: { "@type": "Offer", price: "0", priceCurrency: "EUR" },
      ...(APP_STORE_URL ? { downloadUrl: APP_STORE_URL, installUrl: APP_STORE_URL } : {}),
    },
  ];
  return JSON.stringify({ "@context": "https://schema.org", "@graph": graph }).replace(/</g, "\\u003c");
}

function Document({ head, assets, children }: { head: Head; assets: Assets; children: ReactNode }) {
  const t = locales[head.locale];
  const isPage = head.page !== "404";
  const page = (isPage ? head.page : "") as PageId;
  const canonical = abs(pagePath(head.locale, page));
  const ogImage = abs(`/og-${head.locale}.png`);
  return (
    <html lang={t.lang}>
      <head>
        <meta charSet="utf-8" />
        <meta name="viewport" content="width=device-width, initial-scale=1" />
        {(head.root || !isPage) && (
          <script dangerouslySetInnerHTML={{ __html: redirectScript(null, "", !isPage) }} />
        )}
        <title>{head.title}</title>
        <meta name="description" content={head.description} />
        <meta name="google-site-verification" content={GOOGLE_SITE_VERIFICATION} />
        {isPage ? (
          <>
            <link rel="canonical" href={canonical} />
            {localeCodes.map((code) => (
              <link key={code} rel="alternate" hrefLang={locales[code].lang} href={abs(pagePath(code, page))} />
            ))}
            <link
              rel="alternate"
              hrefLang="x-default"
              href={page === "" ? `${SITE_URL}/` : abs(pagePath(defaultLocale, page))}
            />
          </>
        ) : (
          <meta name="robots" content="noindex" />
        )}
        <meta name="color-scheme" content="light dark" />
        <meta name="theme-color" content="#e8ebf0" media="(prefers-color-scheme: light)" />
        <meta name="theme-color" content="#141a33" media="(prefers-color-scheme: dark)" />
        <link rel="icon" href="/favicon.ico" sizes="48x48" />
        <link rel="icon" href="/icon-512.png" type="image/png" sizes="512x512" />
        <link rel="apple-touch-icon" href="/apple-touch-icon.png" />
        <link rel="preload" href="/fonts/BricolageGrotesque.woff2" as="font" type="font/woff2" crossOrigin="anonymous" />
        {assets.css.map((href) => (
          <link key={href} rel="stylesheet" href={href} />
        ))}
        <meta property="og:type" content="website" />
        <meta property="og:site_name" content={APP.name} />
        <meta property="og:title" content={head.title} />
        <meta property="og:description" content={head.description} />
        <meta property="og:url" content={canonical} />
        <meta property="og:locale" content={t.ogLocale} />
        {localeCodes
          .filter((c) => c !== head.locale)
          .map((c) => (
            <meta key={c} property="og:locale:alternate" content={locales[c].ogLocale} />
          ))}
        <meta property="og:image" content={ogImage} />
        <meta property="og:image:width" content="1200" />
        <meta property="og:image:height" content="630" />
        <meta property="og:image:alt" content={`${t.home.hero.moments[0].lead} ${t.home.hero.moments[0].last}`} />
        <meta name="twitter:card" content="summary_large_image" />
        <meta name="twitter:title" content={head.title} />
        <meta name="twitter:description" content={head.description} />
        <meta name="twitter:image" content={ogImage} />
        {head.page === "" && (
          <>
            <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: structuredData(head.locale) }} />
            <script dangerouslySetInnerHTML={{ __html: homeGate(assets.homeJs) }} />
            <script type="module" src={assets.homeJs} />
          </>
        )}
      </head>
      <body className={head.page === "" ? "home" : undefined}>
        {children}
        <script dangerouslySetInnerHTML={{ __html: rememberLanguageScript }} />
      </body>
    </html>
  );
}

function html(node: ReactNode): string {
  return "<!doctype html>" + renderToStaticMarkup(node);
}

function renderPage(locale: Locale, page: PageId, assets: Assets, root = false): string {
  const t = locales[locale];
  let title: string;
  let description: string;
  let body: ReactNode;
  if (page === "") {
    ({ title, description } = t.home.meta);
    body = <Home locale={locale} />;
  } else if (page === "support") {
    ({ title, description } = t.support.meta);
    body = <SupportPage locale={locale} />;
  } else {
    const doc = t.legal[page];
    title = `${doc.title} – ${t.common.pages.home}`;
    description = doc.description;
    body = <LegalPage locale={locale} doc={doc} />;
  }
  return html(
    <Document head={{ locale, page, title, description, root }} assets={assets}>
      <Layout locale={locale} page={page}>
        {body}
      </Layout>
    </Document>,
  );
}

/** A redirect page for an address the site used to have. Works without server configuration. */
function renderStub(page: PageId, hash: string): string {
  const fallback = pagePath(defaultLocale, page) + hash;
  return html(
    <html lang={locales[defaultLocale].lang}>
      <head>
        <meta charSet="utf-8" />
        <title>{APP.name}</title>
        <link rel="canonical" href={abs(pagePath(defaultLocale, page))} />
        <script dangerouslySetInnerHTML={{ __html: redirectScript(page ? `${page}/` : "", hash) }} />
        <meta httpEquiv="refresh" content={`0; url=${fallback}`} />
      </head>
      <body>
        <p>
          {localeCodes.map((code) => (
            <a key={code} href={pagePath(code, page) + hash} lang={locales[code].lang} style={{ marginRight: "1em" }}>
              {locales[code].languageName}
            </a>
          ))}
        </p>
      </body>
    </html>,
  );
}

export function allPages(assets: Assets): Page[] {
  missingOwnerFields.clear();
  const pages: Page[] = [];
  for (const locale of localeCodes) {
    for (const page of pageIds) {
      const path = pagePath(locale, page);
      pages.push({ path, file: `${path.slice(1)}index.html`, html: renderPage(locale, page, assets), status: 200 });
    }
  }
  // "/" — the default-language home, plus the language redirect for browsers.
  pages.push({ path: "/", file: "index.html", html: renderPage(defaultLocale, "", assets, true), status: 200 });

  const stubs: Record<string, [PageId, string]> = { ...legacyRoutes };
  for (const code of retiredLocales) if (!(code in locales)) stubs[code] = ["", ""];
  for (const [old, [page, hash]] of Object.entries(stubs)) {
    pages.push({ path: `/${old}/`, file: `${old}/index.html`, html: renderStub(page, hash), status: 200 });
  }

  const t = locales[defaultLocale];
  pages.push({
    path: "/404.html",
    file: "404.html",
    status: 404,
    html: html(
      <Document
        head={{ locale: defaultLocale, page: "404", title: `${t.common.notFound.title} – ${APP.name}`, description: t.common.notFound.body }}
        assets={assets}
      >
        <Layout locale={defaultLocale} page="">
          <NotFoundPage locale={defaultLocale} />
        </Layout>
      </Document>,
    ),
  });
  return pages;
}

/** Non-HTML files that depend on the list of languages and pages. */
export function extraFiles(): { file: string; content: string }[] {
  const urls = localeCodes
    .flatMap((locale) =>
      pageIds.map((page) => {
        const alternates = localeCodes
          .map((c) => `    <xhtml:link rel="alternate" hreflang="${locales[c].lang}" href="${abs(pagePath(c, page))}"/>`)
          .concat(
            `    <xhtml:link rel="alternate" hreflang="x-default" href="${page === "" ? `${SITE_URL}/` : abs(pagePath(defaultLocale, page))}"/>`,
          )
          .join("\n");
        return `  <url>\n    <loc>${abs(pagePath(locale, page))}</loc>\n    <lastmod>${LEGAL_UPDATED}</lastmod>\n${alternates}\n  </url>`;
      }),
    )
    .join("\n");
  const sitemap = `<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" xmlns:xhtml="http://www.w3.org/1999/xhtml">\n${urls}\n</urlset>\n`;
  const robots = `User-agent: *\nAllow: /\n\nSitemap: ${SITE_URL}/sitemap.xml\n`;
  const pagesList = pageIds
    .filter((p) => p !== "")
    .map((p) => `- [${locales[defaultLocale].common.pages[p as Exclude<PageId, "">]}](${abs(pagePath(defaultLocale, p))})`)
    .join("\n");
  const d = locales[defaultLocale];
  const llms = `# ${APP.name}\n\n> ${d.home.meta.description}\n\n${d.home.hero.title}\n\n## Pages\n\n- [Home](${abs(pagePath(defaultLocale, ""))})\n${pagesList}\n\n## Languages\n\n${localeCodes
    .map((c) => `- [${locales[c].languageName}](${abs(pagePath(c, ""))})`)
    .join("\n")}\n`;
  return [
    { file: "sitemap.xml", content: sitemap },
    { file: "robots.txt", content: robots },
    { file: "llms.txt", content: llms },
  ];
}

/** Owner facts still empty in src/config/owner.ts (valid after allPages has run). */
export function missingFields(): string[] {
  return [...missingOwnerFields];
}
