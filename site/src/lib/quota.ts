// Sample quota data and the rules the panel uses to colour rings and format timers.

export type QuotaState = "ok" | "warn" | "low";

/** Green above 50%, amber from 20% to 50%, red below 20%. */
export function quotaState(percent: number): QuotaState {
  if (percent > 50) return "ok";
  if (percent >= 20) return "warn";
  return "low";
}

/** 210 -> "3h 30m", 3120 -> "2d 4h". */
export function formatReset(totalMinutes: number): string {
  const minutes = Math.max(0, Math.round(totalMinutes));
  const days = Math.floor(minutes / 1440);
  const hours = Math.floor((minutes % 1440) / 60);
  return days > 0 ? `${days}d ${hours}h` : `${hours}h ${minutes % 60}m`;
}

export type Provider = "claude" | "codex" | "antigravity";

export interface Quota {
  id: string;
  label: string;
  percent: number;
  resetMinutes: number;
  periodMinutes: number;
}

export interface AccountTile {
  id: string;
  provider: Provider;
  name: string;
  account?: string;
  quotas: Quota[];
}

const SESSION = 5 * 60;
const WEEK = 7 * 24 * 60;

export const SAMPLE_TILES: AccountTile[] = [
  {
    id: "claude-main",
    provider: "claude",
    name: "Claude",
    account: "Main",
    quotas: [
      { id: "s", label: "Session", percent: 91, resetMinutes: 210, periodMinutes: SESSION },
      { id: "w", label: "Week", percent: 4, resetMinutes: 2 * 1440 + 240, periodMinutes: WEEK },
    ],
  },
  {
    id: "claude-2",
    provider: "claude",
    name: "Claude",
    account: "2",
    quotas: [
      { id: "s", label: "Session", percent: 87, resetMinutes: 134, periodMinutes: SESSION },
      { id: "w", label: "Week", percent: 71, resetMinutes: 5 * 1440, periodMinutes: WEEK },
    ],
  },
  {
    id: "antigravity",
    provider: "antigravity",
    name: "Antigravity",
    quotas: [
      {
        id: "w",
        label: "Gemini · Week",
        percent: 44,
        resetMinutes: 5 * 1440 + 20 * 60,
        periodMinutes: WEEK,
      },
    ],
  },
  {
    id: "codex-main",
    provider: "codex",
    name: "Codex",
    account: "Main",
    quotas: [
      { id: "s", label: "Session", percent: 100, resetMinutes: 300, periodMinutes: SESSION },
      { id: "w", label: "Week", percent: 0, resetMinutes: 2 * 1440 + 22 * 60, periodMinutes: WEEK },
    ],
  },
  {
    id: "codex-2",
    provider: "codex",
    name: "Codex",
    account: "2",
    quotas: [
      { id: "w", label: "Week", percent: 67, resetMinutes: 4 * 1440 + 120, periodMinutes: WEEK },
    ],
  },
];

/**
 * One tick of the live demo: every timer loses a minute (a finished timer refills its
 * quota), and one ring, chosen by `step`, loses a percent.
 */
export function advance(tiles: AccountTile[], step: number): AccountTile[] {
  const eligible = tiles.flatMap((tile) =>
    tile.quotas.filter((q) => q.percent > 1).map((q) => `${tile.id}/${q.id}`),
  );
  const target = eligible.length > 0 ? eligible[step % eligible.length] : undefined;

  return tiles.map((tile) => ({
    ...tile,
    quotas: tile.quotas.map((q) => {
      if (q.resetMinutes <= 1) return { ...q, percent: 100, resetMinutes: q.periodMinutes };
      const percent = `${tile.id}/${q.id}` === target ? q.percent - 1 : q.percent;
      return { ...q, percent, resetMinutes: q.resetMinutes - 1 };
    }),
  }));
}

/** API cost sample rows, in cents. */
export interface CostRow {
  account: string;
  today: number;
  week: number;
  month: number;
}

export const COST_ROWS: CostRow[] = [
  { account: "Claude Main", today: 1320, week: 16840, month: 71893 },
  { account: "Codex 2", today: 410, week: 2200, month: 9650 },
];

export function costTotals(rows: CostRow[]): CostRow {
  return rows.reduce<CostRow>(
    (sum, row) => ({
      account: "Total",
      today: sum.today + row.today,
      week: sum.week + row.week,
      month: sum.month + row.month,
    }),
    { account: "Total", today: 0, week: 0, month: 0 },
  );
}

export function formatUsd(cents: number): string {
  return `$${(cents / 100).toFixed(2)}`;
}
