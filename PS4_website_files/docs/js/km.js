// km.js — section 5 main chart + mini chart in section 8.
// Kaplan–Meier "share of women without a new birth", two arms, 95% CI bands,
// time scrubber, CI switch; listens to the global sample (full / in-person).
import { D, state, subscribe, setState, dur, tip, ARM, fmt } from "./state.js";

export function kmChart(sel, { mini = false } = {}) {
  const host = d3.select(sel);
  const cw = host.node().clientWidth || 640;
  const W = Math.round(Math.max(320, Math.min(mini ? 460 : 640, cw))), H = Math.round(W * (mini ? 0.6 : 0.62));
  const m = { t: 16, r: W < 520 ? 12 : 24, b: 42, l: W < 520 ? 44 : 52 };
  const x = d3.scaleLinear().domain([0, 40]).range([m.l, W - m.r]);
  const y = d3.scaleLinear().domain([0, 1]).range([H - m.b, m.t]);
  const svg = host.append("svg").attr("viewBox", `0 0 ${W} ${H}`);
  svg.append("g").attr("class", "grid").attr("transform", `translate(${m.l},0)`)
    .call(d3.axisLeft(y).ticks(4).tickSize(-(W - m.l - m.r)).tickFormat("")).call((g) => g.select(".domain").remove());
  svg.append("g").attr("class", "axis").attr("transform", `translate(0,${H - m.b})`).call(d3.axisBottom(x).tickValues([0, 9, 12, 24, 36, 40]));
  svg.append("g").attr("class", "axis").attr("transform", `translate(${m.l},0)`).call(d3.axisLeft(y).ticks(4).tickFormat(d3.format(".0%")));
  svg.append("text").attr("x", (m.l + W - m.r) / 2).attr("y", H - 6).attr("text-anchor", "middle").text("Months since the baseline survey (2018)");
  if (!mini && W >= 520) svg.append("text").attr("transform", `translate(14,${(H - m.b + m.t) / 2}) rotate(-90)`).attr("text-anchor", "middle").text("Still without a new baby");

  const bands = svg.append("g"), lines = svg.append("g"), marks = svg.append("g");
  const area = d3.area().curve(d3.curveStepAfter).x((d) => x(d.t)).y0((d) => y(d.lo)).y1((d) => y(d.hi));
  const line = d3.line().curve(d3.curveStepAfter).x((d) => x(d.t)).y((d) => y(d.s));
  const arms = ["discount", "free"];
  const cursor = svg.append("g").attr("class", "cursor");
  cursor.append("line").attr("y1", m.t).attr("y2", H - m.b).attr("stroke", "#231F4F").attr("stroke-width", 1.5).attr("stroke-dasharray", "3 3");
  const dotsG = cursor.append("g");
  const annot = svg.append("g").attr("class", "annot").attr("opacity", 0);

  let visible = mini ? 2 : 0;    // how many arms are drawn (scroll steps)
  let showAnnot = mini;

  // hover/tap anywhere on the plot to move the time cursor
  svg.append("rect").attr("x", m.l).attr("y", m.t).attr("width", W - m.l - m.r).attr("height", H - m.t - m.b).attr("fill", "transparent")
    .on("pointermove pointerdown", (e) => {
      const [px] = d3.pointer(e); const t = Math.max(0, Math.min(40, Math.round(x.invert(px))));
      setState({ month: t });
      const p = ptsAt(t);
      tip(`<b>Month ${t}</b><br>Free: ${fmt.pct1(p.free.s)}<br>10%: ${fmt.pct1(p.discount.s)}`, e);
    })
    .on("pointerleave", () => tip(null));

  const curves = () => Object.fromEntries(D.km[state.sample].curves.map((c) => [c.arm, c.points]));
  const ptsAt = (t) => { const c = curves(); return { free: c.free.find((p) => p.t === t), discount: c.discount.find((p) => p.t === t) }; };

  function render(animate = true) {
    const c = curves(), T = animate ? dur(800) : 0;
    const shown = arms.slice(0, visible);
    bands.selectAll("path").data(shown, (d) => d).join(
      (en) => en.append("path").attr("fill", (a) => ARM[a].color).attr("opacity", 0).attr("d", (a) => area(c[a])),
    ).transition().duration(T).attr("d", (a) => area(c[a])).attr("opacity", state.showCI ? 0.18 : 0);
    lines.selectAll("path").data(shown, (d) => d).join(
      (en) => en.append("path").attr("fill", "none").attr("stroke", (a) => ARM[a].color).attr("stroke-width", mini ? 2.4 : 3)
        .attr("stroke-dasharray", (a) => ARM[a].dash).attr("d", (a) => line(c[a]))
        .call((p) => { if (T) { p.attr("opacity", 0).transition("fade").duration(T).attr("opacity", 1); } }),
    ).transition().duration(T).attr("d", (a) => line(c[a]));
    // end labels (direct labelling, no legend lookup needed)
    marks.selectAll("text").data(shown, (d) => d).join("text").attr("font-weight", 700).attr("fill", (a) => ARM[a].color)
      .attr("text-anchor", "end").attr("x", x(40) - 2)
      .transition().duration(T).attr("y", (a) => y(c[a].find((p) => p.t === 36).s) + (a === "free" ? -12 : 20))
      .text((a) => ARM[a].label);
    cursor.attr("display", visible ? null : "none");
    moveCursor(state.month);
    // annotation at 36 months
    const p36 = ptsAt(36);
    annot.selectAll("*").remove();
    if (!mini && visible === 2) {
      annot.append("text").attr("x", x(36) - 8).attr("y", y(0.2)).attr("text-anchor", "end").attr("font-weight", 700).attr("fill", "#231F4F")
        .text(`After 3 years: ${fmt.pct1(p36.free.s)} vs ${fmt.pct1(p36.discount.s)}`);
      annot.append("text").attr("x", x(36) - 8).attr("y", y(0.2) + 18).attr("text-anchor", "end").attr("fill", "#231F4F").text("practically the same");
      annot.append("path").attr("d", `M${x(36)},${y(0.2) - 16} L${x(36)},${y(Math.min(p36.free.s, p36.discount.s)) + 10}`).attr("stroke", "#231F4F").attr("stroke-width", 1.5).attr("fill", "none");
    }
    annot.transition().duration(dur(500)).attr("opacity", showAnnot ? 1 : 0);
  }

  function moveCursor(t) {
    const p = ptsAt(t), shown = arms.slice(0, visible);
    cursor.select("line").attr("x1", x(t)).attr("x2", x(t));
    dotsG.selectAll("path").data(shown, (d) => d).join("path")
      .attr("d", (a) => d3.symbol(ARM[a].shape === "circle" ? d3.symbolCircle : d3.symbolSquare, 70)())
      .attr("fill", (a) => ARM[a].color).attr("stroke", "#fff").attr("stroke-width", 1.5)
      .attr("transform", (a) => `translate(${x(t)},${y(p[a].s)})`);
  }

  function describe() {
    const p = ptsAt(36), k = D.km[state.sample];
    host.attr("aria-label", `Kaplan-Meier chart, ${state.sample === "full" ? "all women" : "in-person interviews only"}: after 36 months ${fmt.pct1(p.free.s)} of the free group and ${fmt.pct1(p.discount.s)} of the 10% group were still without a new baby. Log-rank p = ${k.logrank_p}.`);
  }

  subscribe((s, patch) => {
    if ("sample" in patch || "showCI" in patch) { render(true); describe(); }
    if ("month" in patch) moveCursor(s.month);
  });
  render(false); describe();
  return {
    step(n) { visible = Math.min(2, n); showAnnot = n >= 4; if (n >= 3) setState({ showCI: true }); render(true); },
    ptsAt,
  };
}

export function initKmControls(chart) {
  const slider = document.getElementById("km-time"), out = document.getElementById("km-time-out");
  const ci = document.getElementById("km-ci");
  ci.setAttribute("role", "switch");
  slider.addEventListener("input", () => setState({ month: +slider.value }));
  ci.addEventListener("change", () => setState({ showCI: ci.checked }));
  const upd = () => {
    const p = chart.ptsAt(state.month);
    slider.value = state.month; out.textContent = state.month; ci.checked = state.showCI;
    document.getElementById("ro-free").textContent = fmt.pct1(p.free.s);
    document.getElementById("ro-disc").textContent = fmt.pct1(p.discount.s);
    const gap = Math.round((p.free.s - p.discount.s) * 1000) / 10;
    document.getElementById("ro-gap").textContent = (gap > 0 ? "+" : gap < 0 ? "−" : "") + Math.abs(gap).toFixed(1);
    const k = D.km[state.sample];
    document.getElementById("km-n-note").textContent = `N = ${fmt.int(k.N)} women${state.sample === "inperson" ? " (in-person interviews only)" : ""}; log-rank test p = ${k.logrank_p.toFixed(3)}.`;
  };
  subscribe(upd); upd();

  // numbers table (text alternative)
  const tbl = document.getElementById("km-table");
  const fill = () => {
    const c = Object.fromEntries(D.km[state.sample].curves.map((cv) => [cv.arm, cv.points]));
    const rows = [0, 6, 9, 12, 18, 24, 30, 36].map((t) => {
      const f = c.free.find((p) => p.t === t), d = c.discount.find((p) => p.t === t);
      return `<tr><td>${t}</td><td>${fmt.pct1(f.s)} <small>[${fmt.pct1(f.lo)}–${fmt.pct1(f.hi)}]</small></td><td>${fmt.pct1(d.s)} <small>[${fmt.pct1(d.lo)}–${fmt.pct1(d.hi)}]</small></td></tr>`;
    }).join("");
    tbl.innerHTML = `<table><thead><tr><th>Month</th><th>Free (95% CI)</th><th>10% (95% CI)</th></tr></thead><tbody>${rows}</tbody></table>`;
  };
  subscribe((s, p) => { if ("sample" in p) fill(); }); fill();
}

// generic "Show the numbers" toggles
export function wireNumberToggles() {
  document.querySelectorAll(".numbers-toggle").forEach((b) => b.addEventListener("click", () => {
    const t = document.getElementById(b.getAttribute("aria-controls"));
    const open = t.hidden; t.hidden = !open; b.setAttribute("aria-expanded", String(open));
    b.textContent = open ? "Hide the numbers" : "Show the numbers";
  }));
}
