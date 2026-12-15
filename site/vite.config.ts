import { defineConfig } from "@lovable.dev/vite-tanstack-config";

// Static build for GitHub Pages: `npm run build:pages` prerenders "/" into ../docs.
// SITE_BASE is the URL prefix (/Sigmarium/ on GitHub Pages, / for local preview).
export default defineConfig({
  tanstackStart: {
    server: { entry: "server" },
    prerender: { enabled: true, crawlLinks: false },
    pages: [{ path: "/" }],
  },
  vite: {
    base: process.env.SITE_BASE || "/",
    build: { assetsDir: "static" },
  },
});
