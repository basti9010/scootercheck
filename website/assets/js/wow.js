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
    let viewW = 0;
    const device = phoneSlot.querySelector(".device");
    const sticky = story.querySelector(".scroll-story-sticky");
    const track = story.querySelector(".scroll-story-track") || story;
    const followBlocks = [
      document.getElementById("wissen-teaser"),
      document.getElementById("entdecken"),
    ].filter(Boolean);
    const largeMq = matchMedia("(min-width: 900px)");
    const PAD = 12;

    const safeInset = (side) => {
      const probe = getComputedStyle(document.documentElement).getPropertyValue(
        "env(safe-area-inset-" + side + ")"
      );
      // env() via getPropertyValue on root may be empty — read from story vars / fallback 0
      const fromStory = getComputedStyle(story).getPropertyValue("--sc-safe-" + side);
      const n = parseFloat(fromStory || probe || "0");
      return Number.isFinite(n) ? n : 0;
    };

    const viewportSize = () => {
      const vv = visualViewport;
      return {
        w: vv?.width || innerWidth,
        h: vv?.height || innerHeight,
        ox: vv?.offsetLeft || 0,
        oy: vv?.offsetTop || 0,
      };
    };

    const measure = () => {
      // Progress runs on the short pin track — FAQ sits right after, no empty gap.
      storyH = track.offsetHeight;
      const vp = viewportSize();
      viewW = vp.w;
      viewH = vp.h;
    };

    const readTarget = () => {
      if (reduced.matches) return 0;
      const travel = Math.max(1, storyH - viewH);
      const top = track.getBoundingClientRect().top;
      return Math.min(1, Math.max(0, -top / travel));
    };

    // smoothstep for clean grow / glide-back
    const smo = (t) => {
      const x = Math.min(1, Math.max(0, t));
      return x * x * (3 - 2 * x);
    };

    // Zoom focus: grow → brief hold → long glide back (scale only).
    // Mobile: mild in-place scale. Desktop translation uses pinFromProgress separately.
    const focusFromProgress = (p) => {
      if (!largeMq.matches) {
        if (p <= 0.5) return smo(p / 0.5);
        if (p <= 0.72) return 1;
        return 1 - smo((p - 0.72) / 0.28);
      }
      if (p <= 0.4) return smo(p / 0.4);
      if (p <= 0.52) return 1;
      // Further scroll glides zoom cleanly back — position stays pinned (see pinFromProgress).
      return 1 - smo((p - 0.52) / 0.48);
    };

    // Desktop only: rise to center, then stay pinned (no slide-down with focus).
    const pinFromProgress = (p) => {
      if (!largeMq.matches) return 0;
      if (p <= 0.4) return smo(p / 0.4);
      return 1;
    };

    // Slow wipe across most of the remaining runway (long track = gradual exit).
    const wipeFromProgress = (p) => {
      if (p <= 0.32) return 0;
      return smo((p - 0.32) / 0.68);
    };

    const clearCopyInline = () => {
      copy.style.opacity = "";
      copy.style.transform = "";
      copy.style.pointerEvents = "";
      copy.style.visibility = "";
      copy.style.color = "";
      copyBlocked = false;
    };

    const clearFollowInline = () => {
      for (const el of followBlocks) {
        el.style.opacity = "";
        el.style.transform = "";
        el.style.willChange = "";
      }
    };

    // Following copy fades in with the wipe / viewport enter (stays hidden under sticky phone).
    const paintFollow = (wipeAmt, vp) => {
      if (reduced.matches) {
        clearFollowInline();
        return;
      }
      for (const el of followBlocks) {
        const r = el.getBoundingClientRect();
        const start = vp.h * 0.92;
        const end = vp.h * 0.4;
        const byScroll = smo(
          Math.min(1, Math.max(0, (start - r.top) / Math.max(1, start - end)))
        );
        // FAQ sits under sticky; fade in with the slow wipe so space never goes empty.
        const t =
          el.id === "wissen-teaser"
            ? Math.max(smo(wipeAmt), byScroll * wipeAmt)
            : Math.max(byScroll, wipeAmt);
        el.style.willChange = "opacity, transform";
        el.style.opacity = t.toFixed(4);
        el.style.transform = "translate3d(0," + ((1 - t) * 24).toFixed(2) + "px,0)";
      }
    };

    const paint = (p) => {
      const large = largeMq.matches;
      const focus = focusFromProgress(p);
      const pin = pinFromProgress(p);
      const wipe = wipeFromProgress(p);
      story.dataset.storyFocus =
        wipe < 0.35 && (large ? pin : focus) > 0.55 ? "true" : "false";

      // Measure unscaled layout box (sync clear+apply avoids flicker).
      phoneSlot.style.transform = "translate3d(0,0,0) scale(1)";
      const rect = (device || phoneSlot).getBoundingClientRect();
      const vp = viewportSize();
      const st = safeInset("top");
      const sb = safeInset("bottom");
      const sl = safeInset("left");
      const sr = safeInset("right");

      const availW = Math.max(1, vp.w - sl - sr - PAD * 2);
      const availH = Math.max(1, vp.h - st - sb - PAD * 2);
      const fit = Math.min(availW / Math.max(1, rect.width), availH / Math.max(1, rect.height)) * 0.96;
      // Never zoom past what fits the browser viewport.
      const zoomMax = Math.min(fit, large ? 1.2 : 1.06);
      const zoomMin = Math.min(1, zoomMax);
      const zoom = zoomMin + focus * (Math.max(0, zoomMax - zoomMin));

      if (p <= 0.02) {
        phoneSlot.style.transform = "translate3d(0,0,0) scale(" + zoomMin.toFixed(4) + ")";
        clearCopyInline();
        paintFollow(0, vp);
        if (progressFill) progressFill.style.transform = "scaleX(0)";
        story.style.setProperty("--story-p", "0");
        story.style.setProperty("--story-wipe", "0");
        story.dataset.storyDone = "false";
        return;
      }

      let dx = 0;
      let dy = 0;

      if (large) {
        // Desktop: pin to viewport center; stay there while zoom glides back (no slide-down).
        const layoutCX = rect.left + rect.width / 2;
        const layoutCY = rect.top + rect.height / 2;
        const targetCX = vp.ox + sl + (vp.w - sl - sr) / 2;
        const targetCY = vp.oy + st + (vp.h - st - sb) / 2;
        dx = (targetCX - layoutCX) * pin;
        dy = (targetCY - layoutCY) * pin;

        // While wiping upward, skip vertical clamp so the phone can leave the viewport.
        if (wipe < 0.02) {
          const hw = (rect.width * zoom) / 2;
          const hh = (rect.height * zoom) / 2;
          let cx = layoutCX + dx;
          let cy = layoutCY + dy;
          const minX = vp.ox + sl + PAD + hw;
          const maxX = vp.ox + vp.w - sr - PAD - hw;
          const minY = vp.oy + st + PAD + hh;
          const maxY = vp.oy + vp.h - sb - PAD - hh;
          if (minX <= maxX) cx = Math.min(maxX, Math.max(minX, cx));
          else cx = targetCX;
          if (minY <= maxY) cy = Math.min(maxY, Math.max(minY, cy));
          else cy = targetCY;
          dx = cx - layoutCX;
          dy = cy - layoutCY;
        }
      }
      // Mobile: no center slide during story — scale in place only (dx/dy stay 0).

      // Gradual wipe — shorter distance + long progress span so it doesn't fly away.
      const wipeY = -wipe * (vp.h * 0.42 + rect.height * 0.2);

      phoneSlot.style.transformOrigin = "center center";
      phoneSlot.style.transform =
        "translate3d(" +
        dx.toFixed(2) +
        "px," +
        (dy + wipeY).toFixed(2) +
        "px,0) scale(" +
        zoom.toFixed(4) +
        ")";

      // Scroll-past: left/top copy rides real sticky travel upward while phone stays put.
      const travel = Math.max(1, storyH - viewH);
      const copyY = -p * travel;
      const copyOpacity = Math.max(0, 1 - smo(Math.min(1, p / 0.42)) * 1.05);

      if (copyOpacity <= 0.02) {
        copy.style.opacity = "0";
        copy.style.visibility = "hidden";
        copy.style.pointerEvents = "none";
        copy.style.transform = "translate3d(0," + copyY.toFixed(2) + "px,0)";
        copyBlocked = true;
      } else {
        copy.style.visibility = "visible";
        copy.style.opacity = copyOpacity.toFixed(4);
        copy.style.transform = "translate3d(0," + copyY.toFixed(2) + "px,0)";
        copy.style.color = "#f5f6f7";
        const block = copyOpacity < 0.2;
        if (block !== copyBlocked) {
          copyBlocked = block;
          copy.style.pointerEvents = block ? "none" : "";
        }
      }

      paintFollow(wipe, vp);

      if (progressFill) {
        progressFill.style.transform = "scaleX(" + p.toFixed(4) + ")";
      }

      story.style.setProperty("--story-p", p.toFixed(4));
      story.style.setProperty("--story-wipe", wipe.toFixed(4));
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
        clearFollowInline();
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
      // Slower lerp while wiping so the phone eases out instead of snapping away.
      const wiping = current > 0.32 || target > 0.32;
      const ease = wiping
        ? target < current
          ? 0.16
          : 0.1
        : largeMq.matches
          ? target < current
            ? 0.28
            : 0.2
          : target < current
            ? 0.34
            : 0.22;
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

    // Scroll until the phone is at the large hold peak (pin/focus ≈ 1).
    const scrollPhoneUntilLarge = () => {
      measure();
      const travel = Math.max(1, storyH - viewH);
      const topDoc = track.getBoundingClientRect().top + (scrollY || pageYOffset);
      // Desktop hold 0.4–0.52; mobile hold 0.5–0.72 — aim mid-hold.
      const peak = largeMq.matches ? 0.46 : 0.6;
      const y = topDoc + travel * peak;
      scrollTo({ top: Math.max(0, y), behavior: reduced.matches ? "auto" : "smooth" });
      target = peak;
      kick();
    };
    window.__scScrollPhoneFocus = scrollPhoneUntilLarge;

    // Click the phone → auto-scroll until large (leave in-app controls alone).
    phoneSlot.addEventListener("click", (e) => {
      if (e.target.closest("button, a, input, label, select, textarea")) return;
      const need = largeMq.matches ? 0.4 : 0.5;
      if (current >= need && readTarget() >= need) return;
      scrollPhoneUntilLarge();
    });

    addEventListener("scroll", onScroll, { passive: true });
    addEventListener("resize", onResize, { passive: true });
    visualViewport?.addEventListener("resize", onResize, { passive: true });
    visualViewport?.addEventListener("scroll", onScroll, { passive: true });
    largeMq.addEventListener("change", onResize);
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
