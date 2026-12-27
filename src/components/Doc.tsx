import { LEGAL_UPDATED } from "../config/site";
import { locales, type Locale } from "../i18n";
import type { LegalDoc } from "../i18n/types";
import { Blocks } from "../lib/rich";

function formatDate(iso: string, lang: string): string {
  return new Intl.DateTimeFormat(lang, { day: "numeric", month: "long", year: "numeric", timeZone: "UTC" }).format(
    new Date(`${iso}T00:00:00Z`),
  );
}

export function LegalPage({ locale, doc }: { locale: Locale; doc: LegalDoc }) {
  const t = locales[locale];
  const ctx = { locale, t };
  return (
    <article className="wrap doc">
      <h1>{doc.title}</h1>
      <p className="updated">
        {t.common.updated}: <time dateTime={LEGAL_UPDATED}>{formatDate(LEGAL_UPDATED, t.lang)}</time>
      </p>
      <div className="intro">
        <Blocks blocks={doc.intro} ctx={ctx} />
      </div>
      {doc.sections.map((s) => (
        <section key={s.h}>
          <h2>{s.h}</h2>
          <Blocks blocks={s.body} ctx={ctx} />
        </section>
      ))}
    </article>
  );
}

export function SupportPage({ locale }: { locale: Locale }) {
  const t = locales[locale];
  const s = t.support;
  const ctx = { locale, t };
  return (
    <article className="wrap doc">
      <h1>{s.title}</h1>
      <div className="intro">
        <Blocks blocks={s.intro} ctx={ctx} />
      </div>
      <section>
        <h2>{s.contactHeading}</h2>
        <Blocks blocks={s.contact} ctx={ctx} />
      </section>
      <section>
        <h2>{s.topicsHeading}</h2>
        {s.topics.map((topic) => (
          <div key={topic.q}>
            <h3>{topic.q}</h3>
            <Blocks blocks={topic.a} ctx={ctx} />
          </div>
        ))}
      </section>
    </article>
  );
}

export function NotFoundPage({ locale }: { locale: Locale }) {
  const t = locales[locale];
  return (
    <article className="wrap doc">
      <h1>{t.common.notFound.title}</h1>
      <div className="intro">
        <p>{t.common.notFound.body}</p>
        <p>
          <a href={`/${locale}/`}>{t.common.notFound.back}</a>
        </p>
      </div>
    </article>
  );
}
