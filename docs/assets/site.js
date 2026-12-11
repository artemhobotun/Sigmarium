const demo = document.querySelector("#demo");
const desktop = demo.querySelector(".mac-desktop");
const popover = demo.querySelector("#demo-popover");
const grid = demo.querySelector("#demo-cards");
const announce = demo.querySelector("#demo-announcement");
const settings = demo.querySelector("#demo-settings");
const arrange = demo.querySelector("#demo-arrange");
const stackPicker = demo.querySelector("#demo-stack-picker");
const projectWindow = demo.querySelector("#demo-projects");
const scenarios = document.querySelector(".scenarios");
const featureArt = document.querySelector("[data-feature-art]");
const tryFeature = document.querySelector("[data-try-feature]");
const tintSettings = demo.querySelector(".mac-tint-settings");
const tintPresets = demo.querySelector(".mac-tints");
const customTint = demo.querySelector("[data-custom-tint]");
const feedback = demo.querySelector("[data-feedback]");
const themeButton = document.querySelector("[data-site-theme]");
const reducedMotion = matchMedia("(prefers-reduced-motion: reduce)");
const macSystemAppearance = matchMedia("(prefers-color-scheme: dark)");

const profiles = {
  claude: { provider: "Claude", detail: "Main", icon: "claude", windows: [["Session", 91, "3h 30m"], ["Week", 4, "2d 4h"]] },
  claude2: { provider: "Claude", detail: "2", note: "Stale data", icon: "claude", windows: [["Session", 87, "7:30 PM"], ["Week", 71, "5d"]] },
  gemini: { provider: "Antigravity", detail: "", icon: "antigravity", windows: [["Gemini · Week", 44, "5d 20h"]] },
  codex: { provider: "Codex", detail: "Main", active: true, icon: "codex", windows: [["Session", 100, "5h"], ["Week", 0, "2d 22h"]] },
  codex2: { provider: "Codex", detail: "2", icon: "codex", windows: [["Week", 67, "4d 2h"]] },
  codex3: { provider: "Codex", detail: "3 · Personal", active: true, icon: "codex", windows: [["Session", 75, "4h"], ["Week", 61, "4d 2h"]] },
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
let columns = matchMedia("(max-width: 520px)").matches ? 2 : 3;
popover.dataset.columns = String(columns);
setPressed("button[data-columns]", String(columns), "columns");
let columnTimer;
let editing = false;
let refreshCount = 0;
let appTheme = "system";
let tint = "#53699a";
let activeFeature = "quotas";
const backgroundTints = [
  ["Slate", "#616975"], ["Blue", "#53699a"], ["Teal", "#347b78"],
  ["Olive", "#657c46"], ["Purple", "#866b9b"], ["Copper", "#9a6954"],
];
tintPresets.innerHTML = backgroundTints.map(([label, color]) =>
  '<button type="button" data-tint="' + color + '" style="--swatch:' + color +
  '" aria-label="' + label + '" title="' + label + '" aria-pressed="false"></button>',
).join("");
let siteTheme = "dark";
const customIcons = new Map();
let pointerDrag;
let tileIconPicker;

function setPressed(selector, value, property) {
  for (const button of demo.querySelectorAll(selector)) {
    button.setAttribute("aria-pressed", String(button.dataset[property] === value));
  }
}

function applyAppTheme() {
  const systemTheme = macSystemAppearance.matches ? "dark" : "light";
  desktop.dataset.theme = appTheme === "system" ? systemTheme : appTheme;
  desktop.style.setProperty("--tint-color", tint);
  desktop.style.setProperty("--slider-color", appTheme === "custom" ? "var(--tint-color)" : "var(--mac-muted)");
  tintSettings.hidden = appTheme !== "custom";
  customTint.value = tint;
  setPressed("[data-tint]", tint, "tint");
  setPressed("[data-app-theme]", appTheme, "appTheme");
  const sample = featureArt.firstElementChild;
  if (sample && activeFeature !== "appearance") {
    sample.dataset.theme = desktop.dataset.theme;
    sample.style.setProperty("--tint-color", tint);
  }
}

function setSiteTheme(theme) {
  siteTheme = theme;
  document.documentElement.dataset.siteTheme = theme;
  themeButton.setAttribute("aria-label", "Switch site to " + (theme === "dark" ? "light" : "dark") + " theme");
  themeButton.firstElementChild.textContent = theme === "dark" ? "☀" : "☾";
  try { localStorage.setItem("sigmarium-site-theme", theme); } catch {}
}

try { siteTheme = localStorage.getItem("sigmarium-site-theme") === "light" ? "light" : "dark"; } catch {}
setSiteTheme(siteTheme);
applyAppTheme();
macSystemAppearance.addEventListener("change", applyAppTheme);
themeButton.addEventListener("click", () => setSiteTheme(siteTheme === "dark" ? "light" : "dark"));

function showPanel(visible) {
  popover.hidden = !visible;
  if (!visible) {
    showDisclosure("projects", false);
    if (editing) setEditing(false);
    else showSettings();
  }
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
  tileIconPicker = undefined;
  grid.innerHTML = tiles.map((tile, index) => {
    const key = tile.members[tile.selected];
    if (!key) return columns === 3 ? '<div aria-hidden="true"></div>' : "";
    const profile = profiles[key];
    const style = customIcons.get(key) || "original";
    const initialStyle = { claude2: "green", codex: "indigo", codex2: "gray", codex3: "blue" }[key] || "original";
    const iconStyle = style === "original" ? initialStyle : style;
    const icon = style === "sigma"
      ? '<span class="mac-card-mark brand-mark" aria-hidden="true"></span>'
      : '<img class="icon-' + iconStyle + '" src="assets/logo-' + profile.icon + '.png" alt="">';
    const cardIcon = editing
      ? '<button type="button" class="mac-control mac-icon-edit" data-action="icon" aria-label="Change ' +
        profile.provider + ' icon" aria-expanded="false">' + icon + '</button>'
      : icon;
    const windows = profile.windows.map(([label, remaining, reset], windowIndex) => {
      const level = remaining < 20 ? "low" : remaining < 50 ? "mid" : "high";
      return '<div class="mac-window"><span>' + label + '</span><div class="mac-ring" data-level="' + level +
        '" style="--remaining:' + remaining + '"><strong>' + remaining + '<small>%</small></strong></div>' +
        '<button type="button" class="mac-reset" data-action="exact-reset" data-window="' + windowIndex +
        '" aria-label="Show exact reset time"><small>Resets in</small><b>' + reset + '</b></button></div>';
    }).join("");
    const footer = tile.members.length > 1
      ? '<button type="button" class="mac-control" aria-label="Previous account" data-action="previous-account">‹</button>' +
        '<span>' + (tile.selected + 1) + '/' + tile.members.length + '</span>' +
        '<button type="button" class="mac-control" aria-label="Next account" data-action="next-account">›</button>'
      : "";
    const edit = editing
      ? '<button type="button" class="mac-style-button mac-drag-handle" data-action="move" aria-label="Move tile earlier or drag to reorder" title="Drag to reorder">⠿</button>' +
        (tile.members.length > 1 ? '<button type="button" class="mac-style-button" data-action="ungroup">Ungroup</button>' : "")
      : "";
    const label = [profile.provider, profile.detail].filter(Boolean).join(" ");
    const active = profile.active
      ? '<span class="mac-account-active" role="img" aria-label="Open in the desktop app" title="Open in the desktop app">★</span>'
      : "";
    return '<article class="mac-card" data-tile="' + index + '" aria-label="' + label + '"><div class="mac-card-head">' + cardIcon +
      '<strong>' + profile.provider + '</strong><small>' + profile.detail + '</small>' + active + '</div>' +
      '<div class="mac-windows' + (profile.windows.length === 1 ? " single" : "") + '">' + windows + '</div>' +
      '<div class="mac-card-footer"><span class="card-note">' + (profile.note || "") + '</span>' + footer + edit + '</div></article>';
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

function showScenario(mode) {
  showPanel(true);
  showDisclosure("projects", false);
  showDisclosure("health", false);
  showDisclosure("costs", mode === "costs");
  setEditing(mode === "accounts" || mode === "appearance");
  tell("");
  if (mode === "accounts") demo.querySelector('[data-action="stack"]').click();
  if (mode === "appearance") showSettings("appearance");
}

function showFeature(mode) {
  activeFeature = mode;
  for (const choice of scenarios.querySelectorAll("[data-scenario]")) {
    choice.setAttribute("aria-pressed", String(choice.dataset.scenario === mode));
  }
  const label = scenarios.querySelector('[data-scenario="' + mode + '"] strong').textContent;
  tryFeature.firstChild.textContent = "Try " + label.toLowerCase() + " in the demo ";
  const sample = document.createElement("div");
  sample.className = "feature-sample mac-desktop";
  sample.dataset.theme = mode === "appearance" ? "custom" : desktop.dataset.theme;
  if (mode !== "appearance") sample.style.setProperty("--tint-color", tint);
  if (mode === "costs") {
    sample.append(demo.querySelector("#demo-costs table").cloneNode(true));
  } else if (mode === "appearance") {
    const panel = settings.querySelector('[data-settings-page="appearance"]').cloneNode(true);
    panel.hidden = false;
    panel.querySelector(".mac-tint-settings").hidden = false;
    panel.querySelector('[data-app-theme="system"]').setAttribute("aria-pressed", "false");
    panel.querySelector('[data-app-theme="custom"]').setAttribute("aria-pressed", "true");
    panel.querySelector(".mac-settings-back").remove();
    sample.append(panel);
  } else {
    const card = (mode === "accounts" && grid.querySelector(".mac-card:has([data-action=next-account])")) ||
      grid.querySelector(".mac-card");
    sample.append(card.cloneNode(true));
  }
  sample.inert = true;
  featureArt.replaceChildren(sample);
}

scenarios.addEventListener("click", (event) => {
  const button = event.target.closest("[data-scenario]");
  if (button) showFeature(button.dataset.scenario);
});

tryFeature.addEventListener("click", () => showScenario(activeFeature));

document.querySelector('nav a[href="#demo"]').addEventListener("click", () => showPanel(true));

function moveTile(index, destination) {
  [tiles[destination], tiles[index]] = [tiles[index], tiles[destination]];
  renderCards();
  grid.querySelector('[data-tile="' + destination + '"] [data-action="move"]').focus({ preventScroll: true });
}

grid.addEventListener("pointerdown", (event) => {
  const handle = event.target.closest(".mac-drag-handle");
  if (!handle || event.button !== 0) return;
  const card = handle.closest("[data-tile]");
  pointerDrag = { handle, card, pointer: event.pointerId, x: event.clientX, y: event.clientY };
  handle.setPointerCapture(event.pointerId);
});

grid.addEventListener("pointermove", (event) => {
  if (pointerDrag?.pointer !== event.pointerId) return;
  if (Math.hypot(event.clientX - pointerDrag.x, event.clientY - pointerDrag.y) < 5 && !pointerDrag.active) return;
  pointerDrag.active = true;
  pointerDrag.card.classList.add("drag-source");
  pointerDrag.target?.classList.remove("drop-target");
  pointerDrag.target = document.elementFromPoint(event.clientX, event.clientY)?.closest("[data-tile]");
  if (pointerDrag.target === pointerDrag.card) pointerDrag.target = null;
  pointerDrag.target?.classList.add("drop-target");
});

function endDrag(event) {
  if (pointerDrag?.pointer !== event.pointerId) return;
  const { active, card, target } = pointerDrag;
  pointerDrag = undefined;
  card.classList.remove("drag-source");
  target?.classList.remove("drop-target");
  if (!active || event.type === "pointercancel") return;
  if (target) moveTile(Number(card.dataset.tile), Number(target.dataset.tile));
  const ignoreReleaseClick = (click) => click.stopImmediatePropagation();
  demo.addEventListener("click", ignoreReleaseClick, { capture: true, once: true });
  setTimeout(() => demo.removeEventListener("click", ignoreReleaseClick, true), 0);
}

grid.addEventListener("pointerup", endDrag);
grid.addEventListener("pointercancel", endDrag);

function showIconPicker(button) {
  const open = tileIconPicker?.previousElementSibling === button;
  tileIconPicker?.previousElementSibling.setAttribute("aria-expanded", "false");
  tileIconPicker?.remove();
  tileIconPicker = undefined;
  if (open) return;
  const picker = document.createElement("div");
  picker.className = "mac-icon-picker";
  picker.setAttribute("role", "group");
  picker.setAttribute("aria-label", "Tile icon");
  const tints = ["orange", "green", "cyan", "blue", "indigo", "purple", "pink", "gray"];
  picker.innerHTML = '<button type="button" data-icon-style="original">Original</button>' +
    '<div class="icon-swatches" role="group" aria-label="Icon colors">' + tints.map((color) => {
      const label = color[0].toUpperCase() + color.slice(1);
      return '<button type="button" data-icon-style="' + color + '" aria-label="' + label +
        '" title="' + label + '"><span class="icon-swatch ' + color + '" aria-hidden="true"></span></button>';
    }).join("") + '</div>' +
    '<button type="button" data-icon-style="sigma"><span class="brand-mark" aria-hidden="true"></span>Sigmārium</button>';
  button.after(picker);
  button.setAttribute("aria-expanded", "true");
  picker.firstElementChild.focus({ preventScroll: true });
  tileIconPicker = picker;
}

demo.addEventListener("click", (event) => {
  const button = event.target.closest("button");
  if (!button || !demo.contains(button)) return;
  const { action, appTheme: theme, tint: color, columns: count } = button.dataset;
  if (theme) { appTheme = theme; applyAppTheme(); return; }
  if (color) { tint = color; applyAppTheme(); return; }
  if (count) { selectColumns(Number(count)); return; }
  const card = button.closest("[data-tile]");
  const index = card ? Number(card.dataset.tile) : null;
  const tile = index === null ? null : tiles[index];

  if (button.dataset.iconStyle && tile) {
    customIcons.set(tile.members[tile.selected], button.dataset.iconStyle);
    renderCards();
    grid.querySelector('[data-tile="' + index + '"] .mac-icon-edit').focus();
    return;
  }

  switch (action) {
    case "panel":
      showPanel(popover.hidden);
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
    case "costs": {
      const opening = demo.querySelector("#demo-costs").hidden;
      showDisclosure("costs", opening);
      if (!opening) showDisclosure("projects", false);
      break;
    }
    case "projects":
      showDisclosure("projects", projectWindow.hidden);
      if (!projectWindow.hidden) {
        projectWindow.querySelector(".project-close").focus({ preventScroll: true });
        projectWindow.scrollIntoView({ block: "nearest" });
      }
      break;
    case "close-projects":
      showDisclosure("projects", false);
      demo.querySelector('[data-action="projects"]').focus({ preventScroll: true });
      break;
    case "refresh-costs": {
      const updated = demo.querySelector("[data-cost-updated]");
      const minutes = Number(updated.textContent.slice(-2));
      updated.textContent = "Updated 09:" + (41 + (minutes - 40) % 19);
      break;
    }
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
      const previous = tiles.findLastIndex((candidate, i) => i < index && candidate.members.length);
      if (previous >= 0) moveTile(index, previous);
      break;
    }
    case "icon": showIconPicker(button); break;
    case "stack":
      demo.querySelector("[data-stack-choices]").innerHTML = tiles.map((choice, i) => {
        if (choice.members.length !== 1) return "";
        const profile = profiles[choice.members[0]];
        return '<label><input type="checkbox" value="' + i + '"> ' + profile.provider + " " + profile.detail + "</label>";
      }).join("");
      demo.querySelector('[data-action="apply-stack"]').disabled = true;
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

stackPicker.addEventListener("change", () => {
  stackPicker.querySelector('[data-action="apply-stack"]').disabled =
    stackPicker.querySelectorAll("input:checked").length < 2;
});

demo.addEventListener("keydown", (event) => {
  if (event.key !== "Escape") return;
  if (!projectWindow.hidden) projectWindow.querySelector(".project-close").click();
  else if (tileIconPicker) tileIconPicker.previousElementSibling.click();
  else if (!settings.hidden) showSettings();
  else if (!stackPicker.hidden) stackPicker.hidden = true;
  else if (editing) setEditing(false);
  else showPanel(false);
});

demo.querySelector("[data-glass]").addEventListener("input", (event) => {
  desktop.style.setProperty("--glass", Number(event.target.value) / 100);
  demo.querySelector("[data-glass-value]").textContent = event.target.value + "%";
});
customTint.addEventListener("input", () => {
  tint = customTint.value;
  applyAppTheme();
});
renderCards();
showFeature(activeFeature);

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
  } catch {
    // The links and maintainer remain visible when the GitHub API is unreachable.
  }
}
showGitHubProject();
