import { locales, type Locale } from "../i18n";
import type { Shot } from "../i18n/types";
import { rich } from "../lib/rich";
import { StoreAction, pagePath } from "./Layout";

/** The signature: the last line repeats beneath itself, flatter and fainter each time. */
export function Echo({ line }: { line: string }) {
  return (
    <span className="echo" aria-hidden="true">
      <span>{line}</span>
      <span>{line}</span>
      <span>{line}</span>
    </span>
  );
}

/** A real screenshot of the app. Files live in public/shots as <file>-420.webp and <file>-840.webp. */
function Screenshot({ shot, eager }: { shot: Shot; eager?: boolean }) {
  const set = (f: string) => `/shots/${f}-420.webp 420w, /shots/${f}-840.webp 840w`;
  const sizes = "(min-width: 56rem) 296px, 272px";
  return (
    <figure className="shot">
      <picture>
        {shot.dark && <source media="(prefers-color-scheme: dark)" srcSet={set(shot.dark)} sizes={sizes} />}
        <img
          src={`/shots/${shot.file}-840.webp`}
          srcSet={set(shot.file)}
          sizes={sizes}
          width={420}
          height={913}
          alt={shot.alt}
          loading={eager ? "eager" : "lazy"}
          decoding="async"
        />
      </picture>
      <figcaption>{shot.caption}</figcaption>
    </figure>
  );
}

export function Home({ locale }: { locale: Locale }) {
  const t = locales[locale];
  const h = t.home;
  const ctx = { locale, t };
  const [firstShot, ...moreShots] = h.screens.shots;
  return (
    <>
      <section className="wrap hero">
        <div className="hero-main">
          <h1>{h.hero.name}</h1>
          <p className="lede">{h.hero.lede}</p>
          <div className="hero-store">
            <StoreAction t={t} />
          </div>
          <p className="phrase">
            {h.hero.phrase.lead} <span className="last">{h.hero.phrase.last}</span>
            <Echo line={h.hero.phrase.last} />
          </p>
          <p className="reading">{h.hero.reading}</p>
          <ol className="songs" aria-label={h.hero.songsLabel}>
            {h.hero.songs.map((s, i) => (
              <li key={s.title} style={{ ["--i" as string]: i + 1 }}>
                {s.title} <span>{s.artist}</span>
              </li>
            ))}
          </ol>
          <p className="note" style={{ ["--i" as string]: h.hero.songs.length + 2 }}>
            {h.hero.note}
          </p>
        </div>
        {firstShot && <Screenshot shot={firstShot} eager />}
      </section>

      <section className="wrap section" id="feel">
        <h2>{h.feel.title}</h2>
        <div className="feel">
          {h.feel.items.map((item) => (
            <div key={item.h}>
              <h3>{item.h}</h3>
              <p>{item.p}</p>
            </div>
          ))}
        </div>
      </section>

      <section className="wrap section" id="examples">
        <h2>{h.examples.title}</h2>
        <p>{h.examples.intro}</p>
        <ul className="examples">
          {h.examples.items.map((item) => (
            <li key={item.prompt}>
              <p className="prompt">{item.prompt}</p>
              <p className="result">{item.result}</p>
            </li>
          ))}
        </ul>
      </section>

      {moreShots.length > 0 && (
        <section className="wrap section" id="screens">
          <h2>{h.screens.title}</h2>
          <div className="shots">
            {moreShots.map((shot) => (
              <Screenshot shot={shot} key={shot.file} />
            ))}
          </div>
        </section>
      )}

      <section className="band" id="privacy">
        <div className="wrap">
          <h2>{h.privacy.title}</h2>
          <dl className="facts">
            {h.privacy.items.map((item) => (
              <div key={item.h}>
                <dt>{item.h}</dt>
                <dd>{item.p}</dd>
              </div>
            ))}
          </dl>
          <a className="more" href={pagePath(locale, "privacy")}>
            {h.privacy.link}
          </a>
        </div>
      </section>

      <section className="wrap section pricing" id="pricing">
        <h2>{h.pricing.title}</h2>
        <div className="cols">
          {h.pricing.body.map((p) => (
            <p key={p}>{p}</p>
          ))}
        </div>
      </section>

      <section className="wrap section" id="requirements">
        <h2>{h.requirements.title}</h2>
        <ul className="needs">
          {h.requirements.items.map((item) => (
            <li key={item}>{item}</li>
          ))}
        </ul>
      </section>

      <section className="wrap section" id="faq">
        <h2>{h.faq.title}</h2>
        <div className="faq">
          {h.faq.items.map((item) => (
            <details key={item.q}>
              <summary>{item.q}</summary>
              <div>
                <p>{rich(item.a, ctx)}</p>
              </div>
            </details>
          ))}
        </div>
      </section>

      <section className="wrap closing">
        <p className="phrase">
          <span className="last">{h.closing.phrase}</span>
          <Echo line={h.closing.phrase} />
        </p>
        <p>{h.closing.body}</p>
        <StoreAction t={t} />
      </section>
    </>
  );
}
