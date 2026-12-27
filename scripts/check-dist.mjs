// Checks the built site (run `npm run build` first):
// every internal link, image and alternate resolves to a file, hreflang sets are reciprocal,
// and no page loads anything from another origin.
import { existsSync, readFileSync, readdirSync, statSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";

const dist = fileURLToPath(new URL("../dist/", import.meta.url));
const origin = "https://echoesmusic.it";
const errors = [];

function walk(dir) {
  return readdirSync(dir).flatMap((name) => {
    const path = join(dir, name);
    return statSync(path).isDirectory() ? walk(path) : [path];
  });
}

function resolves(url) {
  const path = decodeURIComponent(url.split(/[?#]/)[0]);
  const file = join(dist, path);
  return path.endsWith("/") ? existsSync(join(file, "index.html")) : existsSync(file) && statSync(file).isFile();
}

const pages = walk(dist).filter((f) => f.endsWith(".html"));
const alternates = new Map();

for (const file of pages) {
  const html = readFileSync(file, "utf8");
  const name = "/" + file.slice(dist.length);

  for (const [, attr, url] of html.matchAll(/\s(href|src)="([^"]+)"/g)) {
    if (/^(mailto:|#|data:)/.test(url)) continue;
    if (url.startsWith(origin)) {
      if (!resolves(url.slice(origin.length) || "/")) errors.push(`${name}: ${attr} ${url} does not exist`);
    } else if (/^https?:/.test(url)) {
      continue; // plain outbound link, checked below for resource tags
    } else if (!resolves(url)) {
      errors.push(`${name}: ${attr} ${url} does not exist`);
    }
  }
  for (const [, urls] of html.matchAll(/\ssrcSet="([^"]+)"/gi)) {
    for (const part of urls.split(",")) {
      const url = part.trim().split(/\s+/)[0];
      if (!resolves(url)) errors.push(`${name}: srcset ${url} does not exist`);
    }
  }
  for (const [tag] of html.matchAll(/<(script|img|source|iframe)[^>]+(src|srcset)="https?:[^>]*>|<link[^>]+rel="(stylesheet|preload|preconnect|dns-prefetch)"[^>]+href="https?:[^>]*>/gi)) {
    errors.push(`${name}: loads a third-party resource: ${tag.slice(0, 120)}`);
  }

  const canonical = /<link rel="canonical" href="([^"]+)"/.exec(html)?.[1];
  const isRedirect = /http-equiv="refresh"/i.test(html);
  if (!canonical && !name.endsWith("404.html")) errors.push(`${name}: no canonical`);
  if (canonical && !isRedirect && name !== "/index.html") {
    const langs = [...html.matchAll(/<link rel="alternate" hrefLang="([^"]+)" href="([^"]+)"/gi)].map((m) => [m[1], m[2]]);
    if (langs.length < 2) errors.push(`${name}: no hreflang alternates`);
    alternates.set(canonical, new Map(langs));
    if (!/<html lang="[a-z-]+"/.test(html)) errors.push(`${name}: no lang attribute`);
    if (!/<title>[^<]{10,70}<\/title>/.test(html)) errors.push(`${name}: title missing or outside 10–70 characters`);
    const desc = /<meta name="description" content="([^"]*)"/.exec(html)?.[1] ?? "";
    if (desc.length < 50 || desc.length > 220) errors.push(`${name}: description is ${desc.length} characters`);
    if ((html.match(/<h1[ >]/g) ?? []).length !== 1) errors.push(`${name}: expected exactly one h1`);
  }
}

for (const [url, langs] of alternates) {
  for (const [lang, target] of langs) {
    if (lang === "x-default") continue;
    const back = alternates.get(target);
    if (!back) errors.push(`${url}: hreflang ${lang} points to ${target}, which is not a page`);
    else if (![...back.values()].includes(url)) errors.push(`${url}: ${target} does not link back`);
  }
}

const sitemap = readFileSync(join(dist, "sitemap.xml"), "utf8");
for (const [, loc] of sitemap.matchAll(/<loc>([^<]+)<\/loc>/g)) {
  if (!alternates.has(loc)) errors.push(`sitemap: ${loc} is not a canonical page`);
}
for (const url of alternates.keys()) if (!sitemap.includes(`<loc>${url}</loc>`)) errors.push(`sitemap: ${url} is missing`);

if (errors.length) {
  console.error(errors.join("\n"));
  console.error(`\n✗ ${errors.length} problem(s) in ${pages.length} HTML files`);
  process.exit(1);
}
console.log(`✓ ${pages.length} HTML files, ${alternates.size} indexable pages: links, hreflang, sitemap and third-party resources all clean`);
