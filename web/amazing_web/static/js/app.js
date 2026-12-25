// The website's small script: times in the visitor's clock, menus, the search palette, countdowns.
(() => {
  "use strict";
  const $ = (s, el = document) => el.querySelector(s);
  const $$ = (s, el = document) => [...el.querySelectorAll(s)];
  const csrf = () => $('meta[name="csrf"]')?.content || "";
  window.amz = {
    $, $$, csrf,
    post: (url, data) => fetch(url, { method: "POST", headers: { "Content-Type": "application/json", "X-CSRF": csrf() },
      body: JSON.stringify(data) }).then(r => r.json()),
  };

  // ---- times: the server writes its own clock, the browser shows the visitor's
  const FMT = {
    f: { weekday: "short", day: "numeric", month: "short", year: "numeric", hour: "2-digit", minute: "2-digit" },
    d: { day: "numeric", month: "short", year: "numeric" }, t: { hour: "2-digit", minute: "2-digit" },
    D: { weekday: "long", day: "numeric", month: "long" }, s: { day: "numeric", month: "numeric", hour: "2-digit", minute: "2-digit" },
  };
  function times(root = document) {
    for (const el of $$("time[data-t]", root)) {
      const d = new Date(el.dateTime);
      if (!isNaN(d)) { el.textContent = d.toLocaleString(undefined, FMT[el.dataset.t] || FMT.f); el.title = d.toLocaleString(); }
    }
  }
  amz.times = times;

  function countdowns() {
    const els = $$("[data-countdown]");
    if (!els.length) return;
    const tick = () => {
      for (const el of els) {
        let s = Math.floor(+el.dataset.countdown - Date.now() / 1000);
        if (s <= 0) { el.textContent = el.dataset.done || "now"; continue; }
        const d = Math.floor(s / 86400); s -= d * 86400;
        const h = Math.floor(s / 3600); s -= h * 3600;
        const m = Math.floor(s / 60); s -= m * 60;
        const cell = (n, l) => `<span class="cd"><b>${String(n).padStart(2, "0")}</b><i>${l}</i></span>`;
        el.innerHTML = (d ? cell(d, "days") : "") + cell(h, "hours") + cell(m, "min") + (d ? "" : cell(s, "sec"));
      }
    };
    tick(); setInterval(tick, 1000);
  }

  // ---- menus
  function menus() {
    document.addEventListener("click", e => {
      const b = e.target.closest("[data-menu]");
      for (const m of $$(".menu")) {
        if (b && m.id === b.dataset.menu) { m.hidden = !m.hidden; b.setAttribute("aria-expanded", String(!m.hidden)); }
        else if (!e.target.closest(".menu")) m.hidden = true;
      }
      const r = e.target.closest("[data-rail]");
      if (r) { const open = $("#rail").classList.toggle("open"); r.setAttribute("aria-expanded", String(open)); }
      const cp = e.target.closest("[data-copy]");
      if (cp) { navigator.clipboard?.writeText(cp.dataset.copy).then(() => { const t = cp.textContent; cp.textContent = "Copied"; setTimeout(() => cp.textContent = t, 1500); }); }
      const dlg = e.target.closest("[data-open]");
      if (dlg) $("#" + dlg.dataset.open)?.showModal();
      if (e.target.matches("dialog")) e.target.close();           // a click on the backdrop
      if (e.target.closest("[data-close]")) e.target.closest("dialog")?.close();
      const mv = e.target.closest("[data-move]");            // a list the visitor puts in order (roster columns, Home)
      if (mv) {
        const li = mv.closest("li"), up = mv.dataset.move === "-1";
        const other = up ? li.previousElementSibling : li.nextElementSibling;
        if (other) { other[up ? "before" : "after"](li); mv.focus(); }
      }
    });
    document.addEventListener("submit", e => {
      const msg = e.target.dataset.confirm || e.submitter?.dataset.confirm;
      if (msg && !window.confirm(msg)) e.preventDefault();
    });
    document.addEventListener("change", e => { if (e.target.matches("[data-auto]")) e.target.form?.requestSubmit(); });
    document.addEventListener("input", e => {
      const f = e.target.closest("[data-filter]");
      if (!f) return;
      const q = f.value.trim().toLowerCase();
      for (const row of $$(f.dataset.filter)) row.hidden = q && !row.textContent.toLowerCase().includes(q);
    });
  }

  // ---- a page's own search field shows what it would find while one types (data-suggest = which page)
  function suggest() {
    for (const input of $$("input[data-suggest]")) {
      const list = input.parentElement.querySelector(".pick-list");
      if (!list) continue;
      let at = -1, seq = 0, timer;
      const items = () => $$("li", list);
      const mark = () => items().forEach((li, i) => li.classList.toggle("on", i === at));
      const close = () => { list.hidden = true; at = -1; mark(); };
      const load = () => {
        const mine = ++seq, q = input.value.trim();
        if (q.length < 2) { close(); return; }
        const stream = input.form && input.form.elements.stream ? input.form.elements.stream.value : "";
        fetch("/api/suggest?in=" + encodeURIComponent(input.dataset.suggest) + "&q=" + encodeURIComponent(q) + (stream ? "&stream=" + encodeURIComponent(stream) : ""))
          .then(r => r.ok ? r.json() : []).then(rows => {
            if (mine !== seq) return;
            list.replaceChildren(...rows.map(r => {
              const li = document.createElement("li"), a = document.createElement("a"), span = document.createElement("span"), small = document.createElement("small");
              a.href = r.url; span.textContent = r.title; if (r.cls) span.className = r.cls;
              small.textContent = r.ts ? new Date(r.ts * 1000).toLocaleString(undefined, FMT.s) : r.note || "";   // a time in the visitor's own clock, as everywhere
              small.className = "dim"; a.append(span, small); li.append(a); return li;
            }));
            at = -1; list.hidden = !rows.length;
          }).catch(() => {});
      };
      input.addEventListener("input", () => { clearTimeout(timer); timer = setTimeout(load, 140); });
      input.addEventListener("focus", () => { if (list.children.length && input.value.trim().length >= 2) list.hidden = false; });
      input.addEventListener("keydown", e => {
        if (list.hidden) return;
        const n = items().length;
        if (e.key === "ArrowDown") { e.preventDefault(); at = (at + 1) % n; mark(); }
        else if (e.key === "ArrowUp") { e.preventDefault(); at = (at - 1 + n) % n; mark(); }
        else if (e.key === "Enter" && at >= 0) { e.preventDefault(); items()[at].querySelector("a").click(); }
        else if (e.key === "Escape") { e.preventDefault(); close(); }
      });
      document.addEventListener("click", e => { if (!input.parentElement.contains(e.target)) close(); });
    }
  }

  // ---- the search palette
  function palette() {
    const dlg = $("#palette");
    if (!dlg) return;
    const input = $("input", dlg), list = $("ul", dlg);
    let at = 0, seq = 0, timer;
    const open = () => { dlg.showModal(); input.value = ""; load(""); input.focus(); };
    const mark = () => $$("li", list).forEach((li, i) => li.classList.toggle("on", i === at));
    const load = q => {
      const mine = ++seq;
      fetch("/api/search?q=" + encodeURIComponent(q)).then(r => r.json()).then(rows => {
        if (mine !== seq) return;
        list.replaceChildren(...rows.map(r => {
          const li = document.createElement("li"), a = document.createElement("a"), small = document.createElement("small");
          a.href = r.url; a.textContent = r.title; if (r.cls) a.className = r.cls;
          small.textContent = r.kind; small.className = "dim"; a.append(small); li.append(a); return li;
        }));
        at = 0; mark();
      }).catch(() => {});
    };
    document.addEventListener("keydown", e => {
      if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === "k") { e.preventDefault(); dlg.open ? dlg.close() : open(); }
      else if (e.key === "/" && !dlg.open && !/input|textarea|select/i.test(document.activeElement.tagName)) { e.preventDefault(); open(); }
    });
    for (const b of $$("[data-palette]")) b.addEventListener("click", open);
    input.addEventListener("input", () => { clearTimeout(timer); timer = setTimeout(() => load(input.value), 120); });
    input.addEventListener("keydown", e => {
      const n = list.children.length;
      if (e.key === "ArrowDown") { at = (at + 1) % Math.max(n, 1); mark(); e.preventDefault(); }
      else if (e.key === "ArrowUp") { at = (at - 1 + n) % Math.max(n, 1); mark(); e.preventDefault(); }
      else if (e.key === "Enter") { const a = $("a", list.children[at]); if (a) location.href = a.href; }
      list.children[at]?.scrollIntoView({ block: "nearest" });
    });
  }

  // ---- the bell
  function pulse() {
    const dot = $("[data-unread]");
    if (!dot) return;
    setInterval(() => {
      if (document.hidden) return;
      fetch("/api/pulse").then(r => r.ok ? r.json() : null).then(p => {
        if (!p) return;
        dot.hidden = !p.unread; dot.textContent = p.unread;
      }).catch(() => {});
    }, 60000);
  }

  // ---- pictures: a larger view
  function lightbox() {
    const dlg = $("#lightbox");
    if (!dlg) return;
    document.addEventListener("click", e => {
      const a = e.target.closest("[data-full]");
      if (!a) return;
      e.preventDefault();
      $("img", dlg).src = a.dataset.full; $("figcaption", dlg).textContent = a.dataset.caption || ""; dlg.showModal();
    });
  }

  // ---- the look switch on public pages (signed-in members choose it in their settings)
  function lookSwitch() {
    for (const b of $$("[data-look-set]")) b.addEventListener("click", () => {
      document.documentElement.dataset.look = b.dataset.lookSet;
      document.cookie = "amz_look=" + b.dataset.lookSet + ";path=/;max-age=31536000;samesite=lax";
    });
  }

  document.addEventListener("DOMContentLoaded", () => {
    times(); countdowns(); menus(); palette(); suggest(); pulse(); lightbox(); lookSwitch();
    if ("serviceWorker" in navigator && location.protocol === "https:") navigator.serviceWorker.register("/sw.js").catch(() => {});
  });
})();
