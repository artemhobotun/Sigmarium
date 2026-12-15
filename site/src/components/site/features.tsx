import { CalendarClock, Timer } from "lucide-react";
import type { PointerEvent, ReactNode } from "react";

import { Reveal, SectionHeading } from "./reveal";
import { ProviderIcon } from "./sigma-mark";

function QuotaIllo() {
  return (
    <div className="flex h-full items-center justify-center gap-5">
      <svg viewBox="0 0 100 100" className="size-20 -rotate-90">
        <circle cx="50" cy="50" r="42" fill="none" strokeWidth="9" className="stroke-border" />
        <circle
          cx="50"
          cy="50"
          r="42"
          fill="none"
          strokeWidth="9"
          strokeLinecap="round"
          strokeDasharray="264"
          strokeDashoffset="24"
          className="illo-ring stroke-quota-ok"
        />
      </svg>
      <div className="space-y-2 text-xs font-medium">
        <p className="flex items-center gap-1.5 rounded-full border border-hairline bg-surface px-2.5 py-1">
          <Timer className="size-3.5 text-primary" />
          Session · 3h 30m
        </p>
        <p className="flex items-center gap-1.5 rounded-full border border-hairline bg-surface px-2.5 py-1">
          <CalendarClock className="size-3.5 text-primary" />
          Week · 2d 4h
        </p>
      </div>
    </div>
  );
}

function StackIllo() {
  const card =
    "absolute flex h-16 w-24 flex-col justify-between rounded-xl border border-hairline bg-card p-2 shadow-(--shadow-card)";
  const bar = "h-1.5 rounded-full bg-quota-ok";
  return (
    <div className="relative grid h-full place-items-center">
      <div className={`${card} illo-fan-a`}>
        <ProviderIcon provider="claude" className="size-5" />
        <span className={bar} style={{ width: "80%" }} />
      </div>
      <div className={`${card} illo-fan-c`}>
        <ProviderIcon provider="antigravity" className="size-5" />
        <span className="h-1.5 rounded-full bg-quota-warn" style={{ width: "44%" }} />
      </div>
      <div className={`${card} z-10`}>
        <ProviderIcon provider="codex" className="size-5" />
        <span className={bar} style={{ width: "67%" }} />
      </div>
    </div>
  );
}

function LayoutIllo() {
  const tile = "h-9 w-14 rounded-lg border border-hairline bg-card";
  return (
    <div className="flex h-full flex-col items-center justify-center gap-4">
      <div className="grid grid-cols-3 gap-2">
        <span className={`${tile} illo-swap-a border-primary/60 bg-primary/25`} />
        <span className={`${tile} illo-swap-b`} />
        <span className={tile} />
        <span className={tile} />
        <span className={tile} />
        <span className={tile} />
      </div>
      <div className="relative flex gap-[10px]">
        <span className="size-3 rounded-full border border-hairline bg-foreground" />
        <span className="size-3 rounded-full border border-hairline bg-muted" />
        <span className="size-3 rounded-full border border-hairline bg-primary" />
        <span className="illo-swatch absolute -top-1 -left-1 size-5 rounded-full border-2 border-primary" />
      </div>
    </div>
  );
}

function CostIllo() {
  const bars = [30, 46, 38, 62, 52, 76, 92];
  return (
    <div className="flex h-full items-end justify-between gap-4 px-6 py-5">
      <div className="self-start">
        <p className="text-xs text-muted-foreground">30 days</p>
        <p className="mt-0.5 text-xl font-semibold tracking-tight tabular-nums">$815.43</p>
      </div>
      <div className="flex h-full items-end gap-1.5">
        {bars.map((height, i) => (
          <span
            key={i}
            className="illo-bar w-3 rounded-t-sm bg-primary/80"
            style={{ height: `${height}%`, animationDelay: `${i * 140}ms` }}
          />
        ))}
      </div>
    </div>
  );
}

const FEATURES: { title: string; text: string; illo: ReactNode }[] = [
  {
    title: "Quotas & resets",
    text: "Session and weekly limits with reset times.",
    illo: <QuotaIllo />,
  },
  {
    title: "Accounts & stacks",
    text: "Group several accounts of one service, or mix providers in one tile.",
    illo: <StackIllo />,
  },
  {
    title: "Appearance & layout",
    text: "Reorder tiles, change icons, theme, tint and glass.",
    illo: <LayoutIllo />,
  },
  {
    title: "API costs",
    text: "Local estimates by account or project for up to 30 days.",
    illo: <CostIllo />,
  },
];

function trackPointer(event: PointerEvent<HTMLElement>) {
  const rect = event.currentTarget.getBoundingClientRect();
  event.currentTarget.style.setProperty("--mx", `${event.clientX - rect.left}px`);
  event.currentTarget.style.setProperty("--my", `${event.clientY - rect.top}px`);
}

export function Features() {
  return (
    <section id="features" className="px-5 py-20 sm:py-28">
      <div className="mx-auto max-w-6xl">
        <SectionHeading eyebrow="Features" title="Every limit, in one panel.">
          Built for people who juggle more than one AI subscription.
        </SectionHeading>
        <ul className="mt-14 grid gap-5 md:grid-cols-2">
          {FEATURES.map((feature, i) => (
            <li key={feature.title}>
              <Reveal delay={(i % 2) * 110} className="h-full">
                <article
                  onPointerMove={trackPointer}
                  className="glass spot-card h-full overflow-hidden rounded-3xl p-5 sm:p-6"
                >
                  <div
                    aria-hidden="true"
                    className="h-40 overflow-hidden rounded-2xl border border-hairline bg-muted/50"
                  >
                    {feature.illo}
                  </div>
                  <h3 className="mt-6 text-xl font-semibold tracking-tight">{feature.title}</h3>
                  <p className="mt-2 text-muted-foreground">{feature.text}</p>
                </article>
              </Reveal>
            </li>
          ))}
        </ul>
      </div>
    </section>
  );
}
