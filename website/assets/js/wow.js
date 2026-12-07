(() => {
  const reduced = matchMedia("(prefers-reduced-motion: reduce)");

  /* ---------- Scroll-story phone zoom ---------- */
  function initScrollStory() {
    const story = document.getElementById("scroll-story");
    const phoneSlot = document.getElementById("phone-slot");
    const copy = document.querySelector("#demo .herotext");
    if (!story || !phoneSlot || !copy) return;

    const apply = () => {
      if (reduced.matches) {
        story.style.setProperty("--story-p", "1");
        story.dataset.storyDone = "true";
        copy.style.opacity = "";
        copy.style.transform = "";
        phoneSlot.style.transform = "";
        phoneSlot.style.filter = "";
        return;
      }
      const rect = story.getBoundingClientRect();
      const travel = Math.max(1, rect.height - innerHeight);
      const raw = Math.min(1, Math.max(0, -rect.top / travel));
      story.style.setProperty("--story-p", raw.toFixed(4));
      story.dataset.storyDone = raw > 0.97 ? "true" : "false";

      // 0 → copy dominant; 1 → phone fills focus
      const fade = Math.min(1, raw / 0.55);
      const zoom = 0.86 + raw * 0.28; // 0.86 → 1.14
      const lift = (1 - raw) * 18;
      copy.style.opacity = String(1 - fade * 0.92);
      copy.style.transform = `translateY(${-raw * 28}px) scale(${1 - raw * 0.04})`;
      copy.style.pointerEvents = fade > 0.85 ? "none" : "";
      phoneSlot.style.transform = `translateY(${lift * -0.35}px) scale(${zoom})`;
      phoneSlot.style.filter = `drop-shadow(0 ${12 + raw * 28}px ${24 + raw * 40}px rgba(0,0,0,${0.28 + raw * 0.25}))`;
    };

    let ticking = false;
    const onScroll = () => {
      if (ticking) return;
      ticking = true;
      requestAnimationFrame(() => {
        ticking = false;
        apply();
      });
    };
    addEventListener("scroll", onScroll, { passive: true });
    addEventListener("resize", onScroll, { passive: true });
    reduced.addEventListener("change", apply);
    apply();
  }

  /* ---------- 3D model stage carousel ---------- */
  function initModelStage() {
    const panel = document.getElementById("modelle");
    const grid = panel?.querySelector(".model-grid");
    const stageRoot = document.getElementById("model-stage");
    if (!panel || !grid || !stageRoot) return;

    const articles = [...grid.querySelectorAll("article")];
    if (!articles.length) return;

    const track = stageRoot.querySelector(".model-stage-track");
    const metaTitle = stageRoot.querySelector(".model-stage-meta h3");
    const metaBody = stageRoot.querySelector(".model-stage-meta p");
    const dots = stageRoot.querySelector(".model-stage-dots");
    const prev = stageRoot.querySelector('[data-stage-nav="prev"]');
    const next = stageRoot.querySelector('[data-stage-nav="next"]');
    const countLabel = stageRoot.querySelector("[data-stage-count]");

    const cards = articles.map((article, index) => {
      const img = article.querySelector("img");
      const title = article.querySelector("h3")?.textContent?.trim() || "";
      const body = article.querySelector("p")?.textContent?.trim() || "";
      const btn = document.createElement("button");
      btn.type = "button";
      btn.className = "model-stage-card";
      btn.dataset.index = String(index);
      btn.setAttribute("aria-label", title);
      const clone = img.cloneNode(true);
      clone.loading = "lazy";
      clone.decoding = "async";
      btn.append(clone);
      track.append(btn);

      const dot = document.createElement("button");
      dot.type = "button";
      dot.setAttribute("aria-label", title);
      dot.dataset.index = String(index);
      dots.append(dot);

      return { article, btn, dot, title, body, index };
    });

    let active = 0;
    panel.dataset.stage = "on";

    const visibleCards = () =>
      cards.filter((c) => !c.article.hidden);

    function paint() {
      const vis = visibleCards();
      if (!vis.length) {
        track.style.opacity = "0.35";
        metaTitle.textContent = "Kein Modell";
        metaBody.textContent = "Passe die Suche an, um Modelle auf der Bühne zu sehen.";
        countLabel.textContent = "";
        return;
      }
      track.style.opacity = "1";
      if (!vis.some((c) => c.index === active)) active = vis[0].index;
      const activePos = vis.findIndex((c) => c.index === active);

      cards.forEach((c) => {
        const vIndex = vis.findIndex((x) => x.index === c.index);
        let pos = "far";
        if (vIndex >= 0) {
          const delta = vIndex - activePos;
          if (Math.abs(delta) <= 2) pos = String(delta);
        }
        c.btn.dataset.pos = pos;
        c.btn.hidden = c.article.hidden;
        c.dot.hidden = c.article.hidden;
        c.dot.setAttribute("aria-current", c.index === active ? "true" : "false");
        c.article.classList.toggle("is-stage-active", c.index === active && !c.article.hidden);
      });

      const cur = cards[active];
      metaTitle.textContent = cur.title;
      metaBody.textContent = cur.body;
      countLabel.textContent = `${activePos + 1} / ${vis.length}`;
      prev.disabled = activePos <= 0;
      next.disabled = activePos >= vis.length - 1;
    }

    function go(index) {
      const vis = visibleCards();
      if (!vis.some((c) => c.index === index)) return;
      active = index;
      paint();
    }
    function step(dir) {
      const vis = visibleCards();
      const i = vis.findIndex((c) => c.index === active);
      const nextItem = vis[i + dir];
      if (nextItem) go(nextItem.index);
    }

    prev.addEventListener("click", () => step(-1));
    next.addEventListener("click", () => step(1));
    cards.forEach((c) => {
      c.btn.addEventListener("click", () => go(c.index));
      c.dot.addEventListener("click", () => go(c.index));
      c.article.addEventListener("click", () => go(c.index));
    });

    stageRoot.addEventListener("keydown", (e) => {
      if (e.key === "ArrowLeft") {
        e.preventDefault();
        step(-1);
      }
      if (e.key === "ArrowRight") {
        e.preventDefault();
        step(1);
      }
    });

    // Pointer drag
    let startX = null;
    track.addEventListener("pointerdown", (e) => {
      startX = e.clientX;
      track.setPointerCapture?.(e.pointerId);
    });
    track.addEventListener("pointerup", (e) => {
      if (startX == null) return;
      const dx = e.clientX - startX;
      startX = null;
      if (Math.abs(dx) < 40) return;
      step(dx < 0 ? 1 : -1);
    });

    const input = document.getElementById("model-query");
    if (input) {
      input.addEventListener("input", () => requestAnimationFrame(paint));
    }
    // site-6 filter also mutates hidden — observe
    new MutationObserver(paint).observe(grid, {
      attributes: true,
      subtree: true,
      attributeFilter: ["hidden", "class"],
    });

    paint();
  }

  /* ---------- Cinematic BLE search ---------- */
  function initCinematicSearch() {
    const devices = document.getElementById("devices");
    const phone = document.querySelector(".device");
    if (!devices) return;

    let cinema = document.getElementById("ble-cinema");
    if (!cinema) {
      cinema = document.createElement("div");
      cinema.id = "ble-cinema";
      cinema.className = "ble-cinema";
      cinema.hidden = true;
      cinema.innerHTML =
        '<div class="ble-radar" aria-hidden="true"><span class="ble-radar-core"></span><i></i></div>' +
        '<span class="ble-cinema-label">Bluetooth-Scan · Demo</span>';
      const status = document.getElementById("discovery-status");
      if (status) status.before(cinema);
      else devices.prepend(cinema);
    }

    const sync = () => {
      const searching = !devices.hidden;
      cinema.hidden = !searching;
      phone?.classList.toggle("is-scanning", searching);
    };

    new MutationObserver(sync).observe(devices, {
      attributes: true,
      attributeFilter: ["hidden"],
    });

    // Upgrade device reveal styling when buttons appear
    new MutationObserver((mutations) => {
      for (const m of mutations) {
        const btn = m.target;
        if (!(btn instanceof HTMLElement) || !btn.hasAttribute("data-car")) continue;
        if (m.attributeName === "class" && btn.classList.contains("is-revealing")) {
          btn.classList.remove("is-cinematic-in");
        }
        if (m.attributeName === "hidden" && !btn.hidden && !reduced.matches) {
          btn.classList.add("is-cinematic-in");
        }
      }
    }).observe(devices, {
      attributes: true,
      subtree: true,
      attributeFilter: ["hidden", "class"],
    });

    sync();
  }

  function boot() {
    initScrollStory();
    initModelStage();
    initCinematicSearch();
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", boot);
  } else {
    boot();
  }
})();
