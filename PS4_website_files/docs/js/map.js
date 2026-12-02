// map.js — section 2: world choropleth (World Bank births per woman),
// "guess first" slider, scroll-driven zoom world → West Africa → Burkina Faso,
// sparkline, keyboard-accessible country lookup.
import { D, dur, tip, fmt, reduceMotion } from "./state.js";

const WEST_AFRICA = ["BFA", "MLI", "NER", "GHA", "CIV", "TGO", "BEN", "NGA", "SEN", "GIN", "SLE", "LBR", "GMB", "GNB", "MRT", "TCD", "CMR"];
const RAMP = ["#F6EEDD", "#EFD3A0", "#E0A867", "#C8743F", "#9E4527", "#5E1F2A"];

export async function initMap() {
  const host = document.getElementById("map");
  const topo = await fetch("https://cdn.jsdelivr.net/npm/world-atlas@2.0.2/countries-110m.json").then((r) => r.json());
  const feats = topojson.feature(topo, topo.objects.countries).features
    .filter((f) => f.properties.name !== "Antarctica");
  feats.forEach((f) => { f.iso3 = D.iso[f.id] || D.iso["name:" + f.properties.name] || null; f.tfr = f.iso3 && D.tfr.countries[f.iso3] ? D.tfr.countries[f.iso3].v : null; });

  const W = 960, H = 560;
  const proj = d3.geoNaturalEarth1().fitExtent([[8, 8], [W - 8, H - 8]], { type: "FeatureCollection", features: feats });
  const path = d3.geoPath(proj);
  const color = d3.scaleQuantize().domain([1, 7]).range(RAMP);   // 6 classes of 1 birth each

  const svg = d3.select(host).append("svg").attr("viewBox", `0 0 ${W} ${H}`).attr("aria-hidden", "true");
  const g = svg.append("g");
  let revealed = false;
  const countries = g.selectAll("path.country").data(feats).join("path")
    .attr("class", "country").attr("d", path).attr("fill", "#E8DCC5")
    .on("pointermove pointerdown", (e, f) => tip(`<b>${f.tfr != null ? D.tfr.countries[f.iso3].name : f.properties.name}</b><br>${f.tfr != null ? (revealed ? f.tfr.toFixed(1) + " births per woman" : "Make your guess first ↑") : "no data"}`, e))
    .on("pointerleave", () => tip(null));

  const bfa = feats.find((f) => f.iso3 === "BFA");
  g.append("path").datum(bfa).attr("class", "bfa-outline").attr("d", path);
  const [cx, cy] = path.centroid(bfa);
  const pulse = g.append("circle").attr("class", "pulse").attr("cx", cx).attr("cy", cy).attr("r", 14);
  const label = g.append("text").attr("class", "map-label").attr("x", cx + 16).attr("y", cy - 12).text("Burkina Faso");

  // ---- legend with world / Burkina / guess markers ----
  const lg = d3.select("#map-legend").append("svg").attr("viewBox", "0 0 600 78").attr("aria-hidden", "true");
  const lx = d3.scaleLinear().domain([1, 7]).range([20, 580]);
  lg.selectAll("rect").data(RAMP).join("rect").attr("x", (d, i) => lx(1 + i)).attr("y", 26).attr("width", lx(2) - lx(1)).attr("height", 12).attr("fill", (d) => d);
  lg.append("g").attr("transform", "translate(0,38)").call(d3.axisBottom(lx).ticks(7).tickSize(4).tickFormat(d3.format("d"))).call((a) => a.select(".domain").remove());
  lg.append("text").attr("x", 300).attr("y", 76).attr("text-anchor", "middle").text("births per woman (lifetime, at current rates)");
  const marker = (cls, name, color) => {
    const m = lg.append("g").attr("class", cls).attr("opacity", 0);
    m.append("path").attr("d", "M0,26 l-5,-8 h10z").attr("fill", color);
    m.append("text").attr("y", 15).attr("text-anchor", "middle").attr("font-weight", 700).attr("fill", color).text(name);
    return m;
  };
  const mWorld = marker("m-world", "World " + fmt.dec1(D.tfr.world), "#231F4F");
  const mBfa = marker("m-bfa", "Burkina " + fmt.dec1(D.tfr.countries.BFA.v), "#1D6F84");
  const mGuess = marker("m-guess", "", "#B5541B");
  mWorld.attr("transform", `translate(${lx(D.tfr.world)},0)`);
  mBfa.attr("transform", `translate(${lx(D.tfr.countries.BFA.v)},0)`);

  // ---- guess slider ----
  const slider = document.getElementById("guess-slider"), out = document.getElementById("guess-val");
  const update = () => { out.textContent = (+slider.value).toFixed(1); mGuess.attr("transform", `translate(${lx(+slider.value)},0)`).attr("opacity", 1).select("text").text("You " + (+slider.value).toFixed(1)); };
  let touched = false;
  slider.addEventListener("input", () => { touched = true; update(); }); update();
  mGuess.attr("opacity", 0);
  document.getElementById("guess-reveal").addEventListener("click", () => { touched = true; update(); reveal(+slider.value); });

  function reveal(guess) {
    if (revealed) return;
    revealed = true;
    countries.transition().duration(dur(900)).delay((f) => (reduceMotion ? 0 : Math.max(0, (cx - path.centroid(f)[0]) ** 2 + (cy - path.centroid(f)[1]) ** 2) ** 0.5 * 1.2))
      .attr("fill", (f) => (f.tfr == null ? "#D8D2C6" : color(f.tfr)));
    mWorld.transition().duration(dur(500)).attr("opacity", 1);
    mBfa.transition().delay(dur(400)).duration(dur(500)).attr("opacity", 1);
    const actual = D.tfr.countries.BFA.v, diff = guess - actual;
    const msg = !touched ? "No guess? Here is the answer." : Math.abs(diff) < 0.3 ? "Spot on!" : diff > 0 ? "Lower than you guessed." : "Higher than you guessed.";
    if (!touched) mGuess.attr("opacity", 0);
    document.getElementById("guess-result").innerHTML =
      `${msg} ${touched ? `You guessed <b>${guess.toFixed(1)}</b>. ` : ""}The real figure is <b>${actual.toFixed(1)}</b> births per woman (${D.tfr.year}), against a world average of <b>${D.tfr.world.toFixed(1)}</b>. The women in this study say they <em>want</em> about ${fmt.dec1(D.facts.desired_children)}.`;
    document.getElementById("guess-reveal").textContent = "Revealed ✓";
    document.getElementById("guess-reveal").disabled = true;
  }
  // if the reader scrolls past without guessing, colour the map anyway at the 2nd step
  // ---- zoom ----
  const boundsOf = (fs) => path.bounds({ type: "FeatureCollection", features: fs });
  const views = {
    world: [[0, 0], [W, H]],
    westafrica: boundsOf(feats.filter((f) => WEST_AFRICA.includes(f.iso3))),
    bfa: (() => { const b = path.bounds(bfa); const pad = 70; return [[b[0][0] - pad * 1.6, b[0][1] - pad], [b[1][0] + pad * 1.6, b[1][1] + pad]]; })(),
  };
  function zoomTo(key) {
    const [[x0, y0], [x1, y1]] = views[key];
    const k = Math.min(W / (x1 - x0), H / (y1 - y0)) * (key === "world" ? 1 : 0.92);
    const tx = W / 2 - k * (x0 + x1) / 2, ty = H / 2 - k * (y0 + y1) / 2;
    g.transition().duration(dur(1200)).ease(d3.easeCubicInOut).attr("transform", `translate(${tx},${ty}) scale(${k})`)
;
    const rs = W / (host.clientWidth || W);           // svg units per screen pixel
    label.transition().duration(dur(1200)).attr("font-size", 14 * rs / k).attr("stroke-width", 3 * rs / k).attr("x", cx + 12 * rs / k).attr("y", cy - 12 * rs / k);
    pulse.transition().duration(dur(1200)).attr("r", 14 * rs / k).attr("stroke-width", 2.5 * rs / k);
  }

  zoomTo("world");
  // ---- sparkline ----
  sparkline();
  // ---- lookup ----
  const sel = document.getElementById("country-select");
  Object.entries(D.tfr.countries).sort((a, b) => a[1].name.localeCompare(b[1].name)).forEach(([k, c]) => sel.add(new Option(c.name, k)));
  sel.addEventListener("change", () => {
    const c = D.tfr.countries[sel.value];
    document.getElementById("country-out").textContent = c ? `${c.name}: ${c.v.toFixed(1)} births per woman (${D.tfr.year}), rank ${Object.keys(D.tfr.countries).indexOf(sel.value) + 1} of ${D.tfr.n_countries}.` : "";
    countries.classed("picked", (f) => f.iso3 === sel.value);
    if (c && !revealed) reveal(+slider.value);
  });

  return {
    step(key) { zoomTo(key); if (key !== "world" && !revealed) reveal(+slider.value); },
    revealNow: () => reveal(+slider.value),
  };
}

function sparkline() {
  const host = d3.select("#sparkline");
  const W = 420, H = 120, m = { t: 10, r: 70, b: 20, l: 26 };
  const s = D.tfr.series;
  const x = d3.scaleLinear().domain(d3.extent(s.BFA, (d) => d.year)).range([m.l, W - m.r]);
  const y = d3.scaleLinear().domain([0, 7.5]).range([H - m.b, m.t]);
  const svg = host.append("svg").attr("viewBox", `0 0 ${W} ${H}`).attr("aria-hidden", "true");
  svg.append("g").attr("class", "axis").attr("transform", `translate(0,${H - m.b})`).call(d3.axisBottom(x).ticks(4).tickFormat(d3.format("d")));
  svg.append("g").attr("class", "axis").attr("transform", `translate(${m.l},0)`).call(d3.axisLeft(y).ticks(3));
  const line = d3.line().x((d) => x(d.year)).y((d) => y(d.value));
  [["BFA", "#1D6F84", "Burkina Faso", null], ["WLD", "#231F4F", "World", "5 3"]].forEach(([k, c, name, dash]) => {
    svg.append("path").datum(s[k]).attr("fill", "none").attr("stroke", c).attr("stroke-width", 2.4).attr("stroke-dasharray", dash).attr("d", line);
    const last = s[k][s[k].length - 1];
    svg.append("text").attr("x", x(last.year) + 4).attr("y", y(last.value) + 4).attr("fill", c).attr("font-weight", 700).text(`${name} ${last.value.toFixed(1)}`);
  });
}
