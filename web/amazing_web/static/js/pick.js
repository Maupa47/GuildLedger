// A search box that offers matches from the server and puts the chosen id into a hidden field.
document.addEventListener("DOMContentLoaded", () => {
  for (const box of document.querySelectorAll("[data-pick]")) {
    const input = box.querySelector("input[type=search]"), hidden = box.querySelector("input[type=hidden]"), list = box.querySelector(".pick-list");
    let timer, seq = 0;
    input.addEventListener("input", () => {
      hidden.value = ""; clearTimeout(timer);
      timer = setTimeout(() => {
        const mine = ++seq;
        fetch(box.dataset.pick + "?q=" + encodeURIComponent(input.value)).then(r => r.json()).then(rows => {
          if (mine !== seq) return;
          list.replaceChildren(...rows.map(r => {
            const li = document.createElement("li"), b = document.createElement("button"), s = document.createElement("small");
            b.type = "button"; b.textContent = r.name; b.className = r.q ? "item q-" + r.q : "";
            s.textContent = [r.slot, r.ilvl && "ilvl " + r.ilvl, r.note].filter(Boolean).join(" · "); s.className = "dim";
            b.append(s); b.addEventListener("click", () => { hidden.value = r.id; input.value = r.name; list.hidden = true; });
            li.append(b); return li;
          }));
          list.hidden = !rows.length;
        }).catch(() => {});
      }, 140);
    });
    document.addEventListener("click", e => { if (!box.contains(e.target)) list.hidden = true; });
  }
});
