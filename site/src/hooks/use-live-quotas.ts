import { useCallback, useEffect, useRef, useState } from "react";

import { SAMPLE_TILES, advance } from "@/lib/quota";

/** Sample quotas that tick down on a timer; never starts for reduced-motion visitors. */
export function useLiveQuotas(intervalMs = 3200) {
  const [tiles, setTiles] = useState(SAMPLE_TILES);
  const [playing, setPlaying] = useState(false);
  const step = useRef(0);

  useEffect(() => {
    setPlaying(!window.matchMedia("(prefers-reduced-motion: reduce)").matches);
  }, []);

  useEffect(() => {
    if (!playing) return;
    const id = window.setInterval(() => {
      const current = step.current;
      step.current += 1;
      setTiles((prev) => advance(prev, current));
    }, intervalMs);
    return () => window.clearInterval(id);
  }, [playing, intervalMs]);

  const toggle = useCallback(() => setPlaying((p) => !p), []);
  return { tiles, playing, toggle };
}
