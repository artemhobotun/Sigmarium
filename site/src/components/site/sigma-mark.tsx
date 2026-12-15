import type { Provider } from "@/lib/quota";
import { cn } from "@/lib/utils";

export const GITHUB_URL = "https://github.com/artemhobotun/Sigmarium";

export function SigmaMark({ className }: { className?: string }) {
  return (
    <svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true" className={className}>
      <path d="M5 3.5h14v3.2h-8.6l5.2 5.3-5.2 5.3H19v3.2H5v-2.7l6-5.8-6-5.8z" />
    </svg>
  );
}

export function GithubMark({ className }: { className?: string }) {
  return (
    <svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true" className={className}>
      <path d="M12 .5a11.5 11.5 0 0 0-3.64 22.41c.58.1.79-.25.79-.56v-2c-3.2.7-3.88-1.36-3.88-1.36-.52-1.33-1.28-1.69-1.28-1.69-1.05-.71.08-.7.08-.7 1.16.08 1.77 1.19 1.77 1.19 1.03 1.76 2.7 1.25 3.36.96.1-.75.4-1.25.73-1.54-2.55-.29-5.24-1.28-5.24-5.68 0-1.26.45-2.28 1.19-3.09-.12-.29-.52-1.46.11-3.05 0 0 .97-.31 3.17 1.18a11 11 0 0 1 5.78 0c2.2-1.49 3.17-1.18 3.17-1.18.63 1.59.23 2.76.11 3.05.74.81 1.19 1.83 1.19 3.09 0 4.41-2.69 5.38-5.25 5.67.41.36.78 1.06.78 2.14v3.17c0 .31.21.67.8.56A11.5 11.5 0 0 0 12 .5z" />
    </svg>
  );
}

/** Simple monochrome provider glyphs, drawn for this page. */
export function ProviderIcon({ provider, className }: { provider: Provider; className?: string }) {
  return (
    <span
      aria-hidden="true"
      className={cn(
        "inline-grid shrink-0 place-items-center rounded-[28%] border border-current/15 bg-current/10",
        className,
      )}
    >
      <svg
        viewBox="0 0 24 24"
        fill="none"
        stroke="currentColor"
        strokeWidth="2.4"
        strokeLinecap="round"
        strokeLinejoin="round"
        className="size-[68%]"
      >
        {provider === "claude" &&
          [0, 45, 90, 135].map((angle) => (
            <line
              key={angle}
              x1="12"
              y1="3.5"
              x2="12"
              y2="20.5"
              transform={`rotate(${angle} 12 12)`}
            />
          ))}
        {provider === "codex" && <path d="M5 7.5l5 4.5-5 4.5M13 17h6" />}
        {provider === "antigravity" && <path d="M4.5 19.5C6.5 10 9 5 12 5s5.5 5 7.5 14.5" />}
      </svg>
    </span>
  );
}
