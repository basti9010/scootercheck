/**
 * Prove #phone-slot and #wissen-teaser never intersect while scrolling.
 * Usage: node scripts/proof-no-overlap.mjs [url]
 */
import { chromium } from "playwright";

const url = process.argv[2] || "https://tuningscanner.de/scootercheck/?v=proof";

const browser = await chromium.launch({ headless: true });
const page = await browser.newPage({ viewport: { width: 1280, height: 800 } });
await page.goto(url, { waitUntil: "networkidle", timeout: 60000 });
await page.waitForTimeout(600);

const overlaps = await page.evaluate(async () => {
  const phone = document.getElementById("phone-slot");
  const faq = document.getElementById("wissen-teaser");
  if (!phone || !faq) return { error: "missing nodes", hits: [] };

  const hits = [];
  const maxY = Math.max(
    document.documentElement.scrollHeight,
    document.body.scrollHeight
  );
  const step = Math.max(40, Math.floor(window.innerHeight * 0.12));

  const intersect = (a, b) => {
    const pad = 1; // 1px tolerance for subpixel
    return !(
      a.right <= b.left + pad ||
      a.left >= b.right - pad ||
      a.bottom <= b.top + pad ||
      a.top >= b.bottom - pad
    );
  };

  for (let y = 0; y <= maxY; y += step) {
    window.scrollTo(0, y);
    await new Promise((r) => requestAnimationFrame(() => requestAnimationFrame(r)));
    const pr = phone.getBoundingClientRect();
    const fr = faq.getBoundingClientRect();
    const phoneVisible = pr.bottom > 0 && pr.top < window.innerHeight && pr.width > 0;
    const faqVisible = fr.bottom > 0 && fr.top < window.innerHeight && fr.width > 0;
    if (phoneVisible && faqVisible && intersect(pr, fr)) {
      hits.push({
        y,
        phone: { top: pr.top, bottom: pr.bottom, left: pr.left, right: pr.right },
        faq: { top: fr.top, bottom: fr.bottom, left: fr.left, right: fr.right },
      });
    }
  }
  return {
    hits,
    samples: Math.floor(maxY / step) + 1,
    storyZ: getComputedStyle(document.getElementById("scroll-story")).zIndex,
    faqZ: getComputedStyle(faq).zIndex,
  };
});

await browser.close();

if (overlaps.error) {
  console.error("FAIL", overlaps.error);
  process.exit(2);
}

console.log(
  JSON.stringify(
    {
      url,
      samples: overlaps.samples,
      overlapHits: overlaps.hits.length,
      storyZ: overlaps.storyZ,
      faqZ: overlaps.faqZ,
      firstHit: overlaps.hits[0] || null,
      ok: overlaps.hits.length === 0,
    },
    null,
    2
  )
);

process.exit(overlaps.hits.length === 0 ? 0 : 1);
