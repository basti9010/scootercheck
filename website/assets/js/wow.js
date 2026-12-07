(() => {
  const reduced = matchMedia("(prefers-reduced-motion: reduce)");

  /* ---------- Scroll-story phone zoom ---------- */
  function initScrollStory() {
    const story = document.getElementById("scroll-story");
    const phoneSlot = document.getElementById("phone-slot");
    const copy = document.querySelector("#demo .herotext");
    const progressFill = story?.querySelector(".scroll-progress > i");
    if (!story || !phoneSlot || !copy) return;

    // Compositor-only props: transform + opacity. No per-frame filter/width.
    phoneSlot.style.willChange = "transform";
    copy.style.willChange = "transform, opacity";
    if (progressFill) progressFill.style.willChange = "transform";

    let target = 0;
    let current = 0;
    let raf = 0;
    let running = false;
    let copyBlocked = false;
    let storyH = 0;
    let viewH = 0;
    let zoomMin = 0.86;
    let zoomMax = 1.14;
    const device = phoneSlot.querySelector(".device");
    const sticky = story.querySelector(".scroll-story-sticky");

    const safeInset = (side) => {
      const probe = getComputedStyle(story).getPropertyValue("--sc-safe-" + side);
      const n = parseFloat(probe);
      return Number.isFinite(n) ? n : 0;
    };

    const measure = () => {
      storyH = story.offsetHeight;
      viewH = visualViewport?.height || innerHeight;
      // Cap zoom so the scaled phone stays inside the safe sticky viewport
      const baseH = device?.offsetHeight || 0;
      const avail =
        (sticky?.clientHeight || viewH) -
        safeInset("top") -
        safeInset("bottom") -
        24;
      if (baseH > 0 && avail > 0) {
        zoomMax = Math.min(1.14, Math.max(0.82, (avail / baseH) * 0.98));
        zoomMin = Math.min(0.86, zoomMax * 0.78);
      } else {
        zoomMin = 0.86;
        zoomMax = 1.14;
      }
    };

    const readTarget = () => {
      if (reduced.matches) return 1;
      const travel = Math.max(1, storyH - viewH);
      const top = story.getBoundingClientRect().top;
      return Math.min(1, Math.max(0, -top / travel));
    };

    const clearCopyInline = () => {
      copy.style.opacity = "";
      copy.style.transform = "";
      copy.style.pointerEvents = "";
      copy.style.visibility = "";
      copy.style.color = "";
      copyBlocked = false;
    };

    const paint = (p) => {
      // Snap ends so scroll-up always restores hero copy (iOS left opacity stuck before).
      if (p <= 0.02) {
        phoneSlot.style.transform =
          "translate3d(0,0,0) scale(" + zoomMin.toFixed(4) + ")";
        clearCopyInline();
        if (progressFill) progressFill.style.transform = "scaleX(0)";
        story.style.setProperty("--story-p", "0");
        story.dataset.storyDone = "false";
        return;
      }

      const fade = Math.min(1, p / 0.55);
      const zoom = zoomMin + p * (zoomMax - zoomMin);
      const lift = (1 - p) * -4;
      const copyY = -p * 28;
      const copyScale = 1 - p * 0.04;
      const copyOpacity = Math.max(0.08, 1 - fade * 0.92);

      phoneSlot.style.transform =
        "translate3d(0," + lift.toFixed(2) + "px,0) scale(" + zoom.toFixed(4) + ")";
      copy.style.opacity = copyOpacity.toFixed(4);
      copy.style.transform =
        "translate3d(0," + copyY.toFixed(2) + "px,0) scale(" + copyScale.toFixed(4) + ")";
      copy.style.visibility = "visible";
      copy.style.color = "#f5f6f7";

      if (progressFill) {
        progressFill.style.transform = "scaleX(" + p.toFixed(4) + ")";
      }

      const block = fade > 0.85;
      if (block !== copyBlocked) {
        copyBlocked = block;
        copy.style.pointerEvents = block ? "none" : "";
      }

      story.style.setProperty("--story-p", p.toFixed(4));
      const done = p > 0.97;
      if ((story.dataset.storyDone === "true") !== done) {
        story.dataset.storyDone = done ? "true" : "false";
      }
    };

    const tick = () => {
      raf = 0;
      if (reduced.matches) {
        current = target = 0;
        paint(0);
        running = false;
        return;
      }

      target = readTarget();
      // Critically-damped-ish lerp — snap when close so scroll-up fully restores copy
      const delta = target - current;
      if (Math.abs(delta) < 0.0008) {
        current = target;
        paint(current);
        running = false;
        return;
      }
      // Faster catch-up toward 0 so hero text doesn't linger faded/black
      const ease = target < current ? 0.34 : 0.22;
      current += delta * ease;
      paint(current);
      running = true;
      raf = requestAnimationFrame(tick);
    };

    const kick = () => {
      if (raf) return;
      raf = requestAnimationFrame(tick);
    };

    const onScroll = () => {
      target = readTarget();
      if (!running) kick();
    };

    const onResize = () => {
      measure();
      current = target = readTarget();
      paint(current);
    };

    const resetReduced = () => {
      cancelAnimationFrame(raf);
      raf = 0;
      running = false;
      phoneSlot.style.willChange = "";
      copy.style.willChange = "";
      if (progressFill) progressFill.style.willChange = "";
      if (reduced.matches) {
        phoneSlot.style.transform = "";
        phoneSlot.style.filter = "";
        clearCopyInline();
        if (progressFill) progressFill.style.transform = "";
        story.style.setProperty("--story-p", "0");
        story.dataset.storyDone = "false";
        return;
      }
      phoneSlot.style.willChange = "transform";
      copy.style.willChange = "transform, opacity";
      if (progressFill) progressFill.style.willChange = "transform";
      measure();
      current = target = readTarget();
      paint(current);
    };

    measure();
    current = target = readTarget();
    paint(current);

    addEventListener("scroll", onScroll, { passive: true });
    addEventListener("resize", onResize, { passive: true });
    visualViewport?.addEventListener("resize", onResize, { passive: true });
    visualViewport?.addEventListener("scroll", onScroll, { passive: true });
    reduced.addEventListener("change", resetReduced);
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

  function boot() {
    initScrollStory();
    initModelStage();
    // No glowing BLE radar/scan chrome — iOS app has a device list + status text only.
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", boot);
  } else {
    boot();
  }
})();
