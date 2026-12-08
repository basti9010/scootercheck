(() => {
  const reduced = matchMedia("(prefers-reduced-motion: reduce)");

  /* ---------- Scroll-story phone zoom ---------- */
  function initScrollStory() {
    const story = document.getElementById("scroll-story");
    const phoneSlot = document.getElementById("phone-slot");
    const copy = document.querySelector("#demo .herotext");
    const progressFill =
      document.querySelector(".webhead .scroll-progress > i") ||
      story?.querySelector(".scroll-progress > i");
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

    const syncHeadOffset = () => {
      const head = document.querySelector(".webhead");
      const h = head ? Math.ceil(head.getBoundingClientRect().height) : 0;
      story.style.setProperty("--sc-head", h + "px");
      document.documentElement.style.setProperty("--sc-head", h + "px");
      return h;
    };

    const measure = () => {
      // Progress runs on the short pin track — FAQ sits right after, no empty gap.
      syncHeadOffset();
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

    // Zoom focus: grow → hold → glide back before sticky ends (layout box can be pushed up).
    const focusFromProgress = (p) => {
      if (!largeMq.matches) {
        if (p <= 0.45) return smo(p / 0.45);
        if (p <= 0.62) return 1;
        return 1 - smo((p - 0.62) / 0.38);
      }
      if (p <= 0.35) return smo(p / 0.35);
      if (p <= 0.55) return 1;
      return 1 - smo((p - 0.55) / 0.45);
    };

    // Desktop: grow to center, then hold. Do not ease pin back to layout X (that slid the phone right).
    const pinFromProgress = (p) => {
      if (!largeMq.matches) return 0;
      if (p <= 0.35) return smo(p / 0.35);
      return 1;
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

    // Following sections use .sc-reveal — don't fight that with inline opacity.
    const paintFollow = () => {
      clearFollowInline();
    };

    const faqEl = document.getElementById("wissen-teaser");

    const paint = (p) => {
      const large = largeMq.matches;
      const vp = viewportSize();
      syncHeadOffset();

      // Mobile: CSS owns layout (phone first, fully visible). Do not pin/scale/translate.
      if (!large) {
        phoneSlot.style.transform = "";
        clearCopyInline();
        paintFollow();
        if (progressFill) progressFill.style.transform = "scaleX(0)";
        story.style.setProperty("--story-p", "0");
        sticky?.style.setProperty("--story-p", "0");
        document.querySelector(".webhead")?.style.setProperty("--story-p", "0");
        story.dataset.storyFocus = "false";
        story.dataset.storyDone = "false";
        return;
      }

      let focus = focusFromProgress(p);
      const grow = pinFromProgress(p);

      // FAQ approaching: unlock vertical center only. Keep horizontal center so the phone
      // scrolls up with sticky push — never slides back right to the layout column first.
      let exit = 0;
      if (faqEl) {
        const fr = faqEl.getBoundingClientRect();
        // Start yielding earlier so Kurz erklärt pushes flush (no orphan gap).
        exit = smo(
          Math.min(1, Math.max(0, (vp.h * 1.05 - fr.top) / Math.max(1, vp.h * 0.55)))
        );
        focus *= 1 - exit * 0.9;
      }
      const pinX = grow;
      const pinY = grow * (1 - exit);
      const pin = Math.max(pinX, pinY);

      story.dataset.storyFocus = pin > 0.55 ? "true" : "false";

      // Measure unscaled layout box (sync clear+apply avoids flicker).
      phoneSlot.style.transform = "translate3d(0,0,0) scale(1)";
      const rect = (device || phoneSlot).getBoundingClientRect();
      const st = safeInset("top");
      const sb = safeInset("bottom");
      const sl = safeInset("left");
      const sr = safeInset("right");

      const head = parseFloat(getComputedStyle(story).getPropertyValue("--sc-head")) || 0;
      const availW = Math.max(1, vp.w - sl - sr - PAD * 2);
      const availH = Math.max(1, vp.h - head - st - sb - PAD * 2);
      const fit = Math.min(availW / Math.max(1, rect.width), availH / Math.max(1, rect.height)) * 0.96;
      // Never zoom past what fits the browser viewport.
      const zoomMax = Math.min(fit, 1.2);
      const zoomMin = Math.min(1, zoomMax);
      const zoom = zoomMin + focus * (Math.max(0, zoomMax - zoomMin));

      if (p <= 0.02) {
        phoneSlot.style.transform = "translate3d(0,0,0) scale(" + zoomMin.toFixed(4) + ")";
        clearCopyInline();
        paintFollow();
        if (progressFill) progressFill.style.transform = "scaleX(0)";
        story.style.setProperty("--story-p", "0");
        sticky?.style.setProperty("--story-p", "0");
        document.querySelector(".webhead")?.style.setProperty("--story-p", "0");
        story.dataset.storyDone = "false";
        return;
      }

      let dx = 0;
      let dy = 0;

      if (large && pin > 0.001) {
        // Desktop: independent X/Y pin — X stays centered through exit; Y yields to sticky push.
        const layoutCX = rect.left + rect.width / 2;
        const layoutCY = rect.top + rect.height / 2;
        const targetCX = vp.ox + sl + (vp.w - sl - sr) / 2;
        const midCY = vp.oy + head + st + (vp.h - head - st - sb) / 2;
        const hw = (rect.width * zoom) / 2;
        const hh = (rect.height * zoom) / 2;
        const minX = vp.ox + sl + PAD + hw;
        const maxX = vp.ox + vp.w - sr - PAD - hw;
        const minY = vp.oy + head + st + PAD + hh;
        const maxY = vp.oy + vp.h - sb - PAD - hh;
        // On FAQ exit, settle toward the sticky bottom so Kurz erklärt pushes flush.
        const bottomCY = maxY;
        const targetCY = midCY + (bottomCY - midCY) * exit;
        dx = (targetCX - layoutCX) * pinX;
        dy = (targetCY - layoutCY) * pinY;

        let cx = layoutCX + dx;
        let cy = layoutCY + dy;
        if (minX <= maxX) cx = Math.min(maxX, Math.max(minX, cx));
        else cx = targetCX;
        if (pinY > 0.001 || exit > 0.001) {
          if (minY <= maxY) cy = Math.min(maxY, Math.max(minY, cy));
          else cy = targetCY;
        }
        dx = cx - layoutCX;
        dy = cy - layoutCY;
      }
      // Mobile: no center slide. Exit = following text pushes sticky up.

      phoneSlot.style.transformOrigin = "center center";
      phoneSlot.style.transform =
        "translate3d(" + dx.toFixed(2) + "px," + dy.toFixed(2) + "px,0) scale(" + zoom.toFixed(4) + ")";

      // Scroll-past: left/top copy rides sticky travel upward while phone stays put.
      const travel = Math.max(1, storyH - viewH);
      const copyY = -p * travel;
      // Keep hero copy until late so mid-scroll isn't an orphan phone on black.
      const copyOpacity = Math.max(0, 1 - smo(Math.min(1, p / 0.72)) * 1.05);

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

      paintFollow();

      if (progressFill) {
        progressFill.style.transform = "scaleX(" + p.toFixed(4) + ")";
      }

      const pStr = p.toFixed(4);
      story.style.setProperty("--story-p", pStr);
      sticky?.style.setProperty("--story-p", pStr);
      document.querySelector(".webhead")?.style.setProperty("--story-p", pStr);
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
      const ease = largeMq.matches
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

  /* ---------- Section reveals ---------- */
  function initReveals() {
    const nodes = [...document.querySelectorAll(".sc-reveal")];
    if (!nodes.length) return;
    if (reduced.matches) {
      nodes.forEach((n) => n.classList.add("is-in"));
      return;
    }
    const io = new IntersectionObserver(
      (entries) => {
        for (const e of entries) {
          if (!e.isIntersecting) continue;
          e.target.classList.add("is-in");
          io.unobserve(e.target);
        }
      },
      { rootMargin: "0px 0px -8% 0px", threshold: 0.12 }
    );
    nodes.forEach((n) => io.observe(n));
  }

  /* ---------- Desktop cursor spotlight ---------- */
  function initSpotlight() {
    const spot = document.getElementById("sc-spotlight");
    if (!spot) return;
    const fine = matchMedia("(hover:hover) and (pointer:fine)");
    const desk = matchMedia("(min-width:900px)");
    if (!fine.matches || !desk.matches || reduced.matches) return;
    let raf = 0;
    let x = innerWidth * 0.5;
    let y = innerHeight * 0.3;
    const paint = () => {
      raf = 0;
      const bg = document.querySelector(".sc-bg");
      if (!bg) return;
      const r = bg.getBoundingClientRect();
      const px = ((x - r.left) / Math.max(1, r.width)) * 100;
      const py = ((y - r.top) / Math.max(1, r.height)) * 100;
      spot.style.setProperty("--spot-x", px.toFixed(2) + "%");
      spot.style.setProperty("--spot-y", py.toFixed(2) + "%");
    };
    addEventListener(
      "pointermove",
      (e) => {
        x = e.clientX;
        y = e.clientY;
        document.body.classList.add("is-spotlit");
        if (!raf) raf = requestAnimationFrame(paint);
      },
      { passive: true }
    );
    addEventListener(
      "pointerleave",
      () => document.body.classList.remove("is-spotlit"),
      { passive: true }
    );
  }

  /* ---------- Soft click (after first gesture) ---------- */
  function initSoftClick() {
    let unlocked = false;
    let ctx = null;
    const unlock = () => {
      unlocked = true;
      removeEventListener("pointerdown", unlock, true);
      removeEventListener("keydown", unlock, true);
    };
    addEventListener("pointerdown", unlock, true);
    addEventListener("keydown", unlock, true);

    const beep = () => {
      if (!unlocked || reduced.matches) return;
      try {
        ctx = ctx || new (window.AudioContext || window.webkitAudioContext)();
        if (ctx.state === "suspended") ctx.resume();
        const t0 = ctx.currentTime;
        const o = ctx.createOscillator();
        const g = ctx.createGain();
        o.type = "sine";
        o.frequency.setValueAtTime(880, t0);
        o.frequency.exponentialRampToValueAtTime(520, t0 + 0.06);
        g.gain.setValueAtTime(0.0001, t0);
        g.gain.exponentialRampToValueAtTime(0.045, t0 + 0.01);
        g.gain.exponentialRampToValueAtTime(0.0001, t0 + 0.09);
        o.connect(g);
        g.connect(ctx.destination);
        o.start(t0);
        o.stop(t0 + 0.1);
      } catch (_) {
        /* ignore audio errors */
      }
    };

    document.addEventListener(
      "click",
      (e) => {
        if (!e.target.closest(".device button, .device .app-row, #tabbar button, #nav-demo, .launch, .sample-link, .cta-row button"))
          return;
        beep();
      },
      true
    );
  }

  /* ---------- Model stage color follow ---------- */
  function sampleTint(img, cb) {
    try {
      const c = document.createElement("canvas");
      const w = (c.width = 24);
      const h = (c.height = 24);
      const g = c.getContext("2d", { willReadFrequently: true });
      if (!g) return cb(null);
      g.drawImage(img, 0, 0, w, h);
      const data = g.getImageData(0, 0, w, h).data;
      let r = 0,
        gre = 0,
        b = 0,
        n = 0;
      for (let i = 0; i < data.length; i += 4) {
        const a = data[i + 3];
        if (a < 40) continue;
        const rr = data[i],
          gg = data[i + 1],
          bb = data[i + 2];
        // skip near-black / near-white
        const max = Math.max(rr, gg, bb);
        const min = Math.min(rr, gg, bb);
        if (max < 28 || min > 230) continue;
        r += rr;
        gre += gg;
        b += bb;
        n++;
      }
      if (!n) return cb(null);
      r = Math.round(r / n);
      gre = Math.round(gre / n);
      b = Math.round(b / n);
      cb(`rgba(${r},${gre},${b},0.2)`);
    } catch (_) {
      cb(null);
    }
  }

  function applyStageTint(stageRoot, img) {
    if (!img) return;
    const run = () =>
      sampleTint(img, (tint) => {
        stageRoot.style.setProperty("--stage-tint", tint || "rgba(107,219,194,.12)");
      });
    if (img.complete && img.naturalWidth) run();
    else img.addEventListener("load", run, { once: true });
  }

  /* Option A: tilted phone at rest → upright + centered on first demo interaction */
  function initDemoStage() {
    const demo = document.getElementById("demo");
    const phoneSlot = document.getElementById("phone-slot");
    if (!demo || !phoneSlot) return;

    const activate = () => {
      if (demo.classList.contains("is-demo-active")) return;
      demo.classList.add("is-demo-active");
    };
    window.__scActivateDemoStage = activate;

    // Capture so we still fire when site-4 assigns onclick handlers later.
    document.addEventListener(
      "click",
      (e) => {
        const t = e.target;
        if (!(t instanceof Element)) return;
        if (
          t.closest(
            "#enlarge, #nav-demo, #phone-slot, #primary, #phone-dialog, [data-sample]"
          )
        ) {
          activate();
        }
      },
      true
    );
    phoneSlot.addEventListener("pointerdown", activate, { passive: true });
  }

  function boot() {
    initScrollStory();
    initDemoStage();
    initModelStage();
    initReveals();
    initSpotlight();
    initSoftClick();
    // No glowing BLE radar/scan chrome — iOS app has a device list + status text only.
  }

  // Hook color-follow into model stage after paint by patching via MutationObserver on active card
  const _initModelStage = initModelStage;
  initModelStage = function () {
    _initModelStage();
    const stageRoot = document.getElementById("model-stage");
    const track = stageRoot?.querySelector(".model-stage-track");
    if (!stageRoot || !track) return;
    const sync = () => {
      const active = track.querySelector('.model-stage-card[data-pos="0"] img');
      applyStageTint(stageRoot, active);
    };
    new MutationObserver(sync).observe(track, {
      attributes: true,
      subtree: true,
      attributeFilter: ["data-pos"],
    });
    sync();
  };

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", boot);
  } else {
    boot();
  }
})();
