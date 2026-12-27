/**
 * The living shape of the page: one flat disc that beats, changes form with every moment, and has an echo.
 * The echo is literal: each copy beneath is flatter, fainter and a little late.
 */
import type { SceneId } from "../i18n/types";

interface Shape {
  /** Size, relative to the space the layout gives it. */
  size: number;
  /** Radius of the hole, 0–1. */
  hole: number;
  /** Amplitude of the 2-, 3-, 5- and 12-lobe deformations. */
  a2: number;
  a3: number;
  a5: number;
  a12: number;
  /** Turns per second. */
  spin: number;
  /** Strength of the rings that spread outwards. */
  rings: number;
  /** How hard it beats, and how fast. */
  punch: number;
  bpm: number;
}

interface Scene {
  ground: string;
  disc: string;
  shape: Shape;
}

/** `ground` must match --ground of the same scene in site.css. */
const scenes: Record<SceneId, Scene> = {
  night: {
    ground: "#141a33",
    disc: "#ff7a55",
    shape: { size: 1, hole: 0, a2: 0.006, a3: 0.006, a5: 0.005, a12: 0, spin: 0.03, rings: 0, punch: 0.05, bpm: 104 },
  },
  free: {
    ground: "#ffc53d",
    disc: "#e5391f",
    shape: { size: 1.02, hole: 0, a2: 0, a3: 0, a5: 0.01, a12: 0.13, spin: 0.09, rings: 0, punch: 0.11, bpm: 138 },
  },
  rain: {
    ground: "#c3cfdf",
    disc: "#2f4f94",
    shape: { size: 0.62, hole: 0, a2: 0.01, a3: 0.006, a5: 0, a12: 0, spin: 0.02, rings: 1, punch: 0.05, bpm: 58 },
  },
  summer: {
    ground: "#f0603a",
    disc: "#ffd08a",
    shape: { size: 1.16, hole: 0, a2: 0.014, a3: 0.014, a5: 0.012, a12: 0, spin: 0.02, rings: 0, punch: 0.035, bpm: 76 },
  },
  slow: {
    ground: "#0f3b36",
    disc: "#f3b5c4",
    shape: { size: 1.05, hole: 0.6, a2: 0.05, a3: 0.06, a5: 0, a12: 0, spin: 0.05, rings: 0, punch: 0.04, bpm: 66 },
  },
};

const ECHOES = [
  { s: 0.62, o: 0.6 },
  { s: 0.38, o: 0.34 },
  { s: 0.23, o: 0.19 },
];
const TAU = Math.PI * 2;
const STEPS = 144;
const mix = (a: number, b: number, k: number) => a + (b - a) * k;
const parse = (hex: string) => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16));

export class Sky {
  private ctx: CanvasRenderingContext2D;
  private w = 0;
  private h = 0;
  private box = { x: 0, y: 0, r: 0 };
  private ground: string;
  private wipe: { color: string; start: number } | null = null;
  private target: Scene;
  private shape: Shape;
  private color: number[];
  private kickValue = 0;
  private pointer = { x: 0, y: 0, tx: 0, ty: 0 };
  private phase = 0;
  private angle = 0;
  private last = 0;
  private frame = 0;
  private visible = false;

  constructor(
    private canvas: HTMLCanvasElement,
    private slot: HTMLElement,
    scene: SceneId,
    private still: boolean,
  ) {
    this.ctx = canvas.getContext("2d")!;
    this.target = scenes[scene];
    this.ground = this.target.ground;
    this.shape = { ...this.target.shape };
    this.color = parse(this.target.disc);
    // The disc is born small and swells to size.
    if (!still) this.shape.size = 0;

    new ResizeObserver(() => this.measure()).observe(canvas);
    new ResizeObserver(() => this.measure()).observe(slot);
    new IntersectionObserver(([e]) => {
      this.visible = e.isIntersecting;
      this.wake();
    }).observe(canvas);
    document.addEventListener("visibilitychange", () => this.wake());
    if (!still) {
      canvas.parentElement!.addEventListener("pointermove", (e) => {
        this.pointer.tx = (e.clientX / innerWidth - 0.5) * 2;
        this.pointer.ty = (e.clientY / innerHeight - 0.5) * 2;
      });
    }
  }

  /** A small push: a letter typed, a song that lands. */
  kick(force = 0.2) {
    this.kickValue = Math.min(1, this.kickValue + force);
  }

  /** The disc floods the page with the next colour, then comes back in its new form. */
  go(id: SceneId) {
    const next = scenes[id];
    if (next === this.target) return this.kick(0.6);
    this.target = next;
    if (this.still) {
      this.ground = next.ground;
      this.shape = { ...next.shape };
      this.color = parse(next.disc);
      this.draw();
      return;
    }
    if (this.wipe) this.ground = this.wipe.color;
    this.wipe = { color: next.ground, start: performance.now() };
    this.shape.size = 0;
    this.color = parse(next.disc);
  }

  private measure() {
    const c = this.canvas.getBoundingClientRect();
    const s = this.slot.getBoundingClientRect();
    const dpr = Math.min(2, devicePixelRatio || 1);
    this.w = c.width;
    this.h = c.height;
    this.canvas.width = Math.round(c.width * dpr);
    this.canvas.height = Math.round(c.height * dpr);
    this.ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    this.box = { x: s.left - c.left + s.width / 2, y: s.top - c.top + s.height / 2, r: s.width / 2 };
    this.draw();
  }

  private wake() {
    const on = this.visible && !document.hidden && !this.still;
    cancelAnimationFrame(this.frame);
    if (!on) return;
    this.last = performance.now();
    const loop = (now: number) => {
      this.step(now);
      this.draw();
      this.frame = requestAnimationFrame(loop);
    };
    this.frame = requestAnimationFrame(loop);
  }

  private step(now: number) {
    const dt = Math.min(0.05, (now - this.last) / 1000);
    this.last = now;
    const ease = 1 - Math.exp(-dt * 5);
    const to = this.target.shape;
    for (const key of Object.keys(to) as (keyof Shape)[]) this.shape[key] = mix(this.shape[key], to[key], ease);
    this.phase += (dt * this.shape.bpm) / 60;
    this.angle += dt * this.shape.spin * TAU;
    this.kickValue *= Math.exp(-dt * 6);
    this.pointer.x = mix(this.pointer.x, this.pointer.tx, ease * 0.6);
    this.pointer.y = mix(this.pointer.y, this.pointer.ty, ease * 0.6);
    if (this.wipe && now - this.wipe.start > 900) {
      this.ground = this.wipe.color;
      this.wipe = null;
    }
  }

  /** The beat, `late` beats ago: a hard hit on the one, a softer one in between. */
  private beat(late: number) {
    const p = this.phase - late;
    const hit = (x: number) => Math.exp(-(((x % 1) + 1) % 1) * 5);
    return hit(p) * (Math.floor(p) % 2 === 0 ? 1 : 0.7) + hit(p + 0.5) * 0.25;
  }

  private outline(x: number, y: number, r: number, squash: number, late: number, reverse = false) {
    const { a2, a3, a5, a12, punch } = this.shape;
    const angle = this.angle - late * 0.12;
    const p = (this.phase - late) * 0.7;
    const b = this.beat(late);
    const push = 1 + b * punch + this.kickValue * 0.12;
    const wild = 1 + b * 0.8 + this.kickValue * 2;
    for (let i = 0; i <= STEPS; i++) {
      const th = ((reverse ? -i : i) / STEPS) * TAU;
      const d =
        a2 * Math.sin(2 * (th + angle) + p) +
        a3 * Math.sin(3 * (th - angle) - p * 1.3) +
        a5 * Math.sin(5 * (th + angle) + p * 1.7);
      const k = r * push * (1 + d * wild + a12 * (1 + b * 0.5) * Math.sin(12 * (th + angle)));
      const px = x + Math.cos(th) * k;
      const py = y + Math.sin(th) * k * squash;
      if (i === 0) this.ctx.moveTo(px, py);
      else this.ctx.lineTo(px, py);
    }
    this.ctx.closePath();
  }

  private draw() {
    const { ctx, w, h, box, shape } = this;
    if (!w || !h) return;
    ctx.globalAlpha = 1;
    ctx.fillStyle = this.ground;
    ctx.fillRect(0, 0, w, h);
    if (this.wipe) {
      const k = Math.min(1, (performance.now() - this.wipe.start) / 850);
      const eased = k < 0.5 ? 4 * k ** 3 : 1 - (-2 * k + 2) ** 3 / 2;
      ctx.fillStyle = this.wipe.color;
      ctx.beginPath();
      ctx.arc(box.x, box.y, mix(box.r * 0.9, Math.hypot(w, h) * 1.05, eased), 0, TAU);
      ctx.fill();
      if (k < 0.55) return;
    }

    const r = box.r * shape.size;
    if (r < 1) return;
    const x = box.x + this.pointer.x * box.r * 0.08;
    const y = box.y + this.pointer.y * box.r * 0.08;
    const color = `rgb(${this.color.join(" ")})`;
    ctx.fillStyle = color;
    ctx.strokeStyle = color;

    if (shape.rings > 0.02) {
      ctx.lineWidth = Math.max(1.5, r * 0.025);
      for (let i = 0; i < 4; i++) {
        const k = (((this.phase / 4 + i / 4) % 1) + 1) % 1;
        ctx.globalAlpha = shape.rings * (1 - k) ** 1.5 * 0.7;
        ctx.beginPath();
        ctx.arc(x, y, r * (1 + k * 1.6), 0, TAU);
        ctx.stroke();
      }
    }

    // Echoes first, so the disc stays whole on top of them.
    let top = y + r * 1.04;
    const copies = ECHOES.map(({ s, o }, i) => {
      const cy = top + r * s;
      top = cy + r * s * 1.04;
      return { cy, s, o, late: (i + 1) * 0.18, dx: -this.pointer.x * box.r * 0.05 * (i + 1) };
    });
    for (const c of copies.reverse()) {
      ctx.globalAlpha = c.o;
      this.body(x + c.dx, c.cy, r, c.s, c.late);
    }
    ctx.globalAlpha = 1;
    this.body(x, y, r, 1, 0);
  }

  private body(x: number, y: number, r: number, squash: number, late: number) {
    this.ctx.beginPath();
    this.outline(x, y, r, squash, late);
    if (this.shape.hole > 0.01) this.outline(x, y, r * this.shape.hole, squash, late, true);
    this.ctx.fill();
  }
}
