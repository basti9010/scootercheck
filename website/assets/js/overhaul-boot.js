
(() => {
  window.__SC_PDF_WORKER_SRC = "assets/js/pdf.worker.min.js";
  // Prefer absolute path under /scootercheck/ when hosted there
  try {
    const base = document.querySelector('link[rel="canonical"]')?.href;
    if (base) {
      window.__SC_PDF_WORKER_SRC = new URL("assets/js/pdf.worker.min.js", base).pathname;
    }
  } catch (_) {}
})();
