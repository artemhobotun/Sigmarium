import { ArrowDown, BatteryMedium, Pause, Play, Search, Wifi } from "lucide-react";
import { useEffect, useRef, type CSSProperties } from "react";

import { Button } from "@/components/ui/button";
import type { AccountTile } from "@/lib/quota";

import { QuotaPanel } from "./quota-panel";
import { GITHUB_URL, GithubMark, SigmaMark } from "./sigma-mark";

function MenuBar() {
  return (
    <div className="menubar flex h-7 items-center justify-between gap-3 px-3 text-[12px] sm:px-4">
      <div className="flex min-w-0 items-center gap-4">
        <span className="font-semibold">Finder</span>
        {["File", "Edit", "View", "Go"].map((item) => (
          <span key={item} className="hidden opacity-90 sm:inline">
            {item}
          </span>
        ))}
      </div>
      <div className="flex shrink-0 items-center gap-2.5">
        <span className="menubar-active grid h-5 w-7 place-items-center rounded-[5px]">
          <SigmaMark className="size-3.5" />
        </span>
        <BatteryMedium className="size-4" aria-hidden="true" />
        <Wifi className="size-3.5" aria-hidden="true" />
        <Search className="size-3.5" aria-hidden="true" />
        <span className="tabular-nums">
          <span className="hidden sm:inline">Tue 15 Dec&nbsp;&nbsp;</span>02:28
        </span>
      </div>
    </div>
  );
}

export function Hero({
  tiles,
  playing,
  onTogglePlaying,
}: {
  tiles: AccountTile[];
  playing: boolean;
  onTogglePlaying: () => void;
}) {
  const ref = useRef<HTMLElement>(null);

  // Subtle scroll parallax, driven by one CSS variable on the hero.
  useEffect(() => {
    const el = ref.current;
    if (!el || window.matchMedia("(prefers-reduced-motion: reduce)").matches) return;
    let frame = 0;
    const update = () => {
      frame = 0;
      el.style.setProperty("--sy", String(Math.min(window.scrollY, 1200)));
    };
    const onScroll = () => {
      if (!frame) frame = window.requestAnimationFrame(update);
    };
    window.addEventListener("scroll", onScroll, { passive: true });
    return () => {
      window.removeEventListener("scroll", onScroll);
      window.cancelAnimationFrame(frame);
    };
  }, []);

  return (
    <section ref={ref} id="top" className="relative overflow-hidden pt-28 pb-12 sm:pt-36 lg:pb-16">
      <div aria-hidden="true" className="pointer-events-none absolute inset-0">
        <div className="dot-grid absolute inset-0" />
        <div className="glow-orb parallax-slow absolute -top-40 right-[-10%] size-[720px]" />
      </div>

      <div className="relative mx-auto grid max-w-6xl items-center gap-14 px-5 lg:grid-cols-[minmax(0,5fr)_minmax(0,6fr)] lg:gap-10">
        <div>
          <p className="rise inline-flex items-center gap-2 rounded-full border border-hairline bg-surface px-3 py-1 text-xs font-medium text-muted-foreground backdrop-blur-md">
            <span className="size-1.5 rounded-full bg-primary" aria-hidden="true" />
            Free · Open source · MIT
          </p>
          <h1
            className="rise mt-6 text-[2.75rem] leading-[1.02] font-semibold tracking-[-0.04em] text-balance sm:text-6xl xl:text-7xl"
            style={{ animationDelay: "80ms" }}
          >
            All AI quotas in your <span className="text-primary">Mac menu bar.</span>
          </h1>
          <p
            className="rise mt-6 max-w-xl text-lg text-pretty text-muted-foreground sm:text-xl"
            style={{ animationDelay: "160ms" }}
          >
            Claude, Codex and Antigravity limits, reset timers and API costs — one glance, no tabs.
          </p>
          <div className="rise mt-9 flex flex-wrap gap-3" style={{ animationDelay: "240ms" }}>
            <Button asChild variant="hero" size="xl">
              <a href="#install">
                Install
                <ArrowDown />
              </a>
            </Button>
            <Button asChild variant="glass" size="xl">
              <a href={GITHUB_URL} target="_blank" rel="noreferrer">
                <GithubMark />
                View on GitHub
              </a>
            </Button>
          </div>
          <p
            className="rise mt-6 text-sm text-muted-foreground"
            style={{ animationDelay: "320ms" }}
          >
            macOS 14+ · Runs locally · No account, no telemetry
          </p>
        </div>

        <div className="parallax-lift">
          <div
            className="rise wallpaper overflow-hidden rounded-[26px] border border-hairline shadow-(--shadow-panel)"
            style={{ animationDelay: "200ms" }}
          >
            <MenuBar />
            <div className="min-h-[420px] p-2.5 sm:p-4">
              <div
                className="panel-drop ring-animate ml-auto w-full max-w-[540px]"
                style={{ "--ring-delay": "0.7s" } as CSSProperties}
              >
                <QuotaPanel tiles={tiles} />
              </div>
            </div>
          </div>
          <div className="mt-3 flex items-center justify-between gap-3 px-1 text-xs text-muted-foreground">
            <span>Sample data — not your real quotas.</span>
            <button
              type="button"
              onClick={onTogglePlaying}
              className="inline-flex shrink-0 cursor-pointer items-center gap-1.5 rounded-full border border-hairline bg-surface px-2.5 py-1 font-medium whitespace-nowrap text-foreground transition-colors hover:bg-accent focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-ring"
            >
              {playing ? <Pause className="size-3" /> : <Play className="size-3" />}
              {playing ? "Pause live demo" : "Play live demo"}
            </button>
          </div>
        </div>
      </div>
    </section>
  );
}
