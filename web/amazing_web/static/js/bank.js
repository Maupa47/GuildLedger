// The bank's request dialog: remembers which item was tapped.
document.addEventListener("click", e => {
  const b = e.target.closest(".bankslot[data-item]");
  if (!b) return;
  const d = document.getElementById("req");
  d.querySelector("[name=item]").value = b.dataset.item;
  d.querySelector("[data-req-name]").textContent = b.dataset.name;
  const q = d.querySelector("[name=qty]"); q.max = b.dataset.max; q.value = 1;
});
