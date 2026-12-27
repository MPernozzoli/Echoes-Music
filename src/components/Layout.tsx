import type { ReactNode } from "react";
import { APP_STORE_URL } from "../config/site";
import { locales, localeCodes, type Locale } from "../i18n";
import type { Dictionary } from "../i18n/types";

export type PageId = "" | "support" | "privacy" | "terms" | "cookies" | "legal" | "acknowledgements";

export const pageIds: PageId[] = ["", "support", "privacy", "terms", "cookies", "legal", "acknowledgements"];

export function pagePath(locale: string, page: PageId): string {
  return page ? `/${locale}/${page}/` : `/${locale}/`;
}

/** "Coming soon" until APP_STORE_URL is filled in; then the download button. */
export function StoreAction({ t }: { t: Dictionary }) {
  return APP_STORE_URL ? (
    <a className="cta" href={APP_STORE_URL} rel="noopener">
      {t.common.download}
    </a>
  ) : (
    <p className="soon">{t.common.comingSoon}</p>
  );
}

function LanguageSwitcher({ locale, page }: { locale: Locale; page: PageId }) {
  const t = locales[locale];
  return (
    <nav className="langs" aria-label={t.common.languageLabel}>
      {localeCodes.map((code) =>
        code === locale ? (
          <span key={code} lang={locales[code].lang} aria-current="true" title={locales[code].languageName}>
            {code}
          </span>
        ) : (
          <a
            key={code}
            href={pagePath(code, page)}
            lang={locales[code].lang}
            hrefLang={locales[code].lang}
            data-lang={code}
            title={locales[code].languageName}
            aria-label={locales[code].languageName}
          >
            {code}
          </a>
        ),
      )}
    </nav>
  );
}

export function Layout({ locale, page, children }: { locale: Locale; page: PageId; children: ReactNode }) {
  const t = locales[locale];
  const home = pagePath(locale, "");
  const footerPages: PageId[] = ["support", "privacy", "terms", "cookies", "legal", "acknowledgements"];
  return (
    <>
      <a className="skip" href="#content">
        {t.common.skipToContent}
      </a>
      <header className="wrap top">
        <a className="wordmark" href={home} aria-label={t.common.pages.home}>
          Echoes
        </a>
        <nav aria-label={t.common.pages.home}>
          <ul>
            <li><a href={`${home}#feel`}>{t.common.nav.feel}</a></li>
            <li><a href={`${home}#privacy`}>{t.common.nav.privacy}</a></li>
            <li><a href={`${home}#pricing`}>{t.common.nav.pricing}</a></li>
            <li><a href={`${home}#faq`}>{t.common.nav.faq}</a></li>
          </ul>
        </nav>
        <StoreAction t={t} />
        <LanguageSwitcher locale={locale} page={page} />
      </header>
      <main id="content">{children}</main>
      <footer className="foot">
        <div className="wrap">
          <div className="row">
            <a className="wordmark" href={home}>
              Echoes
            </a>
            <nav aria-label={t.common.footer.legalHeading}>
              <ul>
                {footerPages.map((id) => (
                  <li key={id}>
                    <a href={pagePath(locale, id)}>{t.common.pages[id as Exclude<PageId, "">]}</a>
                  </li>
                ))}
              </ul>
            </nav>
          </div>
          <p className="small">{t.common.footer.tagline}</p>
          <p className="small">{t.common.footer.trademark}</p>
        </div>
      </footer>
    </>
  );
}
