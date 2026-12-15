import { describe, expect, it } from "vitest";

import {
  COST_ROWS,
  SAMPLE_TILES,
  advance,
  costTotals,
  formatReset,
  formatUsd,
  quotaState,
} from "@/lib/quota";

describe("quota ring colour", () => {
  it("is green above 50%", () => {
    expect(quotaState(91)).toBe("ok");
    expect(quotaState(51)).toBe("ok");
  });
  it("is amber from 20% to 50%", () => {
    expect(quotaState(50)).toBe("warn");
    expect(quotaState(44)).toBe("warn");
    expect(quotaState(20)).toBe("warn");
  });
  it("is red below 20%", () => {
    expect(quotaState(19)).toBe("low");
    expect(quotaState(0)).toBe("low");
  });
});

describe("reset timer", () => {
  it("shows hours and minutes under a day, days and hours above", () => {
    expect(formatReset(210)).toBe("3h 30m");
    expect(formatReset(2 * 1440 + 240)).toBe("2d 4h");
  });
  it("counts down by a minute per tick and lowers exactly one ring", () => {
    const next = advance(SAMPLE_TILES, 0);
    expect(formatReset(next[0]?.quotas[0]?.resetMinutes ?? 0)).toBe("3h 29m");
    const before = SAMPLE_TILES.flatMap((t) => t.quotas).reduce((s, q) => s + q.percent, 0);
    const after = next.flatMap((t) => t.quotas).reduce((s, q) => s + q.percent, 0);
    expect(before - after).toBe(1);
  });
});

describe("API costs", () => {
  it("totals $17.30 / $190.40 / $815.43", () => {
    const total = costTotals(COST_ROWS);
    expect([total.today, total.week, total.month].map(formatUsd)).toEqual([
      "$17.30",
      "$190.40",
      "$815.43",
    ]);
  });
});
