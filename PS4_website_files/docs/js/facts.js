// facts.js — section 3 (counters + 100-woman icon grid) and section 4 (lottery of health centres)
import { D, lookup, fmt, countTo, onVisible, dur, reduceMotion } from "./state.js";

const FACT_TITLES = {
  want_another: (v) => `${fmt.pct(v)} want another child`,
  using_modern: (v) => `${fmt.pct(v)} use modern contraception`,
  unmet_need: (v) => `${fmt.pct(v)} have an “unmet need”`,
  cannot_afford: (v) => `${fmt.pct(v)} say they can't afford it`,
  no_school: (v) => `${fmt.pct(v)} never went to school`,
};

export function initFacts() {
  // animated counters
  const box = document.getElementById("counters");
  onVisible(box, () => box.querySelectorAll("[data-count]").forEach((el) => {
    const v = lookup(el.dataset.count);
    countTo(el, v, { f: fmt[el.dataset.cfmt || "int"], ms: 1400 });
  }));
  box.querySelectorAll("[data-count]").forEach((el) => { el.textContent = fmt[el.dataset.cfmt || "int"](lookup(el.dataset.count)); });

  // waffle: 10 x 10 simple figures
  const W = 400, cols = 10, cell = W / cols;
  const svg = d3.select("#waffle").append("svg").attr("viewBox", `0 0 ${W} ${W}`).attr("aria-hidden", "true");
  const defs = svg.append("defs");
  const person = defs.append("symbol").attr("id", "woman").attr("viewBox", "0 0 20 20");
  person.append("circle").attr("cx", 10).attr("cy", 5).attr("r", 3.6);
  person.append("path").attr("d", "M10 9.5 C5 9.5 4 13 3.5 18.5 H16.5 C16 13 15 9.5 10 9.5Z");
  const cells = svg.selectAll("use").data(d3.range(100)).join("use").attr("href", "#woman")
    .attr("x", (i) => (i % cols) * cell + 3).attr("y", (i) => Math.floor(i / cols) * cell + 3)
    .attr("width", cell - 6).attr("height", cell - 6).attr("class", "w-off");
  const title = document.getElementById("waffle-title");
  const fig = document.getElementById("waffle");
  function show(key) {
    const v = D.facts[key], n = Math.round(v * 100);
    cells.transition().duration(dur(400)).delay((i) => (reduceMotion ? 0 : i * 6)).attr("class", (i) => (i < n ? "w-on" : "w-off"));
    title.textContent = FACT_TITLES[key](v);
    fig.setAttribute("aria-label", `${n} out of 100 icons filled: ${FACT_TITLES[key](v)}`);
  }
  show("want_another");
  return { step: show };
}

export function initLottery() {
  const host = d3.select("#centres");
  const W = 440, H = 190, cols = 10, cell = 22;
  const svg = host.append("svg").attr("viewBox", `0 0 ${W} ${H}`).attr("aria-hidden", "true");
  const n = D.facts.health_centres;
  const labelY = 16;
  svg.append("text").attr("x", 105).attr("y", labelY).attr("text-anchor", "middle").attr("font-weight", 700).attr("fill", "#1D6F84").text("Free (100%)");
  svg.append("text").attr("x", 335).attr("y", labelY).attr("text-anchor", "middle").attr("font-weight", 700).attr("fill", "#B5541B").text("10% discount");
  const pos = (i, grp) => {                  // position inside the group's 10x5 block
    const k = i % (n / 2);
    return [grp === "free" ? 10 + (k % cols) * (cell - 3) + 9 : 240 + (k % cols) * (cell - 3) + 9, 40 + Math.floor(k / cols) * cell + 9];
  };
  const startPos = (i) => [20 + (i % 20) * 20.5, 70 + Math.floor(i / 20) * 26];
  let order = d3.range(n);
  const dots = svg.selectAll("g.hc").data(d3.range(n)).join("g").attr("class", "hc");
  dots.append("rect").attr("x", -7).attr("y", -7).attr("width", 14).attr("height", 14).attr("rx", (i) => 2);
  dots.attr("transform", (i) => `translate(${startPos(i)})`).select("rect").attr("fill", "#8C8299");

  function draw() {
    order = d3.shuffle(d3.range(n));
    const grp = new Map(order.map((id, j) => [id, j < n / 2 ? "free" : "discount"]));
    const rank = new Map(order.map((id, j) => [id, j]));
    dots.interrupt().attr("transform", (i) => `translate(${startPos(i)})`).select("rect").attr("fill", "#8C8299").attr("rx", 2);
    dots.transition().delay((i) => (reduceMotion ? 0 : 300 + rank.get(i) * 14)).duration(dur(700)).ease(d3.easeCubicInOut)
      .attr("transform", (i) => `translate(${pos(rank.get(i), grp.get(i))})`)
      .select("rect").attr("fill", (i) => (grp.get(i) === "free" ? "#1D6F84" : "#B5541B")).attr("rx", (i) => (grp.get(i) === "free" ? 7 : 2));
  }
  onVisible(document.getElementById("centres"), draw, 0.5);

  // balance table (paper appendix Table A.1)
  const val = (b, x) => (b.unit === "share" ? fmt.pct(x) : b.unit === "years" ? x.toFixed(1) : x.toFixed(1));
  const bar = (b, x, col) => (b.unit === "share" ? `<span class="bal-bar" style="width:${Math.round(x * 60)}px;background:${col}"></span>` : "");
  document.getElementById("balance").innerHTML = `<table><thead><tr><th>Trait at baseline</th><th>10% group</th><th>Free group</th><th>p</th></tr></thead><tbody>${D.facts.balance.map((b) =>
    `<tr><td>${b.label}</td><td>${bar(b, b.c, "#B5541B")}${val(b, b.c)}</td><td>${bar(b, b.t, "#1D6F84")}${val(b, b.t)}</td><td>${b.p.toFixed(2)}${b.p < 0.05 ? " ⚠︎" : ""}</td></tr>`).join("")}</tbody></table>`;
  document.getElementById("redraw").addEventListener("click", draw);
}
