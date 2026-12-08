// ci.js — section 7: the 95% CI for the birth effect drawn as a band on a number line.
// The band grows from the point estimate when it scrolls into view; the region
// below the lower bound is shaded as "ruled out by the data".
import { D, ciPP, dur, onVisible, fmt, signedPP } from "./state.js";

export function initCI() {
  const c = D.t2.full.birth.A, [lo, hi] = ciPP(c), est = Math.round(c.coef * 1000) / 10;
  const W = Math.round(Math.max(320, Math.min(760, document.getElementById("ci-scale").clientWidth || 760))), H = 170, m = { l: 20, r: 20 };
  const x = d3.scaleLinear().domain([-8, 4]).range([m.l, W - m.r]);
  const svg = d3.select("#ci-scale").append("svg").attr("viewBox", `0 0 ${W} ${H}`);
  const yb = 78;
  svg.append("g").attr("class", "axis").attr("transform", `translate(0,${yb + 34})`).call(d3.axisBottom(x).ticks(W < 520 ? 6 : 12).tickFormat((d) => (d > 0 ? "+" : "") + d));
  svg.append("text").attr("x", W / 2).attr("y", H - 8).attr("text-anchor", "middle").text("Change in the chance of having a baby (percentage points)");
  svg.append("rect").attr("x", x(-8)).attr("width", x(lo) - x(-8)).attr("y", yb - 26).attr("height", 52).attr("fill", "#B5541B").attr("opacity", 0.08);
  svg.append("text").attr("x", x(-8) + 6).attr("y", yb - 32).attr("fill", "#8a3f12").attr("font-size", 12).text("ruled out by the data");
  const band = svg.append("rect").attr("x", x(est)).attr("width", 0).attr("y", yb - 18).attr("height", 36).attr("rx", 18).attr("fill", "#1D6F84").attr("opacity", 0.25);
  svg.append("line").attr("class", "zero").attr("x1", x(0)).attr("x2", x(0)).attr("y1", yb - 40).attr("y2", yb + 34);
  svg.append("text").attr("x", x(0) + 5).attr("y", yb - 30).attr("font-size", 12).attr("font-weight", 700).text("no effect");
  const dot = svg.append("circle").attr("cx", x(est)).attr("cy", yb).attr("r", 9).attr("fill", "#1D6F84").attr("opacity", 0);
  const lab = svg.append("g").attr("opacity", 0);
  lab.append("text").attr("x", x(est)).attr("y", yb + 4).attr("dy", -16).attr("text-anchor", "middle").attr("font-weight", 700).attr("fill", "#1D6F84").text(`best guess ${fmt.pp(c.coef)}`);
  lab.append("text").attr("x", x(lo)).attr("y", yb + 30).attr("text-anchor", "middle").attr("font-weight", 700).attr("font-size", 12).text(signedPP(lo));
  lab.append("text").attr("x", x(hi)).attr("y", yb + 30).attr("text-anchor", "middle").attr("font-weight", 700).attr("font-size", 12).text(signedPP(hi));

  onVisible(document.getElementById("ci-scale"), () => {
    dot.transition().duration(dur(400)).attr("opacity", 1);
    band.transition().delay(dur(300)).duration(dur(1100)).ease(d3.easeCubicOut).attr("x", x(lo)).attr("width", x(hi) - x(lo));
    lab.transition().delay(dur(1200)).duration(dur(500)).attr("opacity", 1);
  }, 0.5);
}
