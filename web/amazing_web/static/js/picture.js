// The raid week as one picture for Discord (officers): drawn here in the browser, saved as a PNG or copied. What the page
// shows is the picture itself. Data from the page; class colours and fonts from base.css; nothing goes to another server.
(() => {
  "use strict";
  document.addEventListener("DOMContentLoaded", async () => {
    const src = document.getElementById("picture-data");
    if (!src) return;
    const D = JSON.parse(src.textContent), { $, $$ } = window.amz;
    const canvas = $("[data-pic=canvas]"), status = $("[data-pic=status]"), g = canvas.getContext("2d");
    const W = 1200, SCALE = 2, PAD = 40, GAP = 24, IN = 24, ROW = 27;
    const GOLD = "#ffd100", TEXT = "#fff4db", SOFT = "#d2c29f", DIM = "#a08c64", LINE = "#5c4a2e";
    const HEAD = "Philosopher, Georgia, serif", BODY = "Plex, system-ui, sans-serif";
    const ROLE = { T: "#6fa8dc", H: "#7dd88f", D: "#ef7b72" };

    const probe = document.body.appendChild(document.createElement("i"));
    probe.hidden = true;
    const known = {};
    const colour = cls => known[cls] ||= (probe.className = "c-" + cls, getComputedStyle(probe).getPropertyValue("--cc").trim() || TEXT);
    const crest = new Image();
    crest.src = "/static/img/crest.svg";
    await Promise.all([crest.decode().catch(() => {}),
      ...[`700 40px Philosopher`, `400 16px Plex`, `500 16px Plex`, `600 16px Plex`].map(f => document.fonts.load(f, "Aé").catch(() => {}))]);

    function text(t, x, y, font, fill, align = "left", max = 0) {
      g.font = font; g.fillStyle = fill; g.textAlign = align; g.textBaseline = "alphabetic";
      if (max && g.measureText(t).width > max) {
        while (t.length > 1 && g.measureText(t + "…").width > max) t = t.slice(0, -1);
        t += "…";
      }
      g.fillText(t, x, y);
      return g.measureText(t).width;
    }
    const cols = w => Math.max(2, Math.floor((w - 2 * IN) / 200));
    const height = (r, w) => 118 + r.roles.reduce((h, role) => h + 32 + Math.ceil(role.names.length / cols(w)) * ROW, 0) + 12;

    function card(r, x, y, w, h) {
      const fill = g.createLinearGradient(0, y, 0, y + h);
      fill.addColorStop(0, "#2a221b"); fill.addColorStop(1, "#1d1813");
      g.beginPath(); g.roundRect(x, y, w, h, 10); g.fillStyle = fill; g.fill(); g.strokeStyle = LINE; g.lineWidth = 1.5; g.stroke();
      g.beginPath(); g.roundRect(x, y, 6, h, [10, 0, 0, 10]); g.fillStyle = GOLD; g.fill();
      const full = `${r.seated}/${r.size}`;
      const fw = text(full, x + w - IN, y + 40, `600 20px ${BODY}`, r.open ? SOFT : ROLE.H, "right");
      const no = text(`Raid ${r.no}`, x + IN, y + 42, `700 28px ${HEAD}`, GOLD);
      text(r.name + (r.second ? " · second night" : ""), x + IN + no + 14, y + 41, `600 21px ${BODY}`, TEXT, "left", w - 2 * IN - no - fw - 28);
      const day = text(r.day, x + IN, y + 76, `600 19px ${BODY}`, TEXT);
      const lead = r.lead ? "Lead: " : "Lead: not named yet";
      const at = x + IN + day + 22;
      const lw = text(lead, at, y + 76, `400 17px ${BODY}`, SOFT);
      if (r.lead) text(r.lead, at + lw, y + 76, `600 17px ${BODY}`, colour(r.lead_cls), "left", x + w - IN - at - lw);
      g.fillStyle = LINE; g.fillRect(x + IN, y + 92, w - 2 * IN, 1);
      const n = cols(w), cw = (w - 2 * IN) / n;
      let top = y + 104;
      for (const role of r.roles) {
        g.beginPath(); g.arc(x + IN + 5, top + 13, 5, 0, 7); g.fillStyle = ROLE[role.code]; g.fill();
        text(`${role.label.toUpperCase()}  ${role.names.length}`, x + IN + 18, top + 18, `600 13px ${BODY}`, DIM);
        top += 32;
        role.names.forEach((s, i) => text(s.name, x + IN + (i % n) * cw, top + Math.floor(i / n) * ROW + 14, `500 18px ${BODY}`, colour(s.cls), "left", cw - 10));
        top += Math.ceil(role.names.length / n) * ROW;
      }
    }

    function draw() {
      const raids = D.raids.filter(r => $(`[data-pic-raid="${CSS.escape(r.id)}"]`).checked);
      // in date order, two beside each other; a raid of 40, or one left over, takes the whole width
      const rows = [], half = (W - 2 * PAD - GAP) / 2;
      for (const r of raids) {
        const last = rows.at(-1);
        if (r.size < 40 && last && last.length === 1 && last[0].size < 40) last.push(r); else rows.push([r]);
      }
      const sizes = rows.map(row => { const w = row.length === 2 ? half : W - 2 * PAD; return [w, Math.max(...row.map(r => height(r, w)))]; });
      const top = 150, H = top + (rows.length ? sizes.reduce((h, s) => h + s[1] + GAP, 0) : 80) + 44;
      canvas.width = W * SCALE; canvas.height = H * SCALE;
      g.setTransform(SCALE, 0, 0, SCALE, 0, 0);
      const bg = g.createLinearGradient(0, 0, 0, H);
      bg.addColorStop(0, "#1c1712"); bg.addColorStop(1, "#0f0d0b");
      g.fillStyle = bg; g.fillRect(0, 0, W, H);
      g.strokeStyle = "#8c7143"; g.lineWidth = 2; g.strokeRect(10, 10, W - 20, H - 20);
      if (crest.naturalWidth) g.drawImage(crest, PAD + 46 - 46 * crest.naturalWidth / crest.naturalHeight, 32, 92 * crest.naturalWidth / crest.naturalHeight, 92);
      text(D.guild, PAD + 108, 80, `700 46px ${HEAD}`, GOLD, "left", 560);
      text(D.week, PAD + 109, 112, `400 21px ${BODY}`, SOFT);
      text(raids.length === 1 ? "1 raid" : `${raids.length} raids`, W - PAD, 80, `700 32px ${HEAD}`, TEXT, "right");
      text("Times are server time", W - PAD, 112, `400 17px ${BODY}`, DIM, "right");
      let y = top;
      rows.forEach((row, i) => { const [w, h] = sizes[i]; row.forEach((r, k) => card(r, PAD + k * (w + GAP), y, w, h)); y += h + GAP; });
      if (!rows.length) text("Tick a raid above.", W / 2, top + 40, `400 20px ${BODY}`, SOFT, "center");
      text("Your seat, and yes or no: /amazing in the game, under Raids > This week", W / 2, H - 30, `400 16px ${BODY}`, DIM, "center");
      canvas.setAttribute("aria-label", `${D.week}: ${raids.map(r => `raid ${r.no}, ${r.name}, ${r.day}`).join("; ")}`);
      $$("[data-pic=save], [data-pic=copy]").forEach(b => { b.disabled = !raids.length; });
      canvas.dataset.drawn = raids.length;
    }
    const png = () => new Promise((ok, bad) => canvas.toBlob(b => b ? ok(b) : bad(new Error("no picture")), "image/png"));

    $$("[data-pic-raid]").forEach(box => box.addEventListener("change", () => { status.textContent = ""; draw(); }));
    $("[data-pic=save]").addEventListener("click", async () => {
      const a = document.createElement("a");
      a.href = URL.createObjectURL(await png());
      a.download = D.file;
      a.click();
      setTimeout(() => URL.revokeObjectURL(a.href), 10000);
      status.textContent = "Saved. Drop the file into the Discord channel.";
    });
    const copy = $("[data-pic=copy]");
    copy.hidden = !(navigator.clipboard && window.ClipboardItem);
    copy.addEventListener("click", async () => {
      try {
        await navigator.clipboard.write([new ClipboardItem({ "image/png": png() })]);
        status.textContent = "Copied. Press Ctrl + V in the Discord channel.";
      } catch (e) { status.textContent = "Your browser did not allow copying. Use Save picture."; }
    });
    draw();
  });
})();
