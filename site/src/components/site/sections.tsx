import { ArrowUpRight, Check, Copy, KeyRound, MousePointerClick, ShieldCheck } from "lucide-react";
import { useRef, useState } from "react";

import { Button } from "@/components/ui/button";

import { Reveal, SectionHeading } from "./reveal";
import { GITHUB_URL, SigmaMark } from "./sigma-mark";

const STEPS = [
  {
    icon: <KeyRound className="size-5" />,
    title: "Sign in to your AI tools",
    text: "Claude, Codex and Antigravity — the accounts you already use.",
  },
  {
    icon: <SigmaMark className="size-5" />,
    title: "Sigmārium reads quotas through CodexBar",
    text: "Everything is read locally, on your Mac.",
  },
  {
    icon: <MousePointerClick className="size-5" />,
    title: "Glance at the menu bar",
    text: "Limits, reset timers and API costs in one panel.",
  },
];

export function HowItWorks() {
  return (
    <section id="how" className="px-5 py-20 sm:py-28">
      <div className="mx-auto max-w-6xl">
        <SectionHeading eyebrow="How it works" title="Three steps. Then just glance." />
        <Reveal className="relative mt-14" delay={100}>
          <div
            aria-hidden="true"
            className="draw-line absolute top-6 right-[16%] left-[16%] hidden h-px bg-primary/50 md:block"
          />
          <ol className="grid gap-10 md:grid-cols-3 md:gap-6">
            {STEPS.map((step, i) => (
              <li
                key={step.title}
                className="relative flex gap-4 md:flex-col md:items-center md:text-center"
              >
                <span className="relative grid size-12 shrink-0 place-items-center rounded-full border border-primary/40 bg-background text-primary shadow-(--shadow-glow)">
                  {step.icon}
                </span>
                <div>
                  <p className="text-xs font-medium tracking-widest text-muted-foreground">
                    STEP {i + 1}
                  </p>
                  <h3 className="mt-1.5 text-lg font-semibold tracking-tight text-balance">
                    {step.title}
                  </h3>
                  <p className="mt-1.5 text-muted-foreground">{step.text}</p>
                </div>
              </li>
            ))}
          </ol>
        </Reveal>
        <Reveal className="mt-12 flex justify-center" delay={200}>
          <p className="glass inline-flex items-center gap-2.5 rounded-full px-5 py-2.5 text-sm font-medium">
            <ShieldCheck className="size-4 shrink-0 text-primary" aria-hidden="true" />
            Runs locally. No account, no telemetry.
          </p>
        </Reveal>
      </div>
    </section>
  );
}

const INSTALL_LINES = [
  "git clone https://github.com/artemhobotun/Sigmarium.git",
  "cd Sigmarium",
  "./bin/install",
];

async function copyText(text: string) {
  try {
    await navigator.clipboard.writeText(text);
    return true;
  } catch {
    // Older browsers and insecure contexts: fall back to a hidden textarea.
    const area = document.createElement("textarea");
    area.value = text;
    area.style.position = "fixed";
    area.style.opacity = "0";
    document.body.appendChild(area);
    area.select();
    const ok = document.execCommand("copy");
    area.remove();
    return ok;
  }
}

export function Install() {
  const [copied, setCopied] = useState(false);
  const timer = useRef<number | undefined>(undefined);

  async function copy() {
    if (!(await copyText(INSTALL_LINES.join("\n")))) return;
    setCopied(true);
    window.clearTimeout(timer.current);
    timer.current = window.setTimeout(() => setCopied(false), 2200);
  }

  return (
    <section id="install" className="relative overflow-hidden px-5 py-20 sm:py-28">
      <div
        aria-hidden="true"
        className="glow-orb pointer-events-none absolute top-1/2 left-1/2 size-[900px] -translate-x-1/2 -translate-y-1/2"
      />
      <div className="relative mx-auto max-w-3xl">
        <SectionHeading eyebrow="Install" title="Install Sigmārium">
          Requires macOS 14+ and Xcode Command Line Tools.
        </SectionHeading>

        <Reveal className="mt-10" delay={120}>
          <div className="overflow-hidden rounded-2xl border border-hairline bg-terminal text-terminal-foreground shadow-(--shadow-panel)">
            <div className="flex items-center justify-between gap-3 border-b border-terminal-foreground/10 px-4 py-2.5">
              <div className="flex items-center gap-3">
                <span aria-hidden="true" className="flex gap-1.5">
                  <span className="size-3 rounded-full bg-quota-low" />
                  <span className="size-3 rounded-full bg-quota-warn" />
                  <span className="size-3 rounded-full bg-quota-ok" />
                </span>
                <span className="text-xs text-terminal-muted">Terminal</span>
              </div>
              <button
                type="button"
                onClick={copy}
                className="inline-flex cursor-pointer items-center gap-1.5 rounded-md border border-terminal-foreground/15 px-2.5 py-1 text-xs font-medium transition-colors hover:bg-terminal-foreground/10 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-current"
              >
                {copied ? <Check className="size-3.5" /> : <Copy className="size-3.5" />}
                <span aria-live="polite">{copied ? "Copied" : "Copy"}</span>
              </button>
            </div>
            <pre className="overflow-x-auto p-4 font-mono text-[13px] leading-7 sm:p-5 sm:text-sm">
              <code>
                {INSTALL_LINES.map((line) => (
                  <span key={line} className="block">
                    <span aria-hidden="true" className="mr-3 text-terminal-muted select-none">
                      $
                    </span>
                    {line}
                  </span>
                ))}
              </code>
            </pre>
          </div>
          <p className="mt-4 text-center text-sm text-muted-foreground">
            The installer uses Homebrew for CodexBar if it’s missing.
          </p>
          <div className="mt-8 flex flex-wrap justify-center gap-3">
            <Button asChild variant="hero" size="xl">
              <a href={`${GITHUB_URL}/releases/latest`} target="_blank" rel="noreferrer">
                Latest release
                <ArrowUpRight />
              </a>
            </Button>
            <Button asChild variant="glass" size="xl">
              <a href={`${GITHUB_URL}/blob/main/AGENTS.md`} target="_blank" rel="noreferrer">
                Install with an assistant
                <ArrowUpRight />
              </a>
            </Button>
          </div>
          <p className="mx-auto mt-6 max-w-xl text-center text-sm text-muted-foreground">
            Give an assistant with Terminal access the prompt from AGENTS.md. It installs and checks
            Sigmārium; you sign in to your AI services yourself.
          </p>
        </Reveal>
      </div>
    </section>
  );
}

export function SiteFooter() {
  const link = "transition-colors hover:text-foreground";
  return (
    <footer className="border-t border-hairline px-5 py-10">
      <div className="mx-auto flex max-w-6xl flex-col items-center justify-between gap-5 text-sm text-muted-foreground sm:flex-row">
        <p className="flex items-center gap-2 font-semibold text-foreground">
          <SigmaMark className="size-4 text-primary" />
          Sigmārium
        </p>
        <ul className="flex flex-wrap items-center justify-center gap-x-6 gap-y-2">
          <li>
            <a className={link} href={GITHUB_URL} target="_blank" rel="noreferrer">
              GitHub
            </a>
          </li>
          <li>
            <a className={link} href={`${GITHUB_URL}/issues`} target="_blank" rel="noreferrer">
              Issues
            </a>
          </li>
          <li>
            <a
              className={link}
              href={`${GITHUB_URL}/blob/main/docs/README.ru.md`}
              lang="ru"
              target="_blank"
              rel="noreferrer"
            >
              Русский
            </a>
          </li>
          <li>
            <a
              className={link}
              href={`${GITHUB_URL}/blob/main/.github/CONTRIBUTING.md`}
              target="_blank"
              rel="noreferrer"
            >
              Contribute
            </a>
          </li>
          <li>
            <a className={link} href={`${GITHUB_URL}/blob/main/LICENSE`} target="_blank" rel="noreferrer">
              MIT License
            </a>
          </li>
          <li>
            <a
              className={link}
              href="https://github.com/steipete/CodexBar"
              target="_blank"
              rel="noreferrer"
            >
              Powered by CodexBar
            </a>
          </li>
        </ul>
      </div>
    </footer>
  );
}
