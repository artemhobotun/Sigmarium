import { ChevronDown, CircleDollarSign } from "lucide-react";
import { useId, type CSSProperties, type ReactNode } from "react";

import {
  COST_ROWS,
  costTotals,
  formatReset,
  formatUsd,
  quotaState,
  type AccountTile,
  type Quota,
} from "@/lib/quota";
import { cn } from "@/lib/utils";

import { ProviderIcon, SigmaMark } from "./sigma-mark";

export type PanelAppearance = "auto" | "light" | "dark" | "tinted";

const CIRCUMFERENCE = 264; // 2πr for r = 42

function Ring({ quota, owner }: { quota: Quota; owner: string }) {
  const reset = formatReset(quota.resetMinutes);
  return (
    <div
      role="img"
      aria-label={`${owner} ${quota.label}: ${quota.percent}% left, resets in ${reset}`}
      className="flex min-w-0 flex-col items-center text-center"
    >
      <span className="qlabel">{quota.label}</span>
      <div className="qring mt-1">
        <svg viewBox="0 0 100 100" className="size-full -rotate-90">
          <circle cx="50" cy="50" r="42" fill="none" strokeWidth="9" className="qring-track" />
          <circle
            cx="50"
            cy="50"
            r="42"
            fill="none"
            strokeWidth="9"
            strokeLinecap="round"
            strokeDasharray={CIRCUMFERENCE}
            className="ring-arc"
            style={{
              stroke: `var(--q-${quotaState(quota.percent)})`,
              strokeDashoffset: CIRCUMFERENCE * (1 - quota.percent / 100),
              opacity: quota.percent === 0 ? 0 : 1,
            }}
          />
        </svg>
        <span className="qnum absolute inset-0 grid place-items-center">
          <span>
            <span className="ring-num" style={{ "--num": quota.percent } as CSSProperties} />
            <span className="qpct">%</span>
          </span>
        </span>
      </div>
      <span className="qlabel qlabel-reset mt-1.5">Resets in</span>
      <span className="qtime">{reset}</span>
    </div>
  );
}

function Tile({ tile }: { tile: AccountTile }) {
  const owner = tile.account ? `${tile.name} ${tile.account}` : tile.name;
  return (
    <li className="qtile">
      <div className="flex min-w-0 items-center gap-1.5 px-0.5">
        <ProviderIcon provider={tile.provider} className="qicon" />
        <p className="qtitle min-w-0 truncate">
          <span className="font-semibold">{tile.name}</span>
          {tile.account ? <span className="q-muted"> {tile.account}</span> : null}
        </p>
      </div>
      <div
        className="mt-2 grid gap-1"
        style={{ gridTemplateColumns: `repeat(${tile.quotas.length}, minmax(0, 1fr))` }}
      >
        {tile.quotas.map((quota) => (
          <Ring key={quota.id} quota={quota} owner={owner} />
        ))}
      </div>
    </li>
  );
}

export function ApiCosts({ open, onToggle }: { open: boolean; onToggle: () => void }) {
  const id = useId();
  const total = costTotals(COST_ROWS);
  return (
    <div className="qtile mt-2">
      <button
        type="button"
        onClick={onToggle}
        aria-expanded={open}
        aria-controls={id}
        className="flex w-full cursor-pointer items-center justify-between gap-3 rounded-lg px-1.5 py-1 text-left text-sm font-semibold focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-current"
      >
        <span className="flex items-center gap-2">
          <CircleDollarSign className="q-muted size-4" aria-hidden="true" />
          API costs
        </span>
        <ChevronDown
          aria-hidden="true"
          className={cn("size-4 transition-transform duration-300", open && "rotate-180")}
        />
      </button>
      <div
        id={id}
        className="grid transition-[grid-template-rows] duration-400 ease-out"
        style={{
          gridTemplateRows: open ? "1fr" : "0fr",
          visibility: open ? "visible" : "hidden",
          transitionProperty: "grid-template-rows, visibility",
          transitionDelay: open ? "0s, 0s" : "0s, 0.4s",
        }}
      >
        <div className="overflow-hidden">
          <table className="mt-2 w-full text-[13px] tabular-nums">
            <thead>
              <tr className="q-muted text-right font-normal">
                <th scope="col" className="px-1.5 py-1.5 text-left font-normal">
                  Account
                </th>
                <th scope="col" className="px-1.5 py-1.5 font-normal">
                  Today
                </th>
                <th scope="col" className="px-1.5 py-1.5 font-normal">
                  7 days
                </th>
                <th scope="col" className="px-1.5 py-1.5 font-normal">
                  30 days
                </th>
              </tr>
            </thead>
            <tbody>
              {COST_ROWS.map((row) => (
                <tr key={row.account} className="text-right">
                  <th scope="row" className="px-1.5 py-1.5 text-left font-normal">
                    {row.account}
                  </th>
                  <td className="px-1.5 py-1.5">{formatUsd(row.today)}</td>
                  <td className="px-1.5 py-1.5">{formatUsd(row.week)}</td>
                  <td className="px-1.5 py-1.5">{formatUsd(row.month)}</td>
                </tr>
              ))}
            </tbody>
            <tfoot>
              <tr className="border-t border-(--p-border) text-right font-semibold">
                <th scope="row" className="px-1.5 py-2 text-left">
                  Total
                </th>
                <td className="px-1.5 py-2">{formatUsd(total.today)}</td>
                <td className="px-1.5 py-2">{formatUsd(total.week)}</td>
                <td className="px-1.5 py-2">{formatUsd(total.month)}</td>
              </tr>
            </tfoot>
          </table>
          <p className="q-muted px-1.5 pb-1 text-[11px]">
            Estimates use local usage logs and API rates.
          </p>
        </div>
      </div>
    </div>
  );
}

export function QuotaPanel({
  tiles,
  appearance = "auto",
  columns,
  className,
  children,
}: {
  tiles: AccountTile[];
  appearance?: PanelAppearance;
  /** Omit for the responsive default: two columns on phones, three above. */
  columns?: 1 | 2 | 3;
  className?: string;
  children?: ReactNode;
}) {
  return (
    <div className={cn("qpanel", `qpanel-${appearance}`, className)}>
      <div className="flex items-center justify-between gap-3 px-1.5 pt-0.5 pb-2.5">
        <div className="flex items-center gap-2">
          <SigmaMark className="size-4" />
          <span className="text-sm font-semibold tracking-tight">Sigmārium</span>
          <span className="q-dot size-1.5 rounded-full" aria-hidden="true" />
        </div>
        <span className="q-muted rounded-full border border-(--p-border) px-2 py-0.5 text-[11px] font-medium">
          Sample data
        </span>
      </div>
      <ul
        className={cn("grid gap-2", columns === undefined && "grid-cols-2 sm:grid-cols-3")}
        style={
          columns === undefined
            ? undefined
            : { gridTemplateColumns: `repeat(${columns}, minmax(0, 1fr))` }
        }
      >
        {tiles.map((tile) => (
          <Tile key={tile.id} tile={tile} />
        ))}
      </ul>
      {children}
    </div>
  );
}
