/** Brings the home page to life. No dependencies, no requests, nothing stored: what a visitor types stays here. */
import type { Moment, SceneId } from "../i18n/types";
import { phraseMeasure } from "../lib/phrase";
import { Sky } from "./sky";

interface Data {
  moments: Moment[];
  blank: string;
  waiting: string[];
  reply: string;
  pause: string;
  play: string;
}

const still = matchMedia("(prefers-reduced-motion: reduce)").matches;
const $ = <T extends Element>(sel: string, root: ParentNode = document) => root.querySelector<T>(sel)!;
const $$ = <T extends Element>(sel: string, root: ParentNode = document) => Array.from(root.querySelectorAll<T>(sel));

/* ---------- Hero ---------- */

const data: Data = JSON.parse($("#echoes-data").textContent!);
const hero = $<HTMLElement>(".hero");
const header = $<HTMLElement>(".top");
const phrase = $<HTMLElement>(".phrase", hero);
const lead = $<HTMLElement>(".lead", phrase);
const last = $<HTMLElement>(".last", phrase);
const echoes = $$<HTMLElement>(".echo > span", phrase);
const waiting = $<HTMLElement>(".waiting > span", hero);
const reading = $<HTMLElement>(".reading", hero);
const songs = $<HTMLOListElement>(".songs", hero);
const form = $<HTMLFormElement>(".dock", hero);
const input = $<HTMLInputElement>("input", form);
const pauseButton = $<HTMLButtonElement>(".pause", hero);
const status = $<HTMLElement>("[role=status]", hero);
const sky = new Sky($<HTMLCanvasElement>(".sky", hero), $<HTMLElement>(".orb", hero), data.moments[0].scene, still);

const HOLD = 5200;
let index = 0;
/** Every new performance takes a ticket; an older one that wakes up and finds a newer ticket stops. */
let ticket = 0;
let auto = !still;
let onStage = true;

class Interrupted extends Error {}

function sleep(ms: number, mine: number) {
  return new Promise<void>((resolve, reject) =>
    setTimeout(() => (mine === ticket ? resolve() : reject(new Interrupted())), ms),
  );
}

function perform(play: (mine: number) => Promise<void>) {
  const mine = ++ticket;
  play(mine).catch((e) => {
    if (!(e instanceof Interrupted)) throw e;
  });
}

function setPhase(phase: "out" | "typing" | "draft" | "wait" | "songs" | "reply") {
  hero.dataset.phase = phase;
}

function setScene(scene: SceneId) {
  hero.dataset.scene = header.dataset.scene = scene;
}

function setPhrase(leadText: string, lastText: string, measure = phraseMeasure(leadText, lastText)) {
  phrase.style.setProperty("--n", String(measure));
  lead.textContent = leadText;
  last.textContent = lastText;
  for (const e of echoes) e.textContent = lastText;
}

/** Sets free text, finding out where its last rendered line begins: that line gets the echo. */
function setFreePhrase(text: string) {
  const size = Math.max(14, 10 + text.length * 0.22, ...text.split(/\s+/).map((w) => w.length + 1));
  setPhrase(text, "", size);
  const node = lead.firstChild;
  if (!node) return;
  const range = document.createRange();
  const starts = Array.from(text.matchAll(/\S+/g), (m) => m.index);
  const topOf = (i: number) => {
    range.setStart(node, i);
    range.setEnd(node, i + 1);
    return range.getBoundingClientRect().top;
  };
  let cut = starts[starts.length - 1] ?? 0;
  const bottom = topOf(cut);
  for (let i = starts.length - 2; i >= 0 && Math.abs(topOf(starts[i]) - bottom) < 4; i--) cut = starts[i];
  setPhrase(text.slice(0, cut).trimEnd(), text.slice(cut).trimEnd(), size);
}

/** Types into a line without moving what is already there: the rest is laid out, but not yet inked. */
async function type(el: HTMLElement, text: string, mine: number) {
  const unwritten = document.createElement("span");
  unwritten.className = "unwritten";
  const written = document.createTextNode("");
  const caret = document.createElement("i");
  caret.className = "caret";
  el.replaceChildren(written, caret, unwritten);
  for (let i = 1; i <= text.length; i++) {
    written.data = text.slice(0, i);
    unwritten.textContent = text.slice(i);
    if (text[i - 1] !== " ") sky.kick(0.1);
    await sleep(text[i - 1] === "," ? 190 : 26 + Math.random() * 34, mine);
  }
  el.textContent = text;
}

function setSongs(moment: Moment) {
  reading.textContent = moment.reading;
  songs.replaceChildren(
    ...moment.songs.map((s, i) => {
      const li = document.createElement("li");
      li.style.setProperty("--i", String(i));
      const title = document.createElement("b");
      const artist = document.createElement("span");
      title.textContent = s.title;
      artist.textContent = s.artist;
      li.append(title, " ", artist);
      return li;
    }),
  );
}

function setAuto(on: boolean) {
  auto = on;
  pauseButton.classList.toggle("paused", !on);
  pauseButton.setAttribute("aria-label", on ? data.pause : data.play);
}

/** Waits for the next moment, but only counts the time somebody can see the stage. */
async function hold(mine: number) {
  await sleep(HOLD, mine);
  while (!onStage || document.hidden) await sleep(400, mine);
  if (auto) next();
}

function next() {
  index = (index + 1) % data.moments.length;
  const moment = data.moments[index];
  perform(async (mine) => {
    if (still) {
      sky.go(moment.scene);
      setScene(moment.scene);
      setPhrase(moment.lead, moment.last);
      setSongs(moment);
      setPhase("songs");
      return;
    }
    setPhase("out");
    await sleep(320, mine);
    sky.go(moment.scene);
    await sleep(330, mine);
    setScene(moment.scene);
    setPhrase(moment.lead, moment.last);
    lead.style.opacity = last.style.opacity = "0";
    setPhase("typing");
    await sleep(260, mine);
    // Lay out both lines first, then ink them one after the other.
    lead.style.opacity = "";
    await type(lead, moment.lead, mine);
    last.style.opacity = "";
    await type(last, moment.last, mine);
    setSongs(moment);
    waiting.textContent = "";
    setPhase("wait");
    await sleep(1000, mine);
    setPhase("songs");
    sky.kick(0.8);
    await hold(mine);
  });
}

function draft() {
  setAuto(false);
  ticket++;
  lead.style.opacity = last.style.opacity = "";
  const text = input.value.replace(/\s+/g, " ").trimStart();
  phrase.classList.toggle("blank", !text.trim());
  setFreePhrase(text.trim() || data.blank);
  setPhase("draft");
}

input.addEventListener("focus", () => {
  // An answer already on the page stays there until the visitor writes something else.
  if (hero.dataset.phase !== "reply") draft();
});
input.addEventListener("input", () => {
  draft();
  if (!still) sky.kick(0.16);
});

form.addEventListener("submit", (e) => {
  e.preventDefault();
  const text = input.value.trim();
  if (!text) return input.focus();
  draft();
  input.value = "";
  // Each phrase has its own colour: the same words always give the same one, never the one on screen.
  const others = data.moments.map((m) => m.scene).filter((s) => s !== hero.dataset.scene);
  const scene = others[Array.from(text).reduce((n, c) => (n * 31 + c.codePointAt(0)!) >>> 0, 7) % others.length];
  perform(async (mine) => {
    setPhase("wait");
    if (!still) {
      for (const line of data.waiting) {
        waiting.textContent = line;
        sky.kick(0.5);
        await sleep(1500, mine);
      }
    }
    sky.go(scene);
    if (!still) await sleep(330, mine);
    setScene(scene);
    reading.textContent = status.textContent = data.reply;
    songs.replaceChildren();
    setPhase("reply");
    sky.kick(1);
  });
});

$<HTMLButtonElement>(".surprise", form).addEventListener("click", () => {
  input.value = "";
  phrase.classList.remove("blank");
  setAuto(!still);
  next();
});

pauseButton.addEventListener("click", () => {
  phrase.classList.remove("blank");
  setAuto(!auto);
  if (auto) next();
});

new IntersectionObserver(([e]) => (onStage = e.isIntersecting), { threshold: 0.3 }).observe(hero);
if (still) setAuto(false);
else perform(hold);

/* ---------- The rest of the page ---------- */

const closing = $<HTMLElement>(".closing");
new Sky($<HTMLCanvasElement>(".sky", closing), $<HTMLElement>(".orb", closing), "night", still);

// Headlines rise into place once.
const rise = new IntersectionObserver(
  (entries) =>
    entries.forEach((e) => {
      if (!e.isIntersecting) return;
      e.target.classList.add("in");
      rise.unobserve(e.target);
    }),
  { rootMargin: "0px 0px -12% 0px" },
);
$$(".rise").forEach((el) => rise.observe(el));

// The pinned phone shows the screen of the beat being read.
const story = $<HTMLElement>(".story");
const screens = $$<HTMLElement>(".screen", story);
const prints = $$<HTMLElement>(".print-at", story);
const beats = new IntersectionObserver(
  (entries) =>
    entries.forEach((e) => {
      if (!e.isIntersecting) return;
      const at = Number((e.target as HTMLElement).dataset.i);
      story.dataset.beat = String(at);
      screens.forEach((s, i) => (s.dataset.at = i < at ? "past" : i > at ? "ahead" : "now"));
      prints.forEach((p) => p.toggleAttribute("data-now", Number(p.dataset.i) === at));
    }),
  { rootMargin: "-50% 0px -50% 0px" },
);
screens.forEach((s, i) => (s.dataset.at = i ? "ahead" : "now"));
$$(".beat", story).forEach((el) => beats.observe(el));

// Scroll drives the wall and the long echoes. Nothing here moves on its own.
if (!still) {
  const wall = $<HTMLElement>(".wall ul");
  const rows = $$<HTMLElement>("li", wall);
  const unfold = $$<HTMLElement>("[data-unfold]");
  const diary = $<HTMLElement>("[data-write]");
  const written = $$<HTMLElement>("figure:first-child span", diary);
  let queued = false;
  const update = () => {
    queued = false;
    const vh = innerHeight;
    const box = wall.getBoundingClientRect();
    if (box.bottom > -vh && box.top < vh * 2) {
      const p = (vh / 2 - (box.top + box.height / 2)) / (vh / 2 + box.height / 2);
      rows.forEach((row, i) => {
        const room = row.scrollWidth - box.width;
        const travel = Math.max(box.width * 0.28, Math.abs(room) * 0.5);
        row.style.transform = `translate3d(${(i % 2 ? 1 : -1) * p * travel}px,0,0)`;
      });
    }
    for (const el of unfold) {
      const b = el.getBoundingClientRect();
      const p = (vh - b.top) / Math.min(vh, b.height);
      el.style.setProperty("--p", Math.max(0, Math.min(1, (p - 0.3) / 0.65)).toFixed(3));
    }
    // The words get written while they rise through the window. On our side the cursor just waits.
    const p = (vh * 0.8 - diary.getBoundingClientRect().top) / (vh * 0.42);
    const n = Math.max(0, Math.min(written.length, Math.ceil(p * written.length)));
    written.forEach((word, i) => {
      word.classList.toggle("in", i < n);
      word.classList.toggle("now", i === n - 1 && n < written.length);
    });
    diary.classList.toggle("done", n === written.length);
  };
  const queue = () => {
    if (!queued) requestAnimationFrame(update);
    queued = true;
  };
  addEventListener("scroll", queue, { passive: true });
  addEventListener("resize", queue);
  update();
}
