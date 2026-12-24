// Settings: the look changes while you choose, before saving.
document.addEventListener("DOMContentLoaded", () => {
  const form = document.getElementById("lookform");
  if (!form) return;
  const root = document.documentElement;
  let timer;
  const apply = () => {
    const look = form.look.value;
    root.dataset.look = look;
    if (look !== "modern") { root.removeAttribute("style"); return; }
    const p = new URLSearchParams();
    if (form.own_base.checked) p.set("base", form.base.value);
    if (form.own_accent.checked) p.set("accent", form.accent.value);
    fetch("/me/tint?" + p).then(r => r.json()).then(a => { root.setAttribute("style", a.style); }).catch(() => {});
  };
  form.addEventListener("input", e => {
    if (e.target.name === "base") form.own_base.checked = true;
    if (e.target.name === "accent") form.own_accent.checked = true;
    clearTimeout(timer); timer = setTimeout(apply, 60);
  });
});
