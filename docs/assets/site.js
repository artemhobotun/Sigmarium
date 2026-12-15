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
  claude2: { provider: "Claude", detail: "2", icon: "claude", windows: [["Session", 87, "7:30 PM"], ["Week", 71, "5d"]] },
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
// Tile icons, as in the app: the service logo, or the logo recoloured in one of eight system tints.
const iconTints = {
  orange: ["Orange", "#ff9f0a"], green: ["Green", "#30d158"], cyan: ["Cyan", "#64d2ff"], blue: ["Blue", "#0a84ff"],
  indigo: ["Indigo", "#5e5ce6"], purple: ["Purple", "#bf5af2"], pink: ["Pink", "#ff375f"], gray: ["Gray", "#8e8e93"],
};
const defaultIcons = { claude2: "green", codex: "blue", codex2: "blue", codex3: "blue", business: "blue" };

function tileBadge(logo, style) {
  const src = "assets/logo-" + logo + ".png";
  const tint = iconTints[style];
  const href = new URL(src, document.baseURI).href;
  const paint = tint ? ' is-tinted" style="--tint:' + tint[1] + ";--logo:url(&quot;" + href + '&quot;)"' : '"';
  return '<span class="tile-badge' + paint + '><img src="' + src + '" alt=""></span>';
}

function iconPickerMarkup(logo, defaultStyle, current) {
  const options = ["original", ...Object.keys(iconTints)].map((style) => {
    const title = style === "original" ? "Default icon" : iconTints[style][0];
    return '<button type="button" data-icon-style="' + style + '" aria-pressed="' + String(style === current) +
      '" aria-label="' + title + '" title="' + title + '">' +
      tileBadge(logo, style === "original" ? defaultStyle : style) + "</button>";
  }).join("");
  return '<div class="mac-icon-picker" role="group" aria-label="Tile icon"><strong>Service icon</strong>' +
    '<div class="icon-options">' + options + "</div></div>";
}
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
  const systemTheme = siteTheme;
  desktop.dataset.theme = appTheme === "system" ? systemTheme : appTheme;
  desktop.style.setProperty("--tint-color", tint);
  desktop.style.setProperty("--slider-color", appTheme === "custom" ? "var(--tint-color)" : "var(--mac-muted)");
  tintSettings.hidden = appTheme !== "custom";
  customTint.value = tint;
  setPressed("[data-tint]", tint, "tint");
  setPressed("[data-app-theme]", appTheme, "appTheme");
  const sample = featureArt.firstElementChild;
  if (sample && sample.dataset.system === "true") sample.dataset.theme = siteTheme;
  if (sample && activeFeature !== "appearance" && sample.classList.contains("mac-desktop")) {
    sample.dataset.theme = desktop.dataset.theme;
    sample.style.setProperty("--tint-color", tint);
  }
}

function setSiteTheme(theme) {
  siteTheme = theme;
  document.documentElement.dataset.siteTheme = theme;
  themeButton.setAttribute("aria-label", "Switch site to " + (theme === "dark" ? "light" : "dark") + " theme");
  try { localStorage.setItem("sigmarium-site-theme", theme); } catch {}
  applyAppTheme();
}

try { siteTheme = localStorage.getItem("sigmarium-site-theme") === "light" ? "light" : "dark"; } catch {}
setSiteTheme(siteTheme);
applyAppTheme();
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
  const clock = duration.match(/^(\d{1,2}:\d{2}) (AM|PM)$/);
  if (clock) {
    const [hours, minutes] = clock[1].split(":").map(Number);
    return "10 Dec, " + String((hours % 12) + (clock[2] === "PM" ? 12 : 0)).padStart(2, "0") + ":" + String(minutes).padStart(2, "0");
  }
  const minutes = [...duration.matchAll(/(\d+)([dhm])/g)]
    .reduce((sum, [, value, unit]) => sum + Number(value) * ({ d: 1440, h: 60, m: 1 })[unit], 0);
  const moment = new Date(Date.UTC(2026, 11, 10, 2, 28 + minutes));
  return new Intl.DateTimeFormat("en-GB", {
    day: "numeric", month: "short", hour: "2-digit", minute: "2-digit", timeZone: "UTC",
  }).format(moment);
}

function showResetDate(button, exact) {
  const tileIndex = Number(button.closest("[data-tile]").dataset.tile);
  const tile = tiles[tileIndex];
  const reset = profiles[tile.members[tile.selected]].windows[Number(button.dataset.window)][2];
  button.classList.toggle("is-exact", exact);
  button.querySelector("small").textContent = exact ? "Resets" : "Resets in";
  button.querySelector("b").textContent = exact ? sampleResetTime(reset) : reset;
}

grid.addEventListener("mouseover", (event) => {
  const button = event.target.closest(".mac-reset");
  if (button && !button.contains(event.relatedTarget)) showResetDate(button, true);
});
grid.addEventListener("mouseout", (event) => {
  const button = event.target.closest(".mac-reset");
  if (button && !button.contains(event.relatedTarget)) showResetDate(button, button.dataset.pinned === "true");
});

let refreshMinute = 28;
function refreshSample(button, costs) {
  // Sample time: the demo clock reads 02:28, each refresh moves a minute on.
  refreshMinute = Math.min(refreshMinute + 1, 59);
  const time = "02:" + String(refreshMinute).padStart(2, "0");
  for (const clock of demo.querySelectorAll(".mac-menu time")) clock.textContent = time;
  const target = costs ? demo.querySelector(".cost-updated time") : demo.querySelector(".mac-updated time");
  target.textContent = time;
  announce.textContent = costs ? "Sample costs refreshed." : "Sample quotas refreshed.";
  button.classList.remove("is-spinning");
  void button.offsetWidth;
  button.classList.add("is-spinning");
  if (!costs) {
    popover.classList.remove("is-refreshing");
    void popover.offsetWidth;
    popover.classList.add("is-refreshing");
    setTimeout(() => popover.classList.remove("is-refreshing"), 1400);
  }
  tell(costs ? "Costs updated at " + time + "." : "All quotas updated at " + time + ".");
  setTimeout(() => tell(""), 2200);
}

function renderCards() {
  tileIconPicker = undefined;
  grid.innerHTML = tiles.map((tile, index) => {
    const key = tile.members[tile.selected];
    if (!key) return columns === 3 ? '<div aria-hidden="true"></div>' : "";
    const profile = profiles[key];
    const style = customIcons.get(key) || "original";
    const icon = tileBadge(profile.icon, style === "original" ? defaultIcons[key] : style);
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
  setEditing(mode === "accounts" || mode === "icons");
  tell("");
  if (mode === "accounts") demo.querySelector('[data-action="stack"]').click();
  if (mode === "appearance") showSettings("appearance");
}

function sampleCard(key, position = 0, count = 1) {
  const profile = profiles[key];

  const windows = profile.windows.map(([label, remaining, reset]) => {
    const level = remaining < 20 ? "low" : remaining < 50 ? "mid" : "high";
    return '<div class="mac-window"><span>' + label + '</span><div class="mac-ring" data-level="' + level +
      '" style="--remaining:' + remaining + '"><strong>' + remaining + '<small>%</small></strong></div>' +
      '<button type="button" class="mac-reset" data-relative="' + reset + '" data-exact="' + sampleResetTime(reset) +
      '" aria-label="Show exact reset time"><small>Resets in</small><b>' + reset + '</b></button></div>';
  }).join("");
  const footer = count > 1
    ? '<button type="button" class="mac-control" data-step-by="-1" aria-label="Previous account">‹</button><span>' +
      (position + 1) + '/' + count + '</span><button type="button" class="mac-control" data-step-by="1" aria-label="Next account">›</button>'
    : "";
  return '<article class="mac-card"><div class="mac-card-head">' + tileBadge(profile.icon, defaultIcons[key]) + '<strong>' + profile.provider + '</strong><small>' + profile.detail + '</small></div>' +
    '<div class="mac-windows' + (profile.windows.length === 1 ? " single" : "") + '">' + windows + '</div>' +
    '<div class="mac-card-footer"><span class="card-note"></span>' + footer + '</div></article>';
}

// A copy of one part of the demo, without its ids.
function demoPart(selector) {
  const part = demo.querySelector(selector).cloneNode(true);
  for (const el of [part, ...part.querySelectorAll("[id]")]) el.removeAttribute("id");
  for (const el of part.querySelectorAll("[aria-controls]")) el.removeAttribute("aria-controls");
  return part;
}

let featureTimer;

// Each scene: build(sample) adds the parts, steps[] are the states autoplay walks through,
// show(sample, step) applies one, and clicks inside the preview stop autoplay and drive it by hand.
const featureScenes = {
  quotas: {
    steps: ["Session limits count down, weekly ones show the date", "Every timer as time left: hover one to see its date"],
    build(sample, panel) {
      panel.innerHTML = '<div class="sample-grid">' + sampleCard("claude") + sampleCard("codex3") + "</div>";
      panel.addEventListener("mouseover", (event) => {
        const reset = event.target.closest(".mac-reset");
        if (reset && !reset.contains(event.relatedTarget)) setReset(reset, !reset.dataset.auto || reset.dataset.auto === "false");
      });
      panel.addEventListener("mouseout", (event) => {
        const reset = event.target.closest(".mac-reset");
        if (reset && !reset.contains(event.relatedTarget)) setReset(reset, reset.dataset.auto === "true");
      });
    },
    show(sample, step) {
      for (const reset of sample.querySelectorAll(".mac-reset")) {
        const exact = step === 0 && /d/.test(reset.dataset.relative);
        reset.dataset.auto = String(exact);
        setReset(reset, exact);
      }
    },
    click(sample, target) {
      const reset = target.closest(".mac-reset");
      if (reset) {
        reset.dataset.auto = String(!reset.classList.contains("is-exact"));
        setReset(reset, reset.dataset.auto === "true");
      }
    },
  },
  accounts: {
    steps: ["Codex 3 · Personal", "Codex 3 · Business"],
    build(sample, panel) {
      panel.innerHTML = '<div class="sample-grid"><div class="sample-stack">' + sampleCard("codex3", 0, 2) +
        sampleCard("business", 1, 2) + "</div>" + sampleCard("gemini2") + "</div>";
    },
    show(sample, step) {
      sample.querySelectorAll(".sample-stack > .mac-card").forEach((card, index) => card.classList.toggle("is-on", index === step));
    },
    click(sample, target, scene) {
      const arrow = target.closest("[data-step-by]");
      if (arrow) scene.go((scene.step + Number(arrow.dataset.stepBy) + 2) % 2);
    },
  },
  appearance: {
    steps: ["System: follows the site theme", "Light", "Dark", "Custom tint"],
    build(sample, panel) {
      panel.className = "sample-menu";
      const menu = demoPart(".mac-settings");
      menu.querySelector('[data-settings-page="general"]').remove();
      menu.querySelector('[data-settings-page="appearance"]').hidden = false;
      panel.append(...menu.children);
    },
    show(sample, step) {
      setSampleTheme(sample, ["system", "light", "dark", "custom"][step]);
    },
    click(sample, target, scene) {
      const theme = target.closest("[data-app-theme]");
      if (theme) scene.go(["system", "light", "dark", "custom"].indexOf(theme.dataset.appTheme));
      const swatch = target.closest("[data-tint]");
      if (swatch) {
        sample.style.setProperty("--tint-color", swatch.dataset.tint);
        scene.go(3);
      }
    },
    input(sample, target) {
      if (target.matches("[data-glass]")) {
        sample.style.setProperty("--glass", String(target.value / 100));
        sample.querySelector("[data-glass-value]").textContent = target.value + "%";
      }
      if (target.matches("[data-custom-tint]")) sample.style.setProperty("--tint-color", target.value);
    },
  },
  icons: {
    steps: ["Default icon", "Orange", "Green", "Blue", "Purple", "Pink"],
    styles: ["original", "orange", "green", "blue", "purple", "pink"],
    build(sample, panel) {
      panel.innerHTML = '<div class="sample-grid">' + sampleCard("codex") + sampleCard("claude") + "</div>";
      const badge = panel.querySelector(".mac-card .tile-badge");
      const edit = document.createElement("span");
      edit.className = "mac-icon-edit";
      badge.replaceWith(edit);
      edit.append(badge);
      edit.insertAdjacentHTML("afterend", iconPickerMarkup("codex", defaultIcons.codex, "original"));
    },
    show(sample, step) { setSampleIcon(sample, featureScenes.icons.styles[step]); },
    click(sample, target, scene) {
      const choice = target.closest("[data-icon-style]");
      if (choice) setSampleIcon(sample, choice.dataset.iconStyle);
    },
  },
  costs: {
    steps: ["Estimated API costs by account", "Costs by project, last 30 days"],
    build(sample, panel) {
      const costs = demoPart(".mac-costs");
      costs.querySelector(".mac-cost-heading").setAttribute("aria-expanded", "true");
      costs.querySelector(".mac-cost-heading + div").hidden = false;
      const projects = demoPart(".mac-projects");
      projects.hidden = true;
      panel.append(costs, projects);
    },
    show(sample, step) {
      sample.querySelector(".mac-projects").hidden = step !== 1;
      sample.querySelector(".mac-project-link").setAttribute("aria-expanded", String(step === 1));
    },
    click(sample, target, scene) {
      if (target.closest('[data-action="projects"]')) scene.go(scene.step === 1 ? 0 : 1);
      if (target.closest('[data-action="close-projects"]')) scene.go(0);
    },
  },
};

function setSampleIcon(sample, style) {
  sample.querySelector(".mac-icon-edit").innerHTML = tileBadge("codex", style === "original" ? defaultIcons.codex : style);
  for (const choice of sample.querySelectorAll("[data-icon-style]")) {
    choice.setAttribute("aria-pressed", String(choice.dataset.iconStyle === style));
  }
}

function setSampleTheme(sample, theme) {
  sample.dataset.system = String(theme === "system");
  sample.dataset.theme = theme === "system" ? siteTheme : theme;
  sample.querySelector(".mac-tint-settings").hidden = theme !== "custom";
  for (const button of sample.querySelectorAll("[data-app-theme]")) {
    button.setAttribute("aria-pressed", String(button.dataset.appTheme === theme));
  }
  const tintNow = sample.style.getPropertyValue("--tint-color");
  for (const swatch of sample.querySelectorAll("[data-tint]")) {
    swatch.setAttribute("aria-pressed", String(swatch.dataset.tint === tintNow));
  }
}

function setReset(reset, exact) {
  reset.classList.toggle("is-exact", exact);
  reset.querySelector("small").textContent = exact ? "Resets" : "Resets in";
  reset.querySelector("b").textContent = exact ? reset.dataset.exact : reset.dataset.relative;
}

function showFeature(mode) {
  activeFeature = mode;
  for (const choice of scenarios.querySelectorAll("[data-scenario]")) {
    choice.setAttribute("aria-pressed", String(choice.dataset.scenario === mode));
  }
  const label = scenarios.querySelector('[data-scenario="' + mode + '"] strong').textContent;
  tryFeature.firstChild.textContent = "Try " + label.replace(/\b[A-Z][a-z]+/g, (w) => w.toLowerCase()) + " in the demo ";

  const scene = featureScenes[mode];
  const sample = document.createElement("div");
  sample.className = "feature-sample mac-desktop scene-" + mode;
  sample.dataset.theme = desktop.dataset.theme;
  sample.style.setProperty("--tint-color", tint);
  const panel = document.createElement("div");
  panel.className = "sample-panel";
  const caption = document.createElement("p");
  caption.className = "scene-caption";
  sample.append(panel, caption);
  scene.build(sample, panel);

  const state = {
    step: 0,
    go(step) {
      state.step = step;
      scene.show(sample, step);
      caption.textContent = scene.steps[step];
    },
  };
  state.go(0);
  clearInterval(featureTimer);
  const stop = () => clearInterval(featureTimer);
  let paused = false;
  sample.addEventListener("mouseenter", () => { paused = true; });
  sample.addEventListener("mouseleave", () => { paused = false; });
  sample.addEventListener("pointerdown", stop);
  sample.addEventListener("click", (event) => { stop(); scene.click && scene.click(sample, event.target, state); });
  sample.addEventListener("input", (event) => { stop(); scene.input && scene.input(sample, event.target); });
  featureArt.replaceChildren(sample);
  if (reducedMotion.matches) return;
  featureTimer = setInterval(() => { if (!paused) state.go((state.step + 1) % scene.steps.length); }, 2600);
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
  const card = button.closest("[data-tile]");
  const tile = tiles[Number(card.dataset.tile)];
  const key = tile.members[tile.selected];
  button.insertAdjacentHTML("afterend", iconPickerMarkup(profiles[key].icon, defaultIcons[key], customIcons.get(key) || "original"));
  const picker = button.nextElementSibling;
  button.setAttribute("aria-expanded", "true");
  picker.querySelector('[aria-pressed="true"]').focus({ preventScroll: true });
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
    case "refresh-costs":
    case "refresh":
      refreshSample(button, action === "refresh-costs");
      break;
    case "previous-account":
    case "next-account":
      tile.selected = (tile.selected + tile.members.length + (action === "next-account" ? 1 : -1)) % tile.members.length;
      renderCards();
      grid.querySelector('[data-tile="' + index + '"] [data-action="' + action + '"]').focus();
      break;
    case "exact-reset": {
      button.dataset.pinned = button.dataset.pinned === "true" ? "false" : "true";
      showResetDate(button, button.dataset.pinned === "true");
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

const copyButton = document.querySelector("#copy-install");
let copyTimer;
copyButton.addEventListener("click", async () => {
  const code = document.querySelector(".install-pane:not([hidden]) code");
  const status = document.querySelector("#copy-status");
  try {
    await navigator.clipboard.writeText(code.textContent.trim());
    status.textContent = code.id === "assistant-prompt" ? "Prompt copied." : "Install commands copied.";
    copyButton.classList.remove("is-copied");
    void copyButton.offsetWidth;
    copyButton.classList.add("is-copied");
    copyButton.querySelector(".copy-label").textContent = "Copied";
    clearTimeout(copyTimer);
    copyTimer = setTimeout(() => {
      copyButton.classList.remove("is-copied");
      copyButton.querySelector(".copy-label").textContent = "Copy";
    }, 2000);
  } catch {
    const selection = window.getSelection();
    if (selection) {
      const range = document.createRange();
      range.selectNodeContents(code);
      selection.removeAllRanges();
      selection.addRange(range);
    }
    status.textContent = "Press Command-C to copy the selection.";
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
