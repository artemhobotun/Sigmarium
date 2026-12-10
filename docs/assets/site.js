const demo = document.querySelector("#demo");
const desktop = demo.querySelector(".mac-desktop");
const popover = demo.querySelector("#demo-popover");
const grid = demo.querySelector("#demo-cards");
const announce = demo.querySelector("#demo-announcement");
const settings = demo.querySelector("#demo-settings");
const arrange = demo.querySelector("#demo-arrange");
const stackPicker = demo.querySelector("#demo-stack-picker");
const feedback = demo.querySelector("[data-feedback]");
const themeButton = document.querySelector("[data-site-theme]");
const reducedMotion = matchMedia("(prefers-reduced-motion: reduce)");

const profiles = {
  claude: { provider: "Claude", detail: "Main", icon: "claude", windows: [["Session", 91, "3h 30m"], ["Week", 4, "2d 4h"]] },
  claude2: { provider: "Claude", detail: "2", icon: "claude", windows: [["Session", 87, "7:30 PM"], ["Week", 71, "5d"]] },
  gemini: { provider: "Antigravity", detail: "1", icon: "antigravity", windows: [["Gemini · Week", 44, "5d 20h"]] },
  codex: { provider: "Codex", detail: "Main", icon: "codex", windows: [["Session", 100, "5h"], ["Week", 0, "2d 22h"]] },
  codex2: { provider: "Codex", detail: "2", icon: "codex", windows: [["Week", 67, "4d 2h"]] },
  codex3: { provider: "Codex", detail: "3 · Personal", icon: "codex", windows: [["Session", 75, "4h"], ["Week", 61, "4d 2h"]] },
  business: { provider: "Codex", detail: "3 · Business", icon: "codex", windows: [["Session", 64, "3h 45m"], ["Week", 91, "6d 2h"]] },
  gemini2: { provider: "Antigravity", detail: "2", icon: "antigravity", windows: [["Gemini · 5 h", 78, "1h 30m"], ["Gemini · Week", 82, "5d 20h"]] },
  extra: { provider: "Antigravity", detail: "2 · Anthropic", icon: "antigravity", windows: [["5 hours", 48, "2h 3m"], ["Week", 55, "5d 20h"]] },
  gemini3: { provider: "Antigravity", detail: "3", icon: "antigravity", windows: [["Gemini · Week", 12, "5d 20h"]] },
};

function initialTiles() {
  return [
    ["claude"], ["claude2"], ["gemini"], ["codex"], ["codex2"], [],
    ["codex3", "business"], ["gemini2", "extra"], ["gemini3"],
  ].map((members) => ({ members, selected: 0 }));
}

let tiles = initialTiles();
let columns = 3;
let columnTimer;
let editing = false;
let refreshCount = 0;
let appTheme = "system";
let tint = "ocean";
let siteTheme = "dark";
const customIcons = new Set();

function setPressed(selector, value, property) {
  for (const button of demo.querySelectorAll(selector)) {
    button.setAttribute("aria-pressed", String(button.dataset[property] === value));
  }
}

function applyAppTheme() {
  desktop.dataset.theme = appTheme === "system" ? siteTheme : appTheme;
  desktop.dataset.tint = appTheme === "custom" ? tint : "";
  demo.querySelector(".mac-tints").hidden = appTheme !== "custom";
  setPressed("[data-app-theme]", appTheme, "appTheme");
}

function setSiteTheme(theme) {
  siteTheme = theme;
  document.documentElement.dataset.siteTheme = theme;
  themeButton.setAttribute("aria-label", "Switch site to " + (theme === "dark" ? "light" : "dark") + " theme");
  themeButton.firstElementChild.textContent = theme === "dark" ? "☀" : "☾";
  try { localStorage.setItem("sigmarium-site-theme", theme); } catch {}
  applyAppTheme();
}

try { siteTheme = localStorage.getItem("sigmarium-site-theme") === "light" ? "light" : "dark"; } catch {}
setSiteTheme(siteTheme);
themeButton.addEventListener("click", () => {
  appTheme = "system";
  setSiteTheme(siteTheme === "dark" ? "light" : "dark");
});

function showPanel(visible) {
  popover.hidden = !visible;
  demo.querySelector('[data-action="panel"]').setAttribute("aria-expanded", String(visible));
}

function showDisclosure(name, visible) {
  demo.querySelector("#demo-" + name).hidden = !visible;
  demo.querySelector('[data-action="' + name + '"]').setAttribute("aria-expanded", String(visible));
}

function showSettings(page = "") {
  showDisclosure("settings", Boolean(page));
  for (const section of settings.querySelectorAll("[data-settings-page]")) {
    section.hidden = section.dataset.settingsPage !== page;
  }
}

function tell(message) {
  feedback.textContent = message;
  feedback.hidden = !message;
  announce.textContent = message;
}

function sampleResetTime(duration) {
  const clock = duration.match(/^(\d{1,2}:\d{2} (?:AM|PM))$/);
  if (clock) return "Thu " + clock[1];
  const minutes = [...duration.matchAll(/(\d+)([dhm])/g)]
    .reduce((sum, [, value, unit]) => sum + Number(value) * ({ d: 1440, h: 60, m: 1 })[unit], 0);
  const moment = new Date(Date.UTC(2026, 11, 10, 9, 41 + minutes));
  return new Intl.DateTimeFormat("en-GB", {
    weekday: "short", hour: "2-digit", minute: "2-digit", timeZone: "UTC",
  }).format(moment);
}

function renderCards() {
  grid.innerHTML = tiles.map((tile, index) => {
    const key = tile.members[tile.selected];
    if (!key) return columns === 3 ? '<div aria-hidden="true"></div>' : "";
    const profile = profiles[key];
    const icon = customIcons.has(key)
      ? '<span class="mac-card-mark brand-mark" aria-hidden="true"></span>'
      : '<img src="assets/logo-' + profile.icon + '.png" alt="">';
    const windows = profile.windows.map(([label, remaining, reset], windowIndex) => {
      const level = remaining < 20 ? "low" : remaining < 50 ? "mid" : "high";
      return '<div class="mac-window"><span>' + label + '</span><div class="mac-ring" data-level="' + level +
        '" style="--remaining:' + remaining + '"><strong>' + remaining + '%</strong></div>' +
        '<button type="button" class="mac-reset" data-action="exact-reset" data-window="' + windowIndex +
        '" aria-label="Show exact reset time"><small>Resets in</small><b>' + reset + '</b></button></div>';
    }).join("");
    const footer = tile.members.length > 1
      ? '<button type="button" class="mac-control" aria-label="Previous account" data-action="previous-account">‹</button>' +
        '<span>' + (tile.selected + 1) + '/' + tile.members.length + '</span>' +
        '<button type="button" class="mac-control" aria-label="Next account" data-action="next-account">›</button>'
      : "";
    const edit = editing
      ? '<button type="button" class="mac-style-button" data-action="icon">Icon</button>' +
        '<button type="button" class="mac-style-button" data-action="move">Move</button>' +
        (tile.members.length > 1 ? '<button type="button" class="mac-style-button" data-action="ungroup">Ungroup</button>' : "")
      : "";
    return '<article class="mac-card" data-tile="' + index + '"><div class="mac-card-head">' + icon +
      '<strong>' + profile.provider + '</strong><small>' + profile.detail + '</small></div>' +
      '<div class="mac-windows' + (profile.windows.length === 1 ? " single" : "") + '">' + windows + '</div>' +
      '<div class="mac-card-footer">' + footer + edit + '</div></article>';
  }).join("");
}

function selectColumns(value) {
  columns = value;
  clearTimeout(columnTimer);
  setPressed("button[data-columns]", String(columns), "columns");
  const resize = () => {
    popover.dataset.columns = String(columns);
    renderCards();
  };
  if (reducedMotion.matches) resize();
  else columnTimer = setTimeout(resize, 120);
}

function setEditing(active) {
  editing = active;
  arrange.hidden = !active;
  popover.classList.toggle("is-arranging", active);
  stackPicker.hidden = true;
  showSettings();
  renderCards();
}

function openDemo(mode) {
  if (!demo.open) demo.showModal();
  showPanel(true);
  if (mode === "health") showDisclosure("health", true);
  if (mode === "appearance") showSettings("appearance");
  if (mode === "costs") showDisclosure("costs", true);
  if (mode === "accounts") tell("Use the arrows on a grouped tile to see another account.");
}

for (const link of document.querySelectorAll("[data-open-demo], [data-demo-link]")) {
  link.addEventListener("click", (event) => {
    event.preventDefault();
    openDemo(link.dataset.demoLink);
  });
}
if (location.hash === "#demo") openDemo();
demo.addEventListener("close", () => {
  if (location.hash === "#demo") history.replaceState(null, "", location.pathname + location.search);
});
demo.addEventListener("click", (event) => {
  const button = event.target.closest("button");
  if (!button || !demo.contains(button)) return;
  const { action, appTheme: theme, tint: color, columns: count } = button.dataset;
  if (theme) { appTheme = theme; applyAppTheme(); return; }
  if (color) { tint = color; applyAppTheme(); setPressed("[data-tint]", tint, "tint"); return; }
  if (count) { selectColumns(Number(count)); return; }
  const card = button.closest("[data-tile]");
  const index = card ? Number(card.dataset.tile) : null;
  const tile = index === null ? null : tiles[index];

  switch (action) {
    case "close-demo": demo.close(); break;
    case "panel":
      showPanel(popover.hidden);
      showSettings();
      break;
    case "settings": showSettings(settings.hidden ? "general" : ""); break;
    case "appearance": showSettings("appearance"); break;
    case "settings-back": showSettings("general"); break;
    case "arrange": setEditing(true); break;
    case "done": setEditing(false); break;
    case "reset": tiles = initialTiles(); renderCards(); break;
    case "quit": showSettings(); showPanel(false); break;
    case "check-updates": showSettings(); tell("The live app checks GitHub for updates. This is a website demo."); break;
    case "health": showDisclosure("health", demo.querySelector("#demo-health").hidden); break;
    case "costs": showDisclosure("costs", demo.querySelector("#demo-costs").hidden); break;
    case "projects": showDisclosure("projects", demo.querySelector("#demo-projects").hidden); break;
    case "refresh": {
      refreshCount += 1;
      const time = "09:" + String(41 + refreshCount % 19).padStart(2, "0");
      demo.querySelector("[data-updated]").textContent = "Updated " + time;
      demo.querySelector("[data-clock]").textContent = time;
      if (!reducedMotion.matches) button.querySelector("svg").animate(
        [{ transform: "rotate(0deg)" }, { transform: "rotate(360deg)" }], { duration: 300 },
      );
      break;
    }
    case "previous-account":
    case "next-account":
      tile.selected = (tile.selected + tile.members.length + (action === "next-account" ? 1 : -1)) % tile.members.length;
      renderCards();
      grid.querySelector('[data-tile="' + index + '"] [data-action="' + action + '"]').focus();
      break;
    case "exact-reset": {
      const label = button.querySelector("small");
      const exact = label.textContent === "Resets in";
      label.textContent = exact ? "Local time" : "Resets in";
      const reset = profiles[tile.members[tile.selected]].windows[Number(button.dataset.window)][2];
      button.querySelector("b").textContent = exact ? sampleResetTime(reset) : reset;
      break;
    }
    case "move": {
      const destination = index === 0 ? tiles.length - 1 : index - 1;
      [tiles[destination], tiles[index]] = [tiles[index], tiles[destination]];
      renderCards();
      const target = grid.querySelector('[data-tile="' + destination + '"]');
      target.querySelector('[data-action="move"]').focus();
      if (!reducedMotion.matches) target.animate(
        [{ opacity: .65, transform: "translateX(6px)" }, { opacity: 1, transform: "translateX(0)" }], { duration: 190 },
      );
      break;
    }
    case "icon": {
      const key = tile.members[tile.selected];
      if (customIcons.has(key)) customIcons.delete(key);
      else customIcons.add(key);
      renderCards();
      break;
    }
    case "stack":
      demo.querySelector("[data-stack-choices]").innerHTML = tiles.map((choice, i) => {
        if (choice.members.length !== 1) return "";
        const profile = profiles[choice.members[0]];
        return '<label><input type="checkbox" value="' + i + '"> ' + profile.provider + " " + profile.detail + "</label>";
      }).join("");
      stackPicker.hidden = false;
      break;
    case "apply-stack": {
      const selected = [...stackPicker.querySelectorAll("input:checked")].map((input) => Number(input.value));
      if (selected.length < 2) { tell("Select at least two tiles to create a stack."); break; }
      tiles[selected[0]] = { members: selected.flatMap((i) => tiles[i].members), selected: 0 };
      tiles = tiles.filter((_, i) => i === selected[0] || !selected.includes(i));
      stackPicker.hidden = true;
      tell("");
      renderCards();
      break;
    }
    case "cancel-stack": stackPicker.hidden = true; break;
    case "ungroup":
      tiles.splice(index, 1, ...tile.members.map((member) => ({ members: [member], selected: 0 })));
      renderCards();
      break;
  }
});

demo.querySelector("[data-glass]").addEventListener("input", (event) => {
  desktop.style.setProperty("--glass", Number(event.target.value) / 100);
  demo.querySelector("[data-glass-value]").textContent = event.target.value + "%";
});
renderCards();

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
    // The links and maintainer remain visible when the GitHub API is unreachable.
  }
}
showGitHubProject();
