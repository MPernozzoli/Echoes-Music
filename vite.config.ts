import { mkdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { pathToFileURL } from "node:url";
import { build as viteBuild, defineConfig, type Plugin } from "vite";

const STYLES = "src/styles/site.css";
const HOME_JS = "src/client/home.ts";
const RENDER = "src/render.tsx";

type RenderModule = typeof import("./src/render");

function warnMissing(fields: string[]) {
  if (fields.length === 0) return;
  console.warn(
    `\n\x1b[33m⚠ Owner facts still empty in src/config/owner.ts: ${fields.join(", ")}.\n` +
      `  The legal pages show a highlighted "to be completed" marker in their place.\x1b[0m\n`,
  );
}

/**
 * The whole site is static HTML rendered from src/render.tsx.
 * - dev: every page request is rendered on the fly, so edits show on reload.
 * - build: after the stylesheet is bundled, every page is written to dist/ as a file.
 */
function staticSite(): Plugin {
  let root = process.cwd();
  let outDir = "dist";
  let isBuild = false;
  let isNested = false;

  return {
    name: "echoes-static-site",

    configResolved(config) {
      root = config.root;
      outDir = resolve(config.root, config.build.outDir);
      isBuild = config.command === "build";
      isNested = Boolean(config.build.ssr);
    },

    configureServer(server) {
      let warned = "";
      server.middlewares.use(async (req, res, next) => {
        const url = (req.url ?? "/").split(/[?#]/)[0];
        const isAsset = /\.[a-z0-9]+$/i.test(url) && !url.endsWith(".html");
        if (req.method !== "GET" || isAsset || url.startsWith("/@") || url.startsWith("/src/") || url.startsWith("/node_modules/")) {
          return next();
        }
        try {
          const mod = (await server.ssrLoadModule(`/${RENDER}`)) as RenderModule;
          const pages = mod.allPages({ css: [`/${STYLES}`], homeJs: `/${HOME_JS}` });
          const missing = mod.missingFields();
          if (missing.join() !== warned) {
            warned = missing.join();
            warnMissing(missing);
          }
          const wanted = url.endsWith("/") || url.endsWith(".html") ? url : `${url}/`;
          const page = pages.find((p) => p.path === wanted) ?? pages.find((p) => p.status === 404)!;
          if (page.path !== url && page.status !== 404) {
            res.statusCode = 301;
            res.setHeader("Location", page.path);
            return res.end();
          }
          res.statusCode = page.status;
          res.setHeader("Content-Type", "text/html; charset=utf-8");
          res.end(await server.transformIndexHtml(url, page.html));
        } catch (error) {
          server.ssrFixStacktrace(error as Error);
          next(error);
        }
      });
      for (const extra of ["sitemap.xml", "robots.txt", "llms.txt"]) {
        server.middlewares.use(`/${extra}`, async (_req, res) => {
          const mod = (await server.ssrLoadModule(`/${RENDER}`)) as RenderModule;
          res.setHeader("Content-Type", extra.endsWith(".xml") ? "application/xml" : "text/plain; charset=utf-8");
          res.end(mod.extraFiles().find((f) => f.file === extra)!.content);
        });
      }
      // The pages are rendered on the server, so the browser has no module to hot-swap: reload it.
      server.watcher.on("change", (file) => {
        if (file.includes("/src/") && !file.endsWith(".css")) server.ws.send({ type: "full-reload" });
      });
    },

    async closeBundle() {
      if (!isBuild || isNested) return;
      const tmp = resolve(root, "node_modules/.echoes-render");
      await viteBuild({
        configFile: false,
        root,
        logLevel: "warn",
        publicDir: false,
        build: { ssr: RENDER, outDir: tmp, emptyOutDir: true },
      });
      const mod = (await import(`${pathToFileURL(join(tmp, "render.js")).href}?t=${Date.now()}`)) as RenderModule;

      const manifestPath = join(outDir, ".vite/manifest.json");
      const manifest = JSON.parse(readFileSync(manifestPath, "utf8")) as Record<string, { file: string }>;
      const css = [`/${manifest[STYLES].file}`];

      const pages = mod.allPages({ css, homeJs: `/${manifest[HOME_JS].file}` });
      for (const page of pages) {
        const file = join(outDir, page.file);
        mkdirSync(dirname(file), { recursive: true });
        writeFileSync(file, page.html);
      }
      for (const extra of mod.extraFiles()) writeFileSync(join(outDir, extra.file), extra.content);

      rmSync(join(outDir, ".vite"), { recursive: true, force: true });
      rmSync(tmp, { recursive: true, force: true });
      console.log(`\n✓ ${pages.length} pages written to ${outDir}`);
      warnMissing(mod.missingFields());
    },
  };
}

export default defineConfig({
  appType: "mpa",
  plugins: [staticSite()],
  server: { port: 8080 },
  preview: { port: 8080 },
  build: {
    manifest: true,
    rollupOptions: { input: [STYLES, HOME_JS] },
  },
});
