import { useEffect, useState } from "react";

import type { AccountTile } from "@/lib/quota";
import { cn } from "@/lib/utils";

import { ApiCosts, QuotaPanel, type PanelAppearance } from "./quota-panel";
import { Reveal, SectionHeading } from "./reveal";

type Columns = 1 | 2 | 3;

const APPEARANCES: { value: PanelAppearance; label: string }[] = [
  { value: "light", label: "Light" },
  { value: "dark", label: "Dark" },
  { value: "tinted", label: "Tinted glass" },
];
const COLUMNS: Columns[] = [1, 2, 3];

function Segmented<T extends string | number>({
  label,
  options,
  value,
  onChange,
}: {
  label: string;
  options: { value: T; label: string }[];
  value: T;
  onChange: (value: T) => void;
}) {
  return (
    <div role="group" aria-label={label} className="flex items-center gap-3">
      <span className="text-sm text-muted-foreground">{label}</span>
      <div className="flex rounded-full border border-hairline bg-surface p-1">
        {options.map((option) => (
          <button
            key={option.value}
            type="button"
            aria-pressed={option.value === value}
            onClick={() => onChange(option.value)}
            className={cn(
              "cursor-pointer rounded-full px-3.5 py-1.5 text-sm font-medium transition-colors focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-ring",
              option.value === value
                ? "bg-primary text-primary-foreground"
                : "text-muted-foreground hover:text-foreground",
            )}
          >
            {option.label}
          </button>
        ))}
      </div>
    </div>
  );
}

export function Demo({ tiles }: { tiles: AccountTile[] }) {
  const [appearance, setAppearance] = useState<PanelAppearance>("dark");
  const [columns, setColumns] = useState<Columns>(3);
  const [costsOpen, setCostsOpen] = useState(false);

  // Phones start with two columns so the rings stay readable.
  useEffect(() => {
    if (window.matchMedia("(max-width: 639px)").matches) setColumns(2);
  }, []);

  return (
    <section id="demo" className="px-5 py-20 sm:py-28">
      <div className="mx-auto max-w-6xl">
        <SectionHeading eyebrow="Try it" title="Play with the panel.">
          Switch the appearance, change the layout and open API costs. Everything here is sample
          data.
        </SectionHeading>

        <Reveal className="mt-12" delay={120}>
          <div className="mx-auto flex max-w-3xl flex-wrap items-center justify-center gap-x-8 gap-y-4">
            <Segmented
              label="Appearance"
              options={APPEARANCES}
              value={appearance}
              onChange={setAppearance}
            />
            <Segmented
              label="Columns"
              options={COLUMNS.map((n) => ({ value: n, label: String(n) }))}
              value={columns}
              onChange={setColumns}
            />
          </div>

          <div className="wallpaper mt-8 rounded-[32px] border border-hairline p-3 sm:p-10 lg:p-14">
            <div
              className={cn(
                "mx-auto w-full transition-[max-width] duration-500 ease-out",
                columns === 1 ? "max-w-[340px]" : columns === 2 ? "max-w-[480px]" : "max-w-[660px]",
              )}
            >
              <QuotaPanel tiles={tiles} appearance={appearance} columns={columns}>
                <ApiCosts open={costsOpen} onToggle={() => setCostsOpen((o) => !o)} />
              </QuotaPanel>
            </div>
          </div>
        </Reveal>
      </div>
    </section>
  );
}
