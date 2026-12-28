// The roster builder: shows a raid week, lets a raid lead move players (drag, or tap the player and then the place),
// asks the server to propose and to check, and publishes. The server keeps the draft after every change.
(() => {
  "use strict";
  document.addEventListener("DOMContentLoaded", () => {
    const src = document.getElementById("builder-data");
    if (!src) return;
    const D = JSON.parse(src.textContent), { $, $$, post } = window.amz;
    const el = k => $(`[data-b="${k}"]`);
    const esc = s => String(s ?? "").replace(/[&<>"']/g, c => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
    const mkey = k => String(k || "").split("-")[0].trim().toLowerCase();
    const cand = Object.fromEntries(D.cands.map(c => [c.member, c]));
    const ROLE = { T: "Tank", H: "Healer", D: "Damage" }, ROLES = { T: "Tanks", H: "Healers", D: "Damage" }, STATE = { W: "Want", C: "Can", B: "Backup", N: "No" };
    let plan = D.plan, check = D.check, starts = D.starts, weights = D.weights, picked = null, manual = D.state !== "empty", timer, busy = 0;

    const raid = id => plan.raids.find(r => r.id === id);
    const ofPlayer = m => D.cands.filter(c => c.player === (cand[m] ? cand[m].player : m)).map(c => c.member);
    // the raids somebody sits in, with any of their characters
    const playerIn = m => plan.raids.filter(r => r.seats.some(s => mkey(s.k) === m || ofPlayer(m).includes(mkey(s.k))));
    const seatedIn = m => plan.raids.filter(r => r.seats.some(s => mkey(s.k) === m));
    const key = c => D.realm ? `${c.name}-${D.realm}` : c.name;
    const status = t => { el("status").textContent = t; };

    // ---- drawing
    const dots = (c, night) => `<span class="b-dots">${[...c.avail].map((s, i) => `<i class="st-${s}${i + 1 === night ? " on" : ""}" title="${D.days[i].name}: ${STATE[s]}"></i>`).join("")}</span>`;
    function chip(c, k, r, night, lead) {
      const st = c && night ? c.avail[night - 1] : "";
      const cls = c ? c.cls : "";
      return `<button type="button" class="b-chip c-${cls}${picked && picked.member === mkey(k) ? " picked" : ""}${st ? " av-" + st : ""}" draggable="true" data-member="${esc(mkey(k))}" data-from="${esc(r || "")}">
        <span class="cc">${esc(c ? c.name : k.split("-")[0])}</span>${lead ? '<svg class="i s lead"><use href="/static/img/icons.svg#crown"/></svg>' : ""}
        ${c && c.alt ? `<small title="${esc(c.alt)}">${["", "1st", "2nd", "if needed"][c.prio]}</small>` : ""}${c ? `<small>${c.roles.join("")}${c.lead && !lead ? " ♛" : ""}</small>` : "<small>?</small>"}${r ? "" : (c ? dots(c, +el("bench-night").value) : "")}</button>`;
    }
    const hh = h => String(h % 24).padStart(2, "0") + ":00";
    // How many of the seated can come at the raid's hours, and a button when another start suits more of them.
    function time(r, ck) {
      if (!ck.total || ck.fit === undefined) return "";
      return `<span class="chip ${ck.fit < ck.total ? "warn" : "ok"}" title="Without hours in the sign-up a player counts for the usual time only">${hh(ck.start)}: ${ck.fit} of ${ck.total} can come${ck.xt ? `, up to ${ck.xt} h longer` : ""}</span>`
        + (ck.best_fit > ck.fit ? `<button class="btn sm" type="button" data-b="best" data-id="${esc(r.id)}">Start ${hh(ck.best)} (${ck.best_fit} can)</button>` : "");
    }
    function draw() {
      const order = [...plan.raids].sort((a, b) => (starts[a.id] || 0) - (starts[b.id] || 0) || b.size - a.size || a.gid - b.gid);
      // one count for the whole week by date; a second night shares its first night's number (raidweek.py, numbers)
      const no = {}, group = {}, root = r => r.second ? r.of || r.id.replace(/-2$/, "") : r.id;
      order.forEach(r => { no[r.id] = group[root(r)] = group[root(r)] || Object.keys(group).length + 1; });
      el("board").innerHTML = order.map(r => {
        const ck = check.raids[r.id] || { count: { T: 0, H: 0, D: 0 }, total: 0, open: r.size, need: { T: 0, H: 0 } };
        const bad = check.issues.filter(i => i.raid === r.id);
        const zone = role => `<div class="b-role"><div class="lbl">${ROLES[role]} <b>${ck.count[role]}</b>${ck.need[role] ? "/" + ck.need[role] : ""}</div>
          <div class="b-zone" data-zone="${esc(r.id)}" data-role="${role}">${r.seats.filter(s => s.r === role).map(s => chip(cand[mkey(s.k)], s.k, r.id, r.night, r.lead && mkey(r.lead) === mkey(s.k))).join("")}</div></div>`;
        return `<section class="card b-raid${bad.some(i => i.level === "bad") ? " bad" : ""}" data-raid="${esc(r.id)}">
          <div class="card-head"><h2>${esc(D.raidNames[r.size] || "Raid")} <small class="soft">${r.size} · raid ${no[r.id]}${r.second ? ", second night" : ""}</small></h2>
            <button class="icon-btn" type="button" data-b="remove" data-id="${esc(r.id)}" title="Remove this raid"><svg class="i s"><use href="/static/img/icons.svg#trash"/></svg></button></div>
          <div class="row"><select data-b="night" data-id="${esc(r.id)}" aria-label="Night">${D.days.map(d => `<option value="${d.n}"${d.n === r.night ? " selected" : ""}>${d.name} ${d.date}</option>`).join("")}</select>
            <select data-b="hour" data-id="${esc(r.id)}" aria-label="Start" style="width:auto"><option value="">${String(D.usual).padStart(2, "0")}:00 (usual)</option>${[...Array(24).keys()].map(h => `<option value="${h}"${r.st === h ? " selected" : ""}>${String(h).padStart(2, "0")}:00</option>`).join("")}</select></div>
          <div class="row" style="margin:8px 0"><span class="chip ${ck.open ? "warn" : "ok"}">${ck.total}/${r.size}${ck.open ? ` · ${ck.open} open` : ""}</span>
            <span class="chip">${r.lead ? "Lead: " + esc(r.lead.split("-")[0]) : "No lead yet"}</span><span class="chip">${ck.classes || 0} classes</span>${time(r, ck)}${ck.styles && ck.styles[0] + ck.styles[1] ? `<span class="chip" title="How they like to raid">${[[ck.styles[0], "competitive"], [ck.styles[1], "relaxed"]].filter(x => x[0]).map(x => x.join(" ")).join(", ")}</span>` : ""}</div>
          ${zone("T")}${zone("H")}${zone("D")}</section>`;
      }).join("") || `<div class="card"><div class="empty"><b>No raids in this week yet</b>Press "Propose a week", or add a raid and seat people from the bench.</div></div>`;

      const night = +el("bench-night").value, role = el("bench-role").value;
      const bench = D.cands.filter(c => !seatedIn(c.member).length && !(playerIn(c.member).length && (!night || playerIn(c.member).some(r => r.night === night))) && !c.stale && (!role || c.roles.includes(role)) && (!night || "WC".includes(c.avail[night - 1])));
      $('[data-zone="bench"]').innerHTML = bench.map(c => chip(c, c.name, "", night, false)).join("") || '<p class="soft">Nobody left on the bench for this filter.</p>';
      const seats = plan.raids.reduce((n, r) => n + r.seats.length, 0), stale = D.cands.filter(c => c.stale).length;
      el("summary").innerHTML = `<span class="chip">${D.cands.length} sign-ups</span><span class="chip">${plan.raids.length} raids</span><span class="chip">${seats} seats filled</span>
        <span class="chip ${check.bench ? "warn" : "ok"}">${check.bench} on the bench</span>${stale ? `<span class="chip">${stale} out of date</span>` : ""}`;
      el("issues").innerHTML = check.issues.map(i => `<li><span class="chip ${i.level}">${i.level === "bad" ? "Problem" : "Check"}</span><span class="grow">${i.who ? "<b>" + esc(i.who) + "</b> " : ""}${i.raid && raid(i.raid) ? esc(D.raidNames[raid(i.raid).size]) + " " + raid(i.raid).size + ": " : ""}${esc(i.text)}</span></li>`).join("")
        || '<li><span class="chip ok">All good</span><span class="grow soft">Nothing stands out.</span></li>';
      drawPicked();
    }
    function drawPicked() {
      const bar = el("picked");
      if (!picked) { bar.hidden = true; return; }
      const c = cand[picked.member], r = picked.from && raid(picked.from), seat = r && r.seats.find(s => mkey(s.k) === picked.member);
      bar.hidden = false;
      bar.innerHTML = `<b class="cc c-${c ? c.cls : ""}">${esc(c ? c.name : picked.member)}</b>
        <span class="soft">${c && c.alt ? esc(c.alt) + " · " : ""}${c ? `offers ${c.roles.map(x => ROLE[x]).join(", ")} · ${c.sizes.join("/")} · up to ${c.n} night${c.n > 1 ? "s" : ""}${c.buddies.length ? " · with " + esc(c.buddies.join(", ")) : ""}${c.hours ? ` · ${c.hours.slice(0, 2)}:00 to ${c.hours.slice(2)}:00` : ""}${{ C: " · competitive", R: " · relaxed" }[c.style] || ""}${c.strikes ? ` · ${c.strikes} strike${c.strikes === 1 ? "" : "s"}` : ""}${c.reserve ? " · leads if nobody else does" : ""}` : "no sign-up"}</span><span class="grow"></span>
        ${seat ? ["T", "H", "D"].map(x => `<button class="btn sm${seat.r === x ? " primary" : ""}" data-b="role" data-role="${x}">${ROLE[x]}</button>`).join("") +
          `<button class="btn sm" data-b="lead">${r.lead && mkey(r.lead) === picked.member ? "Not lead" : "Make lead"}</button><button class="btn sm danger" data-b="bench">Take off</button>` : '<span class="soft">Now tap a raid.</span>'}
        <button class="btn sm ghost" data-b="unpick">Cancel</button>`;
    }

    // ---- changes
    function changed(text) {
      manual = true; status(text || "Saving…"); draw();
      clearTimeout(timer);
      timer = setTimeout(() => {
        const mine = ++busy;
        post("/raids/builder/save", { week: D.week, plan, weights }).then(a => {
          if (mine !== busy) return;
          check = a.check; starts = a.starts; el("discard").hidden = false; status("Draft saved"); draw();
        }).catch(() => status("Could not save. Check the connection."));
      }, 350);
    }
    // Taken out by hand: they count as sat out next week, unless they get another seat of that size (the server checks).
    function takenOut(member, r) {
      const all = plan.reasons = plan.reasons || {}, k = Object.keys(all).find(x => mkey(x) === member) || member;
      all[k] = { ...all[k], [r.size]: "taken out by an officer" };
    }
    function move(member, from, to, role) {
      const src = from && raid(from), dst = to && to !== "bench" && raid(to), c = cand[member];
      if (dst) {
        const had = dst.seats.find(s => mkey(s.k) === member);
        if (!had && dst.seats.length >= dst.size) { status("That raid is full."); return; }
        const k = (src && src.seats.find(s => mkey(s.k) === member)?.k) || (c ? key(c) : member);
        if (had) had.r = role || had.r;
        else dst.seats.push({ k, r: role || (c && c.roles[0]) || "D" });
      }
      if (src && src !== dst) {
        src.seats = src.seats.filter(s => mkey(s.k) !== member);
        if (src.lead && mkey(src.lead) === member) src.lead = null;
        if (cand[member]) takenOut(member, src);
      }
      picked = null; changed();
    }
    function propose() {
      status("Working out a week…");
      const mine = ++busy;
      post("/raids/builder/propose", { week: D.week, weights, tries: 30 }).then(a => {
        if (mine !== busy) return;
        plan = a.plan; check = a.check; starts = a.starts; manual = false; picked = null; el("discard").hidden = false;
        status("Proposed. Draft saved"); draw();
      }).catch(() => status("The planner did not answer."));
    }

    // ---- wiring
    el("bench-night").innerHTML = '<option value="">Any night</option>' + D.days.map(d => `<option value="${d.n}">Can on ${d.name}</option>`).join("");
    el("sliders").innerHTML = D.sliders.map(s => `<label class="field" title="${esc(s.help)}"><span class="lbl">${esc(s.label)} <b data-val="${s.key}">${weights[s.key]}</b></span>
      <input type="range" min="${s.min}" max="${s.max}" value="${weights[s.key]}" data-w="${s.key}"><span class="help">${esc(s.help)}</span></label>`).join("");
    let wt;
    el("sliders").addEventListener("input", e => {
      const k = e.target.dataset.w; if (!k) return;
      weights[k] = +e.target.value; $(`[data-val="${k}"]`).textContent = e.target.value;
      if (manual) { el("live").textContent = 'You moved people by hand: press "Propose a week" to work it out again.'; return; }
      el("live").textContent = "Live"; clearTimeout(wt); wt = setTimeout(propose, 300);
    });
    document.addEventListener("click", e => {
      const b = e.target.closest("button[data-b]"), chipEl = e.target.closest(".b-chip"), zone = e.target.closest("[data-zone]");
      if (b) {
        const k = b.dataset.b;
        if (k === "propose") { if (!manual || confirm("Propose again? This replaces the seats you set by hand.")) propose(); }
        else if (k === "weights") { const w = $(".b-weights"); w.hidden = !w.hidden; b.setAttribute("aria-expanded", String(!w.hidden)); }
        else if (k === "add") {
          const size = +el("add-size").value, gid = Math.max(-1, ...plan.raids.filter(r => r.size === size).map(r => r.gid)) + 1;
          plan.raids.push({ id: `w${D.week}-${size}-${gid}h`, size, gid, night: 3, seats: [], lead: null, hand: true }); changed();
        }
        else if (k === "best") { const r = raid(b.dataset.id), h = check.raids[r.id].best; if (h === D.usual) delete r.st; else r.st = h; changed(); }
        else if (k === "remove") { if (confirm("Remove this raid from the week?")) { plan.raids = plan.raids.filter(r => r.id !== b.dataset.id); changed(); } }
        else if (k === "publish") {
          const bad = check.issues.filter(i => i.level === "bad").length;
          if (!confirm(`Publish the week${bad ? ` with ${bad} open problem(s)` : ""}? Seated members are told in their bell.`)) return;
          clearTimeout(timer);
          post("/raids/builder/save", { week: D.week, plan, weights }).then(() => post("/raids/builder/publish", { week: D.week }))
            .then(a => { if (a.ok) location.href = "/raids?week=" + D.week; else status(a.error || "Could not publish."); });
        }
        else if (k === "discard") { if (confirm("Discard the draft and go back to what is published?")) post("/raids/builder/discard", { week: D.week }).then(() => location.reload()); }
        else if (k === "unpick") { picked = null; draw(); }
        else if (picked && k === "role") { raid(picked.from).seats.find(s => mkey(s.k) === picked.member).r = b.dataset.role; changed(); }
        else if (picked && k === "lead") { const r = raid(picked.from), s = r.seats.find(x => mkey(x.k) === picked.member); r.lead = r.lead && mkey(r.lead) === picked.member ? null : s.k; changed(); }
        else if (picked && k === "bench") move(picked.member, picked.from, "bench");
        return;
      }
      if (chipEl) {
        const m = chipEl.dataset.member, from = chipEl.dataset.from;
        picked = picked && picked.member === m && picked.from === from ? null : { member: m, from };
        draw(); return;
      }
      if (zone && picked) move(picked.member, picked.from, zone.dataset.zone, zone.dataset.role);
    });
    document.addEventListener("change", e => {
      const b = e.target.dataset.b;
      if (b === "night") { raid(e.target.dataset.id).night = +e.target.value; changed(); }
      else if (b === "hour") { const r = raid(e.target.dataset.id); if (e.target.value === "") delete r.st; else r.st = +e.target.value; changed(); }
      else if (b === "bench-night" || b === "bench-role") draw();
    });
    document.addEventListener("dragstart", e => {
      const c = e.target.closest?.(".b-chip"); if (!c) return;
      picked = { member: c.dataset.member, from: c.dataset.from }; e.dataTransfer.setData("text/plain", c.dataset.member); e.dataTransfer.effectAllowed = "move";
    });
    document.addEventListener("dragover", e => { const z = e.target.closest?.("[data-zone]"); if (z && picked) { e.preventDefault(); z.classList.add("over"); } });
    document.addEventListener("dragleave", e => e.target.closest?.("[data-zone]")?.classList.remove("over"));
    document.addEventListener("drop", e => { const z = e.target.closest?.("[data-zone]"); if (z && picked) { e.preventDefault(); move(picked.member, picked.from, z.dataset.zone, z.dataset.role); } });
    document.addEventListener("keydown", e => { if (e.key === "Escape" && picked) { picked = null; draw(); } });
    draw();
  });
})();
