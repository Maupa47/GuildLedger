// Guides: a contents list from the headings, videos that load only on play, a preview while editing.
document.addEventListener("DOMContentLoaded", () => {
  const body = document.getElementById("guide-body"), toc = document.getElementById("toc");
  if (body && toc) {
    const heads = [...body.querySelectorAll("h2")];
    if (heads.length > 2) {
      heads.forEach((h, i) => { h.id = h.id || "s" + i; const li = document.createElement("li"), a = document.createElement("a"); a.href = "#" + h.id; a.textContent = h.textContent; li.append(a); toc.querySelector("ul").append(li); });
      toc.hidden = false;
    }
  }
  document.addEventListener("click", e => {
    const b = e.target.closest("[data-yt]");
    if (b) {
      const f = document.createElement("iframe");
      f.src = "https://www.youtube-nocookie.com/embed/" + encodeURIComponent(b.dataset.yt) + "?autoplay=1";
      f.allow = "autoplay; encrypted-media; picture-in-picture; fullscreen"; f.title = "Video"; f.className = "yt";
      b.replaceWith(f);
    }
    if (e.target.closest("[data-preview]")) {
      const out = document.getElementById("guide-preview");
      window.amz.post("/guides/preview", { body: document.getElementById("guide-src").value }).then(a => { out.innerHTML = a.html; out.hidden = false; out.scrollIntoView({ block: "nearest" }); });
    }
  });
});
