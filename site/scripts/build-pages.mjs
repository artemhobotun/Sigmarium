// Build the site for GitHub Pages: prerender "/" under /Sigmarium/ and copy it into ../docs.
// Files that live only in docs/ (images, llms.txt, sitemap.xml, README.ru.md) are kept.
import { execFileSync } from "node:child_process";
import { cpSync, rmSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { dirname, join } from "node:path";

const site = dirname(dirname(fileURLToPath(import.meta.url)));
const docs = join(site, "..", "docs");
const out = join(site, ".output", "public");

rmSync(join(site, ".output"), { recursive: true, force: true });
execFileSync("npx", ["vite", "build"], {
  cwd: site,
  stdio: "inherit",
  env: { ...process.env, SITE_BASE: "/Sigmarium/" },
});
rmSync(join(docs, "static"), { recursive: true, force: true });
for (const file of ["index.html", "robots.txt"]) cpSync(join(out, file), join(docs, file));
cpSync(join(out, "static"), join(docs, "static"), { recursive: true });
console.log("GitHub Pages site written to docs/");
