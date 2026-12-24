// The landing page: slow gold embers over the picture, and numbers that count up.
(() => {
  "use strict";
  const calm = matchMedia("(prefers-reduced-motion: reduce)").matches || document.documentElement.classList.contains("calm");
  document.addEventListener("DOMContentLoaded", () => {
    for (const el of document.querySelectorAll("[data-count]")) {
      const end = +el.dataset.count, t0 = performance.now();
      if (calm || !end) continue;
      const step = t => { const k = Math.min(1, (t - t0) / 1100); el.textContent = Math.round(end * (1 - Math.pow(1 - k, 3))); if (k < 1) requestAnimationFrame(step); };
      requestAnimationFrame(step);
    }
    const cv = document.querySelector(".embers");
    if (!cv || calm) return;
    const ctx = cv.getContext("2d");
    let w = 0, h = 0, parts = [], shown = true;
    const size = () => { const r = cv.getBoundingClientRect(), d = Math.min(devicePixelRatio || 1, 2); w = cv.width = r.width * d; h = cv.height = r.height * d; };
    const spawn = (anywhere) => ({ x: Math.random() * w, y: anywhere ? Math.random() * h : h + 10, r: (Math.random() * 1.6 + .5) * (devicePixelRatio || 1),
      vy: -(Math.random() * .35 + .12), vx: (Math.random() - .5) * .25, a: Math.random() * .6 + .2, p: Math.random() * 6.28 });
    size(); addEventListener("resize", size);
    parts = Array.from({ length: Math.min(70, Math.round(innerWidth / 18)) }, () => spawn(true));
    new IntersectionObserver(e => { shown = e[0].isIntersecting; if (shown) requestAnimationFrame(draw); }).observe(cv);
    function draw(t) {
      if (!shown || document.hidden) return;
      ctx.clearRect(0, 0, w, h);
      for (let i = 0; i < parts.length; i++) {
        const p = parts[i];
        p.y += p.vy * 2; p.x += p.vx + Math.sin(t / 900 + p.p) * .25;
        if (p.y < -10) parts[i] = spawn(false);
        const g = ctx.createRadialGradient(p.x, p.y, 0, p.x, p.y, p.r * 4);
        const flick = p.a * (.7 + .3 * Math.sin(t / 300 + p.p));
        g.addColorStop(0, `rgba(255,220,130,${flick})`); g.addColorStop(1, "rgba(255,160,60,0)");
        ctx.fillStyle = g; ctx.beginPath(); ctx.arc(p.x, p.y, p.r * 4, 0, 6.28); ctx.fill();
      }
      requestAnimationFrame(draw);
    }
    document.addEventListener("visibilitychange", () => { if (!document.hidden) requestAnimationFrame(draw); });
    requestAnimationFrame(draw);
  });
})();
