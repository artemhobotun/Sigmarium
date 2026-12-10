const demo = document.querySelector("#demo");
const desktop = demo.querySelector(".desktop");
const popover = demo.querySelector("#demo-popover");
const grid = demo.querySelector("#demo-cards");
const codex = grid.querySelector('[data-provider="codex"]');
const announcement = demo.querySelector("#demo-announcement");
const reducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)");
const currency = new Intl.NumberFormat("en-US", { style: "currency", currency: "USD" });

const scenarios = {
  quotas: "Read the remaining quota and reset time for each window. Try the refresh button or the green status dot.",
  accounts: "Switch between Personal and Business. Each account has its own quota and its own reset time.",
  appearance: "Choose a theme, change the glass effect, or move a card. Try a smaller layout with one or two columns.",
  costs: "Explore sample API cost estimates by service. Change the date range to compare recent usage.",
};

const codexProfiles = [
  { label: "Personal", remaining: [82, 43], resets: ["2h 14m", "3d 8h"], colors: ["blue", "gold"] },
  { label: "Business", remaining: [64, 91], resets: ["3h 45m", "6d 2h"], colors: ["blue", "green"] },
];

const costs = {
  today: { title: "today", values: [7.60, 5.40, 1.20] },
  week: { title: "in 7 days", values: [39.80, 24.40, 11.80] },
  month: { title: "in 30 days", values: [154.30, 122.80, 38.20] },
};

let profileIndex = 0;
let refreshCount = 0;
let columnChange;

function pressed(group, selected) {
  for (const button of demo.querySelectorAll(group)) {
    button.setAttribute("aria-pressed", String(button === selected));
  }
}

function showPanel(visible) {
  popover.hidden = !visible;
  demo.querySelector('[data-action="panel"]').setAttribute("aria-expanded", String(visible));
}

function showCosts(visible) {
  demo.querySelector("#demo-costs").hidden = !visible;
  demo.querySelector('[data-action="costs"]').setAttribute("aria-expanded", String(visible));
}

function showHealth(visible) {
  demo.querySelector("#demo-health").hidden = !visible;
  demo.querySelector('[data-action="health"]').setAttribute("aria-expanded", String(visible));
}

function chooseScenario(name) {
  showPanel(true);
  desktop.dataset.scenario = name;
  demo.querySelector("[data-scenario-description]").textContent = scenarios[name];
  pressed(".scenarios button", demo.querySelector('.scenarios button[data-scenario="' + name + '"]'));
  for (const options of demo.querySelectorAll("[data-options]")) options.hidden = options.dataset.options !== name;
  for (const action of grid.querySelectorAll('[data-action="move-tile"]')) action.hidden = name !== "appearance";
  codex.querySelector('[data-action="next-account"]').hidden = name !== "accounts";
  showHealth(false);
  showCosts(name === "costs");
}

function showProfile() {
  const profile = codexProfiles[profileIndex];
  codex.querySelector("[data-account]").textContent = profile.label;
  codex.querySelectorAll(".quota-windows > div").forEach((windowElement, index) => {
    const ring = windowElement.querySelector(".ring");
    ring.className = "ring " + profile.colors[index];
    ring.style.setProperty("--remaining", profile.remaining[index]);
    ring.querySelector("[data-quota]").textContent = profile.remaining[index] + "%";
    windowElement.querySelector("[data-reset]").textContent = profile.resets[index];
  });
  if (!reducedMotion.matches) {
    codex.querySelector(".quota-windows").animate(
      [{ opacity: 0.55, transform: "translateY(3px)" }, { opacity: 1, transform: "translateY(0)" }],
      { duration: 190, easing: "ease-out" },
    );
  }
  announcement.textContent = "Codex " + profile.label + " sample account";
}

function moveTile(tile) {
  const cards = [...grid.children];
  const firstPositions = cards.map((card) => card.getBoundingClientRect());
  const previous = tile.previousElementSibling;
  if (previous) grid.insertBefore(tile, previous);
  else grid.append(tile);
  tile.querySelector("button[data-action='move-tile']").focus({ preventScroll: true });
  if (!reducedMotion.matches) {
    cards.forEach((card, index) => {
      const current = card.getBoundingClientRect();
      const previousPosition = firstPositions[index];
      const dx = previousPosition.left - current.left;
      const dy = previousPosition.top - current.top;
      if (dx || dy) card.animate(
        [{ transform: "translate(" + dx + "px," + dy + "px)" }, { transform: "translate(0, 0)" }],
        { duration: 230, easing: "ease-out" },
      );
    });
  }
  announcement.textContent = tile.querySelector("strong").textContent + " card moved";
}

function updateCosts(period) {
  const sample = costs[period];
  demo.querySelectorAll("[data-cost]").forEach((amount, index) => {
    amount.textContent = currency.format(sample.values[index]);
  });
  const total = sample.values.reduce((sum, value) => sum + value, 0);
  demo.querySelector("[data-cost-total]").textContent = currency.format(total) + " " + sample.title;
  announcement.textContent = "Sample API cost " + currency.format(total) + " " + sample.title;
}

demo.addEventListener("click", (event) => {
  const button = event.target.closest("button");
  if (!button || !demo.contains(button)) return;
  const { action, scenario, theme, columns, period } = button.dataset;
  if (scenario) chooseScenario(scenario);
  else if (theme) {
    desktop.dataset.theme = theme;
    pressed("button[data-theme]", button);
  } else if (columns) {
    clearTimeout(columnChange);
    pressed("button[data-columns]", button);
    if (reducedMotion.matches) desktop.dataset.columns = columns;
    else columnChange = setTimeout(() => { desktop.dataset.columns = columns; }, 110);
  } else if (period) {
    pressed("button[data-period]", button);
    updateCosts(period);
  } else if (action === "panel") showPanel(popover.hidden);
  else if (action === "next-account") {
    profileIndex = (profileIndex + 1) % codexProfiles.length;
    showProfile();
  } else if (action === "move-tile") moveTile(button.closest(".quota-card"));
  else if (action === "refresh") {
    refreshCount += 1;
    const minutes = 9 * 60 + 41 + refreshCount;
    const time = String(Math.floor(minutes / 60) % 24).padStart(2, "0") + ":" + String(minutes % 60).padStart(2, "0");
    demo.querySelector(".demo-time").textContent = "Updated " + time;
    announcement.textContent = "Sample quotas refreshed at " + time;
    if (!reducedMotion.matches) {
      button.querySelector("svg").animate(
        [{ transform: "rotate(0deg)" }, { transform: "rotate(360deg)" }],
        { duration: 320, easing: "ease-out" },
      );
    }
  } else if (action === "health") showHealth(demo.querySelector("#demo-health").hidden);
  else if (action === "costs") showCosts(demo.querySelector("#demo-costs").hidden);
});

for (const link of document.querySelectorAll("[data-demo-link]")) {
  link.addEventListener("click", () => {
    const scenario = link.dataset.demoLink;
    chooseScenario(scenario === "health" ? "quotas" : scenario);
    if (scenario === "health") showHealth(true);
  });
}

demo.querySelector("[data-glass]").addEventListener("input", (event) => {
  const glass = Number(event.target.value);
  desktop.style.setProperty("--glass-alpha", glass / 100);
  demo.querySelector("[data-glass-value]").textContent = glass + "%";
});

document.querySelector("#copy-install").addEventListener("click", async () => {
  const code = document.querySelector("#install-command");
  const status = document.querySelector("#copy-status");
  try {
    await navigator.clipboard.writeText(code.textContent.trim());
    status.textContent = "Install commands copied.";
  } catch {
    const selection = window.getSelection();
    if (selection) {
      const range = document.createRange();
      range.selectNodeContents(code);
      selection.removeAllRanges();
      selection.addRange(range);
    }
    status.textContent = "Copy the selected commands.";
  }
});

async function showGitHubProject() {
  const api = "https://api.github.com/repos/artemhobotun/Sigmarium";
  try {
    const response = await fetch(api, { credentials: "omit" });
    if (!response.ok) return;
    const project = await response.json();
    if (Number.isInteger(project.stargazers_count)) {
      const count = project.stargazers_count;
      document.querySelector("[data-stars]").textContent =
        new Intl.NumberFormat("en").format(count) + (count === 1 ? " GitHub star" : " GitHub stars");
    }
    const contributors = await fetch(api + "/contributors?per_page=3", { credentials: "omit" });
    if (!contributors.ok) return;
    const authors = await contributors.json();
    if (!Array.isArray(authors)) return;
    const handles = authors.filter((author) => typeof author.login === "string" && author.type !== "Bot")
      .map((author) => "@" + author.login);
    if (handles.length) document.querySelector("[data-contributors]").textContent = handles.join(" · ");
  } catch {
    // Repository links and the maintainer are available without the GitHub API.
  }
}

showGitHubProject();
