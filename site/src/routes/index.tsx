import { createFileRoute } from "@tanstack/react-router";

import { Demo } from "@/components/site/demo";
import { Features } from "@/components/site/features";
import { Hero } from "@/components/site/hero";
import { HowItWorks, Install, SiteFooter } from "@/components/site/sections";
import { SiteHeader } from "@/components/site/site-header";
import { useLiveQuotas } from "@/hooks/use-live-quotas";

const TITLE = "Sigmārium — All AI quotas in your Mac menu bar";
const DESCRIPTION =
  "Free, open-source macOS menu-bar app that shows Claude, Codex and Antigravity quotas, reset timers and local API-cost estimates in one panel.";

const SITE_URL = "https://artemhobotun.github.io/Sigmarium/";
const PREVIEW = `${SITE_URL}assets/social-preview.png?v=3`;
const VERSION = "0.1.2";

export const Route = createFileRoute("/")({
  component: Index,
  head: () => ({
    meta: [
      { title: TITLE },
      { name: "description", content: DESCRIPTION },
      { property: "og:title", content: TITLE },
      { property: "og:description", content: DESCRIPTION },
      { property: "og:type", content: "website" },
      { property: "og:url", content: SITE_URL },
      { property: "og:image", content: PREVIEW },
      { property: "og:image:type", content: "image/png" },
      { property: "og:image:width", content: "1280" },
      { property: "og:image:height", content: "640" },
      { property: "og:image:alt", content: "Sigmārium and its macOS quota panel with sample data" },
      { name: "twitter:card", content: "summary_large_image" },
      { name: "twitter:title", content: TITLE },
      { name: "twitter:description", content: DESCRIPTION },
      { name: "twitter:image", content: PREVIEW },
    ],
    links: [{ rel: "canonical", href: SITE_URL }],
    scripts: [
      {
        type: "application/ld+json",
        children: JSON.stringify({
          "@context": "https://schema.org",
          "@type": "SoftwareApplication",
          name: "Sigmārium",
          alternateName: "Sigmarium",
          description: DESCRIPTION,
          url: SITE_URL,
          screenshot: `${SITE_URL}demo.png`,
          softwareVersion: VERSION,
          applicationCategory: "DeveloperApplication",
          operatingSystem: "macOS 14 or later",
          license: "https://github.com/artemhobotun/Sigmarium/blob/main/LICENSE",
          codeRepository: "https://github.com/artemhobotun/Sigmarium",
          offers: { "@type": "Offer", price: "0", priceCurrency: "USD" },
        }),
      },
    ],
  }),
});

function Index() {
  const { tiles, playing, toggle } = useLiveQuotas();

  return (
    <div className="min-h-screen">
      <SiteHeader />
      <main>
        <Hero tiles={tiles} playing={playing} onTogglePlaying={toggle} />
        <Demo tiles={tiles} />
        <Features />
        <HowItWorks />
        <Install />
      </main>
      <SiteFooter />
    </div>
  );
}
