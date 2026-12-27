import type { ReactNode } from "react";
import { OWNER, OPTIONAL_OWNER_FIELDS } from "../config/owner";
import type { Block, Dictionary, Rich } from "../i18n/types";

type OwnerKey = keyof typeof OWNER;

/** Owner fields found empty while rendering. Reported by the dev server and the build. */
export const missingOwnerFields = new Set<string>();

function ownerValue(key: string, locale: string): string {
  const raw = (OWNER as Record<string, unknown>)[key as OwnerKey];
  if (typeof raw === "string") return raw.trim();
  if (raw && typeof raw === "object") return String((raw as Record<string, string>)[locale] ?? "").trim();
  return "";
}

const TOKEN = /\{owner\.(\w+)(?:\?([^}]*))?\}|\*\*([^*]+)\*\*|\[([^\]]+)\]\(([^)]+)\)/g;

interface Ctx {
  locale: string;
  t: Dictionary;
}

/** True when the block is only an optional owner token whose value is empty: the block is dropped. */
export function isEmptyOptional(text: Rich, locale: string): boolean {
  const m = /^\{owner\.(\w+)\?[^}]*\}$/.exec(text.trim());
  return !!m && ownerValue(m[1], locale) === "";
}

export function rich(text: Rich, ctx: Ctx): ReactNode[] {
  const out: ReactNode[] = [];
  let last = 0;
  let i = 0;
  for (const m of text.matchAll(TOKEN)) {
    if (m.index > last) out.push(text.slice(last, m.index));
    last = m.index + m[0].length;
    const key = `r${i++}`;
    if (m[1]) {
      const value = ownerValue(m[1], ctx.locale);
      const prefix = m[2] ?? "";
      if (!value) {
        if (!(OPTIONAL_OWNER_FIELDS as readonly string[]).includes(m[1])) {
          missingOwnerFields.add(m[1]);
          out.push(
            <mark className="missing" key={key}>
              {ctx.t.common.missing.replace("{field}", m[1])}
            </mark>,
          );
        }
      } else if (/email$|^pec$/i.test(m[1])) {
        out.push(prefix, <a href={`mailto:${value}`} key={key}>{value}</a>);
      } else {
        out.push(prefix + value);
      }
    } else if (m[3]) {
      out.push(<strong key={key}>{m[3]}</strong>);
    } else {
      const href = m[5].startsWith("~/") ? `/${ctx.locale}/${m[5].slice(2)}` : m[5];
      const external = /^https?:/.test(href);
      out.push(
        <a href={href} key={key} {...(external ? { rel: "noopener" } : {})}>
          {m[4]}
        </a>,
      );
    }
  }
  if (last < text.length) out.push(text.slice(last));
  return out;
}

export function Blocks({ blocks, ctx }: { blocks: Block[]; ctx: Ctx }) {
  return (
    <>
      {blocks.map((b, i) =>
        Array.isArray(b) ? (
          <ul key={i}>
            {b.map((item, j) => (
              <li key={j}>{rich(item, ctx)}</li>
            ))}
          </ul>
        ) : isEmptyOptional(b, ctx.locale) ? null : (
          <p key={i}>{rich(b, ctx)}</p>
        ),
      )}
    </>
  );
}
