"""Prove #phone-slot and #wissen-teaser never intersect while scrolling."""
from __future__ import annotations

import json
import sys

from playwright.sync_api import sync_playwright

URL = sys.argv[1] if len(sys.argv) > 1 else "https://tuningscanner.de/scootercheck/?v=proof"


def main() -> int:
    with sync_playwright() as p:
        browser = p.chromium.launch(headless=True)  # requires: playwright install chromium
        page = browser.new_page(viewport={"width": 1280, "height": 800})
        page.goto(URL, wait_until="networkidle", timeout=60000)
        page.wait_for_timeout(700)
        result = page.evaluate(
            """async () => {
  const phone = document.getElementById('phone-slot');
  const device = phone && phone.querySelector('.device');
  const faq = document.getElementById('wissen-teaser');
  const story = document.getElementById('scroll-story');
  const sticky = document.querySelector('.scroll-story-sticky');
  if (!phone || !faq || !story || !sticky) return { error: 'missing nodes' };
  const hits = [];
  const maxY = Math.max(document.documentElement.scrollHeight, document.body.scrollHeight);
  const step = Math.max(40, Math.floor(window.innerHeight * 0.12));
  const clip = (r, c) => ({
    top: Math.max(r.top, c.top),
    left: Math.max(r.left, c.left),
    bottom: Math.min(r.bottom, c.bottom),
    right: Math.min(r.right, c.right),
  });
  const area = (r) => Math.max(0, r.right - r.left) * Math.max(0, r.bottom - r.top);
  const intersectArea = (a, b) => {
    const r = {
      top: Math.max(a.top, b.top),
      left: Math.max(a.left, b.left),
      bottom: Math.min(a.bottom, b.bottom),
      right: Math.min(a.right, b.right),
    };
    return area(r);
  };
  for (let y = 0; y <= maxY; y += step) {
    window.scrollTo(0, y);
    await new Promise(r => requestAnimationFrame(() => requestAnimationFrame(r)));
    const sr = sticky.getBoundingClientRect();
    const raw = (device || phone).getBoundingClientRect();
    // Sticky overflow:hidden — only the visible clipped phone can overlap FAQ on screen.
    const pr = clip(raw, sr);
    const fr = faq.getBoundingClientRect();
    const phoneVisible = area(pr) > 4;
    const faqVisible = fr.bottom > 0 && fr.top < innerHeight && fr.width > 0;
    const overlapPx = phoneVisible && faqVisible ? intersectArea(pr, fr) : 0;
    if (overlapPx > 8) {
      hits.push({ y, overlapPx, phone: {top:pr.top,bottom:pr.bottom}, faq: {top:fr.top,bottom:fr.bottom} });
    }
  }
  const glow = getComputedStyle(sticky, '::before');
  return {
    hits,
    samples: Math.floor(maxY / step) + 1,
    storyZ: getComputedStyle(story).zIndex,
    faqZ: getComputedStyle(faq).zIndex,
    glowOpacityAtTop: glow.opacity,
    glowContent: glow.content,
  };
}"""
        )
        browser.close()

    if result.get("error"):
        print(json.dumps(result, indent=2))
        return 2

    out = {
        "url": URL,
        "samples": result["samples"],
        "overlapHits": len(result["hits"]),
        "storyZ": result["storyZ"],
        "faqZ": result["faqZ"],
        "firstHit": result["hits"][0] if result["hits"] else None,
        "ok": len(result["hits"]) == 0,
    }
    print(json.dumps(out, indent=2))
    return 0 if out["ok"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
