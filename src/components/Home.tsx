import { Fragment, type CSSProperties } from "react";
import { APP_STORE_URL } from "../config/site";
import { locales, type Locale } from "../i18n";
import type { Shot } from "../i18n/types";
import { phraseMeasure } from "../lib/phrase";
import { rich } from "../lib/rich";
import { StoreAction, pagePath } from "./Layout";

const css = (vars: Record<string, string | number>) => vars as CSSProperties;

/** The signature: the last line repeats beneath itself, flatter and fainter each time. */
function Echo({ line }: { line: string }) {
  return (
    <span className="echo" aria-hidden="true">
      {[0, 1, 2].map((i) => (
        <span key={i}>{line}</span>
      ))}
    </span>
  );
}

/** The app's "no more counting" headline: the echo that does not want to end. Unfolds with the scroll. */
function LongEcho({ line, copies = 8 }: { line: string; copies?: number }) {
  return (
    <span className="echo long" aria-hidden="true">
      {Array.from({ length: copies }, (_, i) => (
        <span key={i} style={css({ "--s": (0.62 * 0.8 ** i).toFixed(3), "--o": (0.82 ** (i + 1)).toFixed(3), "--i": i })}>
          {line}
        </span>
      ))}
    </span>
  );
}

/** Copy whose lines end where the sentences do. */
function Lines({ text }: { text: string }) {
  return (
    <>
      {text.split("\n").map((line, i) => (
        <span className="ln" key={i}>
          {line}{" "}
        </span>
      ))}
    </>
  );
}

/** A real screenshot of the app. Files live in public/shots as <file>-420.webp and <file>-840.webp. */
function Phone({ shot }: { shot: Shot }) {
  return (
    <img
      src={`/shots/${shot.file}-840.webp`}
      srcSet={`/shots/${shot.file}-420.webp 420w, /shots/${shot.file}-840.webp 840w`}
      sizes="(min-width: 56rem) 360px, 290px"
      width={420}
      height={913}
      alt={shot.alt}
      loading="lazy"
      decoding="async"
    />
  );
}

/** The photo that was sent, like a print left on the phone. */
function Print({ photo }: { photo: NonNullable<Shot["photo"]> }) {
  return (
    <img
      className="print"
      src={`/shots/${photo.file}.webp`}
      width={480}
      height={640}
      alt={photo.alt}
      loading="lazy"
      decoding="async"
    />
  );
}

export function Home({ locale }: { locale: Locale }) {
  const t = locales[locale];
  const h = t.home;
  const ctx = { locale, t };
  const first = h.hero.moments[0];
  // Everything the browser script needs. It never fetches anything.
  const data = {
    moments: h.hero.moments,
    blank: h.hero.blank,
    waiting: h.hero.waiting,
    reply: APP_STORE_URL ? h.hero.reply.live : h.hero.reply.soon,
    pause: h.hero.dock.pause,
    play: h.hero.dock.play,
  };
  return (
    <>
      <section className="hero" data-scene={first.scene} data-phase="songs">
        <canvas className="sky" aria-hidden="true" />
        <div className="wrap hero-grid">
          <h1>{h.hero.title}</h1>
          <div className="stage">
            <p className="phrase" style={css({ "--n": phraseMeasure(first.lead, first.last) })}>
              <span className="lead">{first.lead}</span> <span className="last">{first.last}</span>
              <Echo line={first.last} />
            </p>
            <div className="answer">
              <p className="waiting" aria-hidden="true">
                <i className="mark">
                  <b />
                  <b />
                  <b />
                </i>
                <span />
              </p>
              <p className="reading">{first.reading}</p>
              <ol className="songs" aria-label={h.hero.songsLabel}>
                {first.songs.map((s, i) => (
                  <li key={s.title} style={css({ "--i": i })}>
                    <b>{s.title}</b> <span>{s.artist}</span>
                  </li>
                ))}
              </ol>
            </div>
          </div>
          <div className="orb" aria-hidden="true" />
          <form className="dock">
            <label className="vh" htmlFor="moment">
              {h.hero.dock.label}
            </label>
            <input
              id="moment"
              type="text"
              maxLength={80}
              autoComplete="off"
              enterKeyHint="send"
              placeholder={h.hero.dock.placeholder}
            />
            <button type="button" className="surprise">
              {h.hero.dock.surprise}
            </button>
            <button type="submit" className="send" aria-label={h.hero.dock.send}>
              <svg viewBox="0 0 24 24" aria-hidden="true">
                <path d="M12 19V5M5.5 11.5 12 5l6.5 6.5" />
              </svg>
            </button>
          </form>
          <button type="button" className="pause" aria-label={h.hero.dock.pause}>
            <svg viewBox="0 0 24 24" aria-hidden="true">
              <path className="p1" d="M8 5v14M16 5v14" />
              <path className="p2" d="M8 5l11 7-11 7z" />
            </svg>
          </button>
          <p className="vh" role="status" />
        </div>
        <script
          type="application/json"
          id="echoes-data"
          dangerouslySetInnerHTML={{ __html: JSON.stringify(data).replace(/</g, "\\u003c") }}
        />
      </section>

      <section className="wall" id="feel">
        <h2 className="wrap rise">{h.wall.title}</h2>
        <ul>
          {h.wall.lines.map((line, i) => (
            <li key={line} style={css({ "--i": i })}>
              {line}
            </li>
          ))}
        </ul>
        <p className="wrap after rise">{h.wall.after}</p>
      </section>

      <section className="story" id="story" data-beat="0">
        <div className="wrap story-grid">
          <div className="beats">
            {h.story.map((beat, i) => (
              <article className="beat" key={beat.h} data-i={i}>
                <div className="beat-text">
                  <h2>{beat.h}</h2>
                  <p>
                    <Lines text={beat.p} />
                  </p>
                </div>
                <div className="phone in-beat">
                  <Phone shot={beat.shot} />
                  {beat.shot.photo && <Print photo={beat.shot.photo} />}
                </div>
              </article>
            ))}
          </div>
          <div className="pinned" aria-hidden="true">
            <div className="phone">
              {h.story.map((beat, i) => (
                <div className="screen" key={beat.h} data-i={i}>
                  <Phone shot={{ ...beat.shot, alt: "" }} />
                </div>
              ))}
              {h.story.map(
                ({ h: title, shot }, i) =>
                  shot.photo && (
                    <div className="print-at" key={title} data-i={i}>
                      <Print photo={{ ...shot.photo, alt: "" }} />
                    </div>
                  ),
              )}
            </div>
          </div>
        </div>
      </section>

      <section className="price" id="pricing" data-unfold="">
        <div className="wrap">
          <h2 className="phrase">
            <span className="last">{h.price.word}</span>
            <LongEcho line={h.price.word} copies={6} />
          </h2>
          <p className="rise">
            <Lines text={h.price.body} />
          </p>
        </div>
      </section>

      <section className="private" id="privacy">
        <div className="wrap">
          <h2 className="rise">{h.privacy.title}</h2>
          <div className="diary" data-write="">
            <figure>
              <figcaption>{h.privacy.yours}</figcaption>
              <p>
                {h.privacy.words.split(" ").map((word, i) => (
                  <Fragment key={i}>
                    <span>{word}</span>{" "}
                  </Fragment>
                ))}
              </p>
            </figure>
            <figure>
              <figcaption>{h.privacy.ours}</figcaption>
              <p className="nothing">
                <span>{h.privacy.nothing}</span>
              </p>
            </figure>
          </div>
          <ul className="facts">
            {h.privacy.facts.map((f) => (
              <li key={f.h}>
                <h3>{f.h}</h3>
                <p>
                  <Lines text={f.p} />
                </p>
              </li>
            ))}
          </ul>
          <p className="leaves">
            {h.privacy.leaves} <a href={pagePath(locale, "privacy")}>{h.privacy.link}</a>
          </p>
        </div>
      </section>

      <section className="calm" id="faq">
        <div className="wrap calm-grid">
          <h2 className="rise">{h.faq.title}</h2>
          <div className="faq">
            {h.faq.items.map((item) => (
              <details key={item.q} name="faq">
                <summary>{item.q}</summary>
                <p>{rich(item.a, ctx)}</p>
              </details>
            ))}
          </div>
        </div>
      </section>

      <section className="closing" data-scene="night" data-unfold="">
        <canvas className="sky" aria-hidden="true" />
        <div className="wrap">
          <p className="phrase" style={css({ "--n": h.closing.phrase.length })}>
            <span className="last">{h.closing.phrase}</span>
            <LongEcho line={h.closing.phrase} copies={4} />
          </p>
          <StoreAction t={t} />
          <p className="devices">{h.closing.body}</p>
        </div>
        <div className="orb" aria-hidden="true" />
      </section>
    </>
  );
}
