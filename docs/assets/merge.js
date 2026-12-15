// Lovable-style motion for the Sigmārium page. The live demo itself stays in site.js.
(() => {
  const root = document.documentElement;
  const reduce = window.matchMedia("(prefers-reduced-motion: reduce)").matches;

  // Scroll reveals: content stays visible if this script never runs.
  const items = document.querySelectorAll(".reveal");
  if (!reduce && "IntersectionObserver" in window) {
    root.classList.add("js-ready");
    const seen = new IntersectionObserver((entries) => {
      for (const entry of entries) {
        if (!entry.isIntersecting) continue;
        entry.target.classList.add("is-visible");
        seen.unobserve(entry.target);
      }
    }, { rootMargin: "0px 0px -12% 0px" });
    items.forEach((item) => seen.observe(item));
  } else {
    items.forEach((item) => item.classList.add("is-visible"));
  }

  // "Try … in the demo" lights up the demo when it arrives.
  const demo = document.getElementById("demo");
  document.querySelectorAll("[data-try-feature]").forEach((link) => {
    link.addEventListener("click", () => {
      if (!demo || reduce) return;
      window.setTimeout(() => {
        demo.classList.remove("spotlight");
        void demo.offsetWidth;
        demo.classList.add("spotlight");
      }, 450);
    });
  });
})();

// Install: switch between the Terminal commands and the assistant prompt.
(() => {
  const tabs = [...document.querySelectorAll(".install-tabs [role=tab]")];
  const status = document.getElementById("copy-status");
  function select(tab) {
    for (const t of tabs) {
      const on = t === tab;
      t.setAttribute("aria-selected", String(on));
      t.tabIndex = on ? 0 : -1;
      document.getElementById(t.getAttribute("aria-controls")).hidden = !on;
    }
    if (status) status.textContent = "";
  }
  tabs.forEach((tab, i) => {
    tab.addEventListener("click", () => select(tab));
    tab.addEventListener("keydown", (event) => {
      if (event.key !== "ArrowRight" && event.key !== "ArrowLeft") return;
      const next = tabs[(i + (event.key === "ArrowRight" ? 1 : tabs.length - 1)) % tabs.length];
      select(next);
      next.focus();
    });
  });
})();

// Hero: the Sigmārium panel starts closed, a pointer clicks Σ and it drops open.
(() => {
  const demoBox = document.getElementById("demo");
  const pop = document.getElementById("demo-popover");
  const sigma = demoBox && demoBox.querySelector('[data-action="panel"]');
  const cursor = demoBox && demoBox.querySelector(".demo-cursor");
  if (!demoBox || !pop || !sigma || typeof showPanel !== "function") return;
  const reduce = window.matchMedia("(prefers-reduced-motion: reduce)").matches;

  const sync = () => {
    const open = !pop.hidden;
    demoBox.classList.toggle("is-open", open);
    demoBox.classList.toggle("is-closed", !open);
  };
  new MutationObserver(sync).observe(pop, { attributes: true, attributeFilter: ["hidden"] });

  function open() {
    pop.classList.remove("is-dropping");
    void pop.offsetWidth;
    showPanel(true);
    pop.classList.add("is-dropping");
    window.setTimeout(() => pop.classList.remove("is-dropping"), 1600);
  }
  // Any real click on Σ replays the drop.
  demoBox.addEventListener("click", (event) => {
    if (!event.target.closest('[data-action="panel"]') || pop.hidden) return;
    pop.classList.remove("is-dropping");
    void pop.offsetWidth;
    pop.classList.add("is-dropping");
    window.setTimeout(() => pop.classList.remove("is-dropping"), 1600);
  });

  if (reduce) { sync(); return; }
  showPanel(false);
  sync();

  let started = false;
  function play() {
    if (started) return;
    started = true;
    const box = demoBox.getBoundingClientRect();
    const target = sigma.getBoundingClientRect();
    const place = (x, y) => {
      const at = `translate(${x}px, ${y}px)`;
      cursor.style.setProperty("--cursor-at", at);
      cursor.style.transform = at;
    };
    place(box.width * 0.42, box.height * 0.55);
    cursor.style.transition = "none";
    void cursor.offsetWidth;
    cursor.style.transition = "";
    cursor.style.opacity = "1";
    sigma.classList.add("is-hinted");
    window.setTimeout(() => place(target.left - box.left + target.width / 2 - 4, target.top - box.top + target.height / 2 - 3), 250);
    window.setTimeout(() => {
      cursor.classList.add("is-clicking");
      if (pop.hidden) open();
    }, 1350);
    window.setTimeout(() => {
      cursor.style.opacity = "0";
      sigma.classList.remove("is-hinted");
    }, 2100);
  }
  sigma.addEventListener("click", () => { started = true; cursor.style.opacity = "0"; }, { capture: true });
  const watch = new IntersectionObserver((entries) => {
    if (entries.some((e) => e.isIntersecting)) {
      watch.disconnect();
      window.setTimeout(play, 700);
    }
  }, { threshold: 0.35 });
  watch.observe(demoBox);
})();
