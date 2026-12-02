// coef.js — section 6 dot-and-whisker chart (+ subgroup selector, controls toggle)
// and the mini version used in the phone section (with a faint "full sample" ghost).
import { D, state, subscribe, setState, dur, tip, fmt, ciPP, isSig, signedPP } from "./state.js";

const PP_ROWS = ["birth", "preg", "contra", "voucher"];
const SUB_ROWS = ["birth", "voucher"];

// all intervals that can ever be shown, so the axis never jumps
function ppDomain() {
  const v = [];
  ["full", "inperson"].forEach((s) => ["A", "B"].forEach((P) => PP_ROWS.forEach((k) => v.push(...ciPP(D.t2[s][k][P])))));
  D.sg.forEach((g) => ["A", "B"].forEach((P) => {
    v.push(...ciPP({ coef: g["birth_" + P], se: g["birth_se_" + P] }));
    v.push(...(g["voucher_se_" + P] != null ? ciPP({ coef: g["voucher_" + P], se: g["voucher_se_" + P] }) : [g["voucher_" + P] * 100]));
  }));
  return [Math.floor(d3.min(v)) - 0.5, Math.ceil(d3.max(v)) + 0.5];
}
function moDomain() {
  const v = [];
  ["full", "inperson"].forEach((s) => ["A", "B"].forEach((P) => { const c = D.t2[s].months[P]; v.push(c.coef - 1.96 * c.se, c.coef + 1.96 * c.se); }));
  const a = Math.ceil(d3.max(v.map(Math.abs)) * 10) / 10 + 0.1;
  return [-a, a];
}

// what to draw for the current state
function rowsFor(st, { sample = st.sample } = {}) {
  if (st.subgroup !== "all") {
    const g = D.sg.find((d) => d.key === st.subgroup), P = st.panel;
    const b = { coef: g["birth_" + P], se: g["birth_se_" + P] }, vse = g["voucher_se_" + P];
    const v = { coef: g["voucher_" + P], se: vse };
    return [
      { key: "birth", label: "Had a baby", coef: b.coef * 100, ci: ciPP(b), sig: isSig(b), src: g["source_" + P] },
      { key: "voucher", label: "Used the voucher", coef: v.coef * 100, ci: vse != null ? ciPP(v) : null, sig: vse != null ? isSig(v) : true, src: g["source_" + P] },
    ];
  }
  return PP_ROWS.map((k) => {
    const r = D.t2[sample][k], c = r[st.panel];
    return { key: k, label: r.label, coef: c.coef * 100, ci: ciPP(c), sig: isSig(c), se: c.se, N: r.N, cm: r.control_mean, src: "ours" };
  });
}

export function coefChart(sel, { mini = false } = {}) {
  const host = d3.select(sel);
  const cw = host.node().clientWidth || 760;
  const W = Math.round(Math.max(320, Math.min(mini ? 460 : 760, cw)));
  const narrow = W < 520;
  const m = { t: 26, r: narrow ? 12 : 20, b: 40, l: mini ? 112 : narrow ? 132 : 170 };
  const rowH = mini ? 52 : 46;
  const ppRows = mini ? SUB_ROWS : PP_ROWS;
  const ppH = m.t + rowH * ppRows.length + m.b;
  const moH = mini ? 0 : 120;
  const H = ppH + moH;
  const svg = host.append("svg").attr("viewBox", `0 0 ${W} ${H}`);
  const x = d3.scaleLinear().domain(ppDomain()).range([m.l, W - m.r]);
  const yRow = d3.scaleBand().domain(ppRows).range([m.t, ppH - m.b]).padding(0.2);

  // ---- percentage-point panel ----
  if (!mini && !narrow) svg.append("text").attr("x", m.l).attr("y", 14).attr("font-weight", 700).attr("fill", "#231F4F").text("Effect in percentage points");
  svg.append("g").attr("class", "grid").attr("transform", `translate(0,${ppH - m.b})`).call(d3.axisBottom(x).ticks(mini || narrow ? 5 : 9).tickSize(-(ppH - m.b - m.t)).tickFormat("")).call((g) => g.select(".domain").remove());
  svg.append("g").attr("class", "axis").attr("transform", `translate(0,${ppH - m.b})`).call(d3.axisBottom(x).ticks(mini || narrow ? 5 : 9).tickFormat((d) => (d > 0 ? "+" : "") + d));
  svg.append("line").attr("class", "zero").attr("x1", x(0)).attr("x2", x(0)).attr("y1", m.t - 6).attr("y2", ppH - m.b);
  svg.append("text").attr("x", x(0) + 4).attr("y", m.t - 10).attr("font-size", 11).text("no effect");
  const labels = svg.append("g");
  const ghost = svg.append("g").attr("class", "ghost");
  const rowsG = svg.append("g");
  const note = svg.append("text").attr("x", W - m.r).attr("y", 14).attr("text-anchor", "end").attr("font-size", 11).attr("fill", "#8a3f12");

  // ---- months panel ----
  let xm, moG, moNote;
  if (!mini) {
    const top = ppH + 10;
    xm = d3.scaleLinear().domain(moDomain()).range([m.l, W - m.r]);
    svg.append("text").attr("x", m.l).attr("y", top + 8).attr("font-weight", 700).attr("fill", "#231F4F").text("Effect in months (different unit)");
    svg.append("g").attr("class", "axis").attr("transform", `translate(0,${H - 30})`).call(d3.axisBottom(xm).ticks(7).tickFormat((d) => (d > 0 ? "+" : "") + d));
    svg.append("line").attr("class", "zero").attr("x1", xm(0)).attr("x2", xm(0)).attr("y1", top + 18).attr("y2", H - 30);
    svg.append("text").attr("x", m.l - 10).attr("y", top + 54).attr("text-anchor", "end").attr("font-weight", 600).attr("fill", "#231F4F").text(narrow ? "Months on contr." : "Months on contraception");
    moG = svg.append("g");
    moNote = svg.append("text").attr("x", (m.l + W - m.r) / 2).attr("y", top + 44).attr("text-anchor", "middle").attr("fill", "#6B6478").attr("font-size", 12);
    var moY = top + 50;
  }

  function draw(animate = true) {
    const T = animate ? dur(750) : 0;
    const st = mini ? { ...state, subgroup: "all" } : state;
    let rows = rowsFor(st);
    if (mini) rows = rows.filter((r) => SUB_ROWS.includes(r.key));
    const rowY = (k) => yRow(k) + yRow.bandwidth() / 2;

    // row labels
    labels.selectAll("text").data(ppRows).join("text").attr("x", m.l - 10).attr("y", (k) => rowY(k) + 4).attr("text-anchor", "end").attr("font-weight", 600)
      .attr("fill", "#231F4F").text((k) => D.t2.full[k].label)
      .transition().duration(T).attr("opacity", (k) => (rows.find((r) => r.key === k) ? 1 : 0.25));

    // ghost of the full sample (mini only, when in-person is active)
    const gh = mini && state.sample === "inperson" ? rowsFor(state, { sample: "full" }).filter((r) => SUB_ROWS.includes(r.key)) : [];
    const gg = ghost.selectAll("g").data(gh, (d) => d.key).join((en) => { const g = en.append("g").attr("opacity", 0); g.append("line").attr("stroke", "#9A92A8").attr("stroke-width", 6).attr("stroke-linecap", "round").attr("opacity", 0.35); g.append("circle").attr("r", 5).attr("fill", "none").attr("stroke", "#9A92A8").attr("stroke-width", 2); return g; });
    gg.transition().duration(T).attr("opacity", 1);
    gg.select("line").attr("x1", (d) => x(d.ci[0])).attr("x2", (d) => x(d.ci[1])).attr("y1", (d) => rowY(d.key) + 12).attr("y2", (d) => rowY(d.key) + 12);
    gg.select("circle").attr("cx", (d) => x(d.coef)).attr("cy", (d) => rowY(d.key) + 12);

    const g = rowsG.selectAll("g.coef-row").data(rows, (d) => d.key).join((en) => {
      const g = en.append("g").attr("class", "coef-row").attr("tabindex", mini ? null : 0).attr("opacity", 0);
      g.append("line").attr("class", "whisk").attr("stroke-width", 3.5).attr("stroke-linecap", "round");
      g.append("circle").attr("r", mini ? 7 : 8).attr("stroke-width", 2.5);
      g.append("text").attr("class", "val").attr("font-weight", 700).attr("font-size", 12);
      return g;
    }, (up) => up, (ex) => ex.transition().duration(T).attr("opacity", 0).remove());
    g.attr("aria-label", (d) => `${d.label}: ${fmt.pp(d.coef / 100)} percentage points${d.ci ? `, 95% CI ${d.ci[0]} to ${d.ci[1]}` : ""}`);
    g.transition().duration(T).attr("opacity", 1);
    g.select(".whisk").attr("stroke", (d) => (d.sig ? "#1D6F84" : "#6B6478"))
      .transition().duration(T).attr("x1", (d) => x(d.ci ? d.ci[0] : d.coef)).attr("x2", (d) => x(d.ci ? d.ci[1] : d.coef)).attr("y1", (d) => rowY(d.key)).attr("y2", (d) => rowY(d.key));
    g.select("circle").attr("stroke", (d) => (d.sig ? "#1D6F84" : "#6B6478")).attr("fill", (d) => (d.sig ? "#1D6F84" : "#FFFBF3"))
      .transition().duration(T).attr("cx", (d) => x(d.coef)).attr("cy", (d) => rowY(d.key));
    g.select(".val").transition().duration(T).attr("x", (d) => x(d.ci ? d.ci[1] : d.coef) + 10).attr("y", (d) => rowY(d.key) + 4)
      .attr("fill", (d) => (d.sig ? "#1D6F84" : "#6B6478"))
      .text((d) => `${fmt.pp(d.coef / 100)}${narrow ? "" : !d.ci ? "  (CI not reported)" : d.sig ? "  clear effect" : ""}`);
    g.on("pointermove", (e, d) => tip(`<b>${d.label}</b><br>Effect: ${fmt.pp(d.coef / 100)} pp${d.ci ? `<br>95% CI: ${signedPP(d.ci[0])} to ${signedPP(d.ci[1])} pp` : ""}${d.N ? `<br>N = ${fmt.int(d.N)}` : ""}<br><i>${d.src === "ours" ? "our replication" : d.src}</i>`, e))
      .on("pointerleave", () => tip(null))
      .on("click focus", (e, d) => { if (!mini) setState({ hl: d.key }); });

    note.text(!mini && st.subgroup !== "all" ? (st.panel === "A" ? "from the paper (Table 3)" : "from the paper (appendix Table A.6)") : mini ? (state.sample === "inperson" ? "in-person only" : "all women") : "");

    if (!mini) {
      const show = st.subgroup === "all";
      const c = D.t2[state.sample].months[state.panel];
      const md = show ? [{ coef: c.coef, lo: c.coef - 1.96 * c.se, hi: c.coef + 1.96 * c.se, sig: isSig(c) }] : [];
      const mg = moG.selectAll("g").data(md).join((en) => { const g = en.append("g"); g.append("line").attr("stroke-width", 3.5).attr("stroke-linecap", "round").attr("stroke", "#6B6478"); g.append("circle").attr("r", 8).attr("fill", "#FFFBF3").attr("stroke", "#6B6478").attr("stroke-width", 2.5); g.append("text").attr("font-weight", 700).attr("font-size", 12).attr("fill", "#6B6478"); return g; });
      mg.select("line").transition().duration(T).attr("x1", (d) => xm(d.lo)).attr("x2", (d) => xm(d.hi)).attr("y1", moY).attr("y2", moY);
      mg.select("circle").transition().duration(T).attr("cx", (d) => xm(d.coef)).attr("cy", moY);
      mg.select("text").transition().duration(T).attr("x", (d) => xm(d.hi) + 10).attr("y", moY + 4).text((d) => (d.coef > 0 ? "+" : "−") + Math.abs(d.coef).toFixed(2) + " months");
      moNote.text(show ? "" : "Not reported for subgroups");
    }
    highlight(state.hl);
    host.attr("aria-label", (mini ? "Mini chart. " : "") + rows.map((r) => `${r.label} ${fmt.pp(r.coef / 100)} pp${r.ci ? ` (CI ${r.ci[0]} to ${r.ci[1]})` : ""}`).join("; "));
  }
  function highlight(k) { rowsG.selectAll("g.coef-row").classed("dim", (d) => !mini && k && d.key !== k); }

  subscribe((s, p) => { if ("sample" in p || "panel" in p || "subgroup" in p) draw(true); if ("hl" in p) highlight(s.hl); });
  draw(false);
}

export function initSubgroups() {
  const sel = document.getElementById("subgroup");
  D.sg.forEach((g) => sel.add(new Option(g.key === "all" ? "…are any of the women (everyone)" : "…" + g.label, g.key)));
  sel.addEventListener("change", () => setState({ subgroup: sel.value }));
  const note = document.getElementById("sg-note");
  const upd = () => {
    sel.value = state.subgroup;
    if (state.subgroup === "all") { note.innerHTML = `<span class="badge ours">our replication</span> ${state.sample === "inperson" ? "In-person interviews only. " : ""}${state.panel === "B" ? "With 21 baseline controls." : "Simple comparison (endline controls only)."}`; return; }
    const g = D.sg.find((d) => d.key === state.subgroup), P = state.panel;
    const bs = Math.abs(g["birth_" + P] / g["birth_se_" + P]) > 1.96;
    note.innerHTML = `<span class="badge paper">from the paper, ${P === "A" ? "Table 3" : "appendix Table A.6 (with controls)"}</span> Women who ${g.label}: births ${fmt.pp(g["birth_" + P])} pp (${bs ? "significant" : "not significant"}), voucher use ${fmt.pp(g["voucher_" + P])} pp. Even here, births don't move. Only voucher use does.${P === "A" ? " Switch on the controls to see the voucher's confidence interval as well." : ""}`;
  };
  subscribe(upd); upd();

  // numbers table
  const tbl = document.getElementById("coef-table");
  const fill = () => {
    const rows = rowsFor(state);
    tbl.innerHTML = `<table><thead><tr><th>Outcome</th><th>Effect (pp)</th><th>95% CI</th></tr></thead><tbody>${rows.map((r) => `<tr><td>${r.label}</td><td>${fmt.pp(r.coef / 100)}</td><td>${r.ci ? `${signedPP(r.ci[0])} to ${signedPP(r.ci[1])}` : "not shown"}</td></tr>`).join("")}${state.subgroup === "all" ? (() => { const c = D.t2[state.sample].months[state.panel]; return `<tr><td>Months on contraception</td><td>${c.coef.toFixed(3)} months</td><td>${(c.coef - 1.96 * c.se).toFixed(2)} to ${(c.coef + 1.96 * c.se).toFixed(2)}</td></tr>`; })() : ""}</tbody></table>`;
  };
  subscribe(fill); fill();
}
