"""Prove #phone-slot and #wissen-teaser never intersect while scrolling."""
from __future__ import annotations

import json
import sys

from playwright.sync_api import sync_playwright

URL = sys.argv[1] if len(sys.argv) > 1 else "https://tuningscanner.de/scootercheck/?v=proof"


def main() -> int:
    with sync_playwright() as p:
        browser = p.chromium.launch(headless=True)
        page = browser.new_page(viewport={"width": 1280, "height": 800})
        page.goto(URL, wait_until="networkidle", timeout=60000)
        page.wait_for_timeout(700)
        result = page.evaluate(
            """async () => {
  const phone = document.getElementById('phone-slot');
  const faq = document.getElementById('wissen-teaser');
  const story = document.getElementById('scroll-story');
  if (!phone || !faq || !story) return { error: 'missing nodes' };
  const hits = [];
  const maxY = Math.max(document.documentElement.scrollHeight, document.body.scrollHeight);
  const step = Math.max(40, Math.floor(window.innerHeight * 0.12));
  const intersect = (a, b) => {
    const pad = 1;
    return !(a.right <= b.left + pad || a.left >= b.right - pad ||
             a.bottom <= b.top + pad || a.top >= b.bottom - pad);
  };
  for (let y = 0; y <= maxY; y += step) {
    window.scrollTo(0, y);
    await new Promise(r => requestAnimationFrame(() => requestAnimationFrame(r)));
    const pr = phone.getBoundingClientRect();
    const fr = faq.getBoundingClientRect();
    const phoneVisible = pr.bottom > 0 && pr.top < innerHeight && pr.width > 0;
    const faqVisible = fr.bottom > 0 && fr.top < innerHeight && fr.width > 0;
    if (phoneVisible && faqVisible && intersect(pr, fr)) {
      hits.push({ y, phone: {top:pr.top,bottom:pr.bottom}, faq: {top:fr.top,bottom:fr.bottom} });
    }
  }
  return {
    hits,
    samples: Math.floor(maxY / step) + 1,
    storyZ: getComputedStyle(story).zIndex,
    faqZ: getComputedStyle(faq).zIndex,
    stickyGlow: !!document.querySelector('.scroll-story-sticky::before') ||
                getComputedStyle(document.querySelector('.scroll-story-sticky'), '::before').content !== 'none'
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
