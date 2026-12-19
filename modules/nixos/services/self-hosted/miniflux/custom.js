(() => {
  "use strict";

  const BAR_ID = "miniflux-reading-progress";
  const REDUCED_MOTION = window.matchMedia("(prefers-reduced-motion: reduce)");
  let bar;
  let fill;
  let article;
  let framePending = false;

  function createBar() {
    bar = document.getElementById(BAR_ID);
    if (bar) {
      fill = bar.firstElementChild;
      return;
    }

    bar = document.createElement("div");
    bar.id = BAR_ID;
    bar.setAttribute("role", "progressbar");
    bar.setAttribute("aria-label", "Article reading progress");
    bar.setAttribute("aria-valuemin", "0");
    bar.setAttribute("aria-valuemax", "100");
    Object.assign(bar.style, {
      position: "fixed",
      inset: "0 0 auto 0",
      width: "100%",
      height: "3px",
      zIndex: "2147483647",
      pointerEvents: "none",
      background: "transparent",
      display: "none",
    });

    fill = document.createElement("div");
    Object.assign(fill.style, {
      width: "0%",
      height: "100%",
      backgroundColor: "var(--modernflux-accent, #cba6f7)",
      transition: REDUCED_MOTION.matches ? "none" : "width 100ms linear",
    });
    bar.appendChild(fill);
    document.body.appendChild(bar);
  }

  function updateProgress() {
    framePending = false;
    const currentArticle = document.querySelector(".entry-content");

    if (currentArticle !== article) {
      article = currentArticle;
      if (fill) fill.style.width = "0%";
    }

    if (!article || !bar || !fill) {
      if (bar) bar.style.display = "none";
      return;
    }

    const articleTop = article.getBoundingClientRect().top + window.scrollY;
    const scrollableDistance = Math.max(0, article.offsetHeight - window.innerHeight);
    const progress = scrollableDistance === 0
      ? 100
      : Math.min(100, Math.max(0, ((window.scrollY - articleTop) / scrollableDistance) * 100));

    bar.style.display = "block";
    fill.style.width = progress.toFixed(2) + "%";
    bar.setAttribute("aria-valuenow", String(Math.round(progress)));
  }

  function scheduleUpdate() {
    if (framePending) return;
    framePending = true;
    window.requestAnimationFrame(updateProgress);
  }

  function initialize() {
    if (!document.body) return;
    createBar();
    article = document.querySelector(".entry-content");
    scheduleUpdate();

    window.addEventListener("scroll", scheduleUpdate, { passive: true });
    window.addEventListener("resize", scheduleUpdate, { passive: true });
    window.addEventListener("popstate", scheduleUpdate);
    window.addEventListener("hashchange", scheduleUpdate);
    new MutationObserver(scheduleUpdate).observe(document.body, {
      childList: true,
      subtree: true,
    });
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", initialize, { once: true });
  } else {
    initialize();
  }
})();
