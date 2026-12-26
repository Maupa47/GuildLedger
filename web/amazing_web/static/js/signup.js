// The raid sign-up, one question at a time (as "My sign-up" in the game): steps for a new one, an overview with the calendar
// for a saved one, a single page behind each "Change". Everything is one form; without this script all of it shows at once,
// and so it does for an officer who corrects somebody's sign-up.
document.addEventListener("DOMContentLoaded", () => {
  "use strict";
  const form = document.getElementById("signup");
  if (!form) return;
  const { $, $$ } = window.amz, el = k => $(`[data-su="${k}"]`, form);
  const DAYS = form.dataset.days.split(","), MAX = +form.dataset.max, STATE = { W: "Want", C: "Can", B: "Backup", N: "No" };
  const ROLE = { T: "Tank", H: "Healer", D: "Damage" }, PRIO = { 1: "first choice", 2: "also good", 3: "only if needed" };
  const pages = $$("[data-step]", form), names = pages.map(p => p.dataset.step), LAST = pages.length;
  const members = new Set($$("#members option", form).map(o => o.value.toLowerCase()));
  const val = name => { const e = form.elements[name]; return e ? e.value || "" : ""; };
  const join = (a, last = " and ") => a.length < 2 ? a.join("") : a.slice(0, -1).join(", ") + last + a[a.length - 1];
  const first = s => s.charAt(0).toUpperCase() + s.slice(1);
  let mode = form.dataset.mode, step = 0, dirty = false;

  // ---- roles: three buttons that count the order, in place of the three lists
  const chars = $$(".su-char", form).map(row => {
    const box = $(".su-roles", row), lists = $$("select", box), prio = $$('input[type="radio"]', row);
    const c = {
      name: box.dataset.name,
      get roles() { return lists.map(l => l.value).filter(Boolean); },
      set roles(r) { lists.forEach((l, i) => { l.value = r[i] || ""; }); },
      get prio() { return prio.length ? +(prio.find(p => p.checked)?.value ?? 0) : 1; },
      set prio(p) { prio.forEach(x => { x.checked = +x.value === p; }); },
    };
    lists.forEach(l => { l.hidden = true; });
    const buttons = Object.entries(ROLE).map(([code, label]) => {
      const b = document.createElement("button");
      b.type = "button"; b.className = "btn"; b.dataset.label = label;
      b.addEventListener("click", () => {
        const had = c.prio ? c.roles : [];
        c.roles = had.includes(code) ? had.filter(r => r !== code) : [...had, code];
        if (!c.prio) c.prio = row === $(".su-char", form) ? 1 : 2;      // a role picked brings the character in
        changed();
      });
      box.append(b);
      return [code, b];
    });
    c.draw = () => buttons.forEach(([code, b]) => {
      const at = c.prio ? c.roles.indexOf(code) : -1;
      b.textContent = at >= 0 && c.roles.length > 1 ? `${at + 1} · ${b.dataset.label}` : b.dataset.label;
      b.classList.toggle("on", at >= 0); b.setAttribute("aria-pressed", at >= 0);
    });
    return c;
  });

  // ---- what a page still needs
  const week = () => DAYS.map((_, i) => val("w" + i));
  const dates = () => $$(".dategrid select", form).filter(s => s.value);
  const NEEDS = {
    role() {
      const on = chars.filter(c => c.prio);
      if (!on.length) return "Pick at least one character to raid with.";
      const open = on.find(c => !c.roles.length);
      if (open) return chars.length > 1 ? `Pick a role for ${open.name}.` : "Pick at least one role.";
      return val("lead") ? "" : "Would you lead a raid? Pick an answer.";
    },
    raids: () => ![10, 20, 40].some(s => form.elements["s" + s].checked) ? "Pick at least one raid." : val("n") ? "" : "Pick how many nights a week.",
    week() { const n = week().filter(w => !w).length; return n === 7 ? "Every day needs an answer." : n ? `${n} day${n > 1 ? "s" : ""} still need${n > 1 ? "" : "s"} an answer.` : ""; },
    dates() {
      if (dates().length > MAX) return `At most ${MAX} dates can differ.`;
      return mode !== "steps" || dates().length || form.elements.same.checked ? "" : 'Set a date that differs, or tick "Nothing is different".';
    },
    group() { const bad = ["b", "b2", "b3"].map(val).map(s => s.trim()).find(s => s && !members.has(s.toLowerCase())); return bad ? `"${bad}" is not on the guild's member list.` : ""; },
  };
  const firstOpen = upto => names.slice(0, upto).findIndex(n => NEEDS[n]());

  // ---- the sign-up in words
  const WORDS = {
    role() {
      const roles = c => first(join(c.roles.map(r => ROLE[r].toLowerCase()), ", then "));
      const out = chars.length > 1 ? chars.filter(c => c.prio).map(c => `${c.name}: ${roles(c)} (${PRIO[c.prio]})`) : [roles(chars[0])];
      const off = chars.filter(c => !c.prio).map(c => c.name);
      if (off.length) out.push("Not raiding: " + off.join(", "));
      if (val("lead") === "yes") out.push("Leads a raid gladly (an officer approves it).");
      if (val("lead") === "res") out.push("Leads a raid in an emergency.");
      return out;
    },
    raids: () => [`${join([10, 20, 40].map(s => form.elements["s" + s]).filter(e => e.checked).map(e => e.dataset.label))}, ${val("n")} night${val("n") === "1" ? "" : "s"} a week at most`],
    week() {
      const w = week(), out = Object.keys(STATE).map(s => [s, DAYS.filter((_, i) => w[i] === s)]).filter(x => x[1].length)
        .map(([s, d]) => { const e = document.createElement("span"); e.className = "st-" + s; e.textContent = `${STATE[s]}: ${d.map(x => x.slice(0, 3)).join(", ")}`; return e; });
      if (val("h1") && val("h2")) out.push(`From ${val("h1").padStart(2, "0")}:00 to ${val("h2").padStart(2, "0")}:00`);
      return out;
    },
    dates() {
      const d = dates();
      return [d.length ? d.slice(0, 4).map(s => `${$("b", s.closest("label")).textContent} ${STATE[s.value].toLowerCase()}`).join(", ") + (d.length > 4 ? ` and ${d.length - 4} more` : "") : "As in the usual week"];
    },
    group() {
      const m = ["mC", "mR"].map(k => form.elements[k].checked), who = ["b", "b2", "b3"].map(val).filter(s => s.trim());
      return [(m[0] === m[1] ? "Any group" : m[0] ? "Competitive" : "Relaxed") + (who.length ? ", with " + join(who) : "")];
    },
  };
  function summary() {
    const box = el("sum");
    box.replaceChildren();
    pages.forEach((p, i) => {
      if (mode === "view" && p.dataset.step === "dates") return;       // the calendar is right below
      const dt = document.createElement("dt"), dd = document.createElement("dd"), b = document.createElement("button");
      dt.textContent = p.dataset.title;
      for (const line of WORDS[p.dataset.step]()) { const d = document.createElement("div"); d.append(line); dd.append(d); }
      b.type = "button"; b.className = "btn sm"; b.textContent = "Change"; b.setAttribute("aria-label", "Change: " + p.dataset.title);
      b.addEventListener("click", () => go(mode === "steps" ? "steps" : "one", i));
      box.append(dt, dd, b);
    });
  }

  // ---- drawing
  function draw() {
    chars.forEach(c => c.draw());
    const w = week();
    for (const label of $$(".dategrid label[data-day]", form)) {
      const s = $("select", label), usual = w[+label.dataset.day];
      s.options[0].textContent = usual ? STATE[usual] : "as usual";     // the usual answer; the others differ from it
      for (const o of s.options) o.hidden = !!usual && o.value === usual && !o.selected;
      label.className = (s.value ? "set st-" + s.value : usual ? "st-" + usual : "");
    }
    if (mode === "all") return;
    const check = mode === "steps" && step === LAST, view = mode === "view";
    pages.forEach((p, i) => { p.hidden = view ? p.dataset.step !== "dates" : i !== step; });
    el("dates-title").textContent = view ? "My next weeks: set a date that differs" : "Is anything different in the next weeks?";
    el("same").hidden = mode !== "steps";
    if (view) pages[names.indexOf("dates")].before(el("summary")); else pages[LAST - 1].after(el("summary"));
    el("summary").hidden = !(view || check);
    el("summary-title").textContent = view ? "Your raid sign-up" : "Is this right?";
    el("summary-sub").hidden = view;
    if (view || check) summary();
    el("know").hidden = !check;
    const steps = el("chips"), reach = firstOpen(LAST) < 0 ? LAST : firstOpen(LAST);
    steps.hidden = mode !== "steps";
    steps.replaceChildren(...[...pages.map(p => p.dataset.title), "Check"].map((t, i) => {
      const b = document.createElement("button");
      b.type = "button"; b.textContent = `${i + 1} ${t}`; b.disabled = i > reach;
      b.className = "chip" + (i < reach ? " ok" : "") + (i === step ? " now" : "");
      if (i === step) b.setAttribute("aria-current", "step");
      b.addEventListener("click", () => go("steps", i));
      return b;
    }));
    const missing = view ? NEEDS.dates() : check ? "" : NEEDS[names[step]]();
    const hint = el("hint");
    hint.textContent = missing || (view && dirty ? "Not saved yet." : "");
    hint.hidden = !hint.textContent;
    el("back").hidden = view || (mode === "steps" && step === 0);
    el("back").textContent = mode === "one" ? "Cancel" : "Back";
    el("next").hidden = mode !== "steps" || check; el("next").disabled = !!missing;
    el("save").hidden = mode === "steps" && !check; el("save").disabled = !!missing;
    el("all").hidden = !view;
    if (el("off")) el("off").hidden = !view;
    el("leave").hidden = !view;
  }
  function go(m, i) { mode = m; step = i; draw(); form.scrollIntoView({ block: "start" }); }
  function changed() { dirty = true; draw(); }

  form.addEventListener("input", changed);
  el("next").addEventListener("click", () => go("steps", step + 1));
  el("back").addEventListener("click", () => mode === "one" ? location.reload() : go("steps", step - 1));
  el("all").addEventListener("click", () => go("steps", 0));
  form.addEventListener("submit", e => {
    if (e.submitter && e.submitter.name === "withdraw" || mode === "all") return;
    const open = firstOpen(LAST);          // Enter in a field: never past a page that needs an answer
    if (open >= 0 || (mode === "steps" && step < LAST)) { e.preventDefault(); if (open < 0 || open > step) go("steps", step + 1); else go("steps", open); }
  });
  form.classList.add("js");
  form.reset();
  draw();
});
