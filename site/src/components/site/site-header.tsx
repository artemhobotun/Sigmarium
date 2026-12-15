import { Button } from "@/components/ui/button";

import { GITHUB_URL, GithubMark, SigmaMark } from "./sigma-mark";
import { ThemeToggle } from "./theme-toggle";

const LINKS = [
  { href: "#demo", label: "Try it" },
  { href: "#features", label: "Features" },
  { href: "#how", label: "How it works" },
  { href: "#install", label: "Install" },
];

export function SiteHeader() {
  return (
    <header className="fixed inset-x-0 top-0 z-50 border-b border-hairline bg-background/70 backdrop-blur-xl">
      <div className="mx-auto flex h-14 max-w-6xl items-center justify-between gap-4 px-5">
        <a href="#top" className="flex items-center gap-2 font-semibold tracking-tight">
          <SigmaMark className="size-5 text-primary" />
          Sigmārium
        </a>
        <nav aria-label="Sections" className="hidden items-center gap-7 md:flex">
          {LINKS.map((link) => (
            <a
              key={link.href}
              href={link.href}
              className="text-sm text-muted-foreground transition-colors hover:text-foreground"
            >
              {link.label}
            </a>
          ))}
        </nav>
        <div className="flex items-center gap-2">
          <ThemeToggle />
          <Button asChild variant="glass" size="default">
            <a href={GITHUB_URL} target="_blank" rel="noreferrer">
              <GithubMark />
              GitHub
            </a>
          </Button>
        </div>
      </div>
    </header>
  );
}
