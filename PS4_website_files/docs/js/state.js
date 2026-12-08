// state.js — loads all data, holds shared UI state, binds numbers into prose.
// Every number on the page comes from docs/data/*.json (or is computed from it here).

export const CONFIG = {
  authors: "Ilaria Kissling, Sophie Hipfinger, Helena O'Regan",   // shown at the top and in the footer
  repo: "https://github.com/HelenaORegan/burkina-faso-replication",
  paper: "https://doi.org/10.1257/aer.20241305",
  icpsr: "https://doi.org/10.3886/E215841V1",
};

export const reduceMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
export const dur = (ms) => (reduceMotion ? 0 : ms);

// ---------- shared state with tiny pub/sub ----------
const listeners = new Set();
export const state = { panel: "A", sample: "full", subgroup: "all", showCI: true, month: 36 };
export function setState(patch) {
  let changed = false;
  for (const k in patch) if (state[k] !== patch[k]) { state[k] = patch[k]; changed = true; }
  if (changed) listeners.forEach((fn) => fn(state, patch));
}
export function subscribe(fn) { listeners.add(fn); return () => listeners.delete(fn); }

// ---------- formatting ----------
export const fmt = {
  pp: (x) => signed(round1(x * 100)),               // share -> signed percentage points
  ppAbs: (x) => round1(Math.abs(x * 100)).toFixed(1),
  pct: (x) => Math.round(x * 100) + "%",
  pct1: (x) => (Math.round(x * 1000) / 10).toFixed(1) + "%",
  dec3: (x) => signed3(x),
  dec1: (x) => (+x).toFixed(1),
  dec2: (x) => (+x).toFixed(2),
  int: (x) => Math.round(x).toLocaleString("en-US"),
  raw: (x) => String(x),
  s1: (x) => signed(x),   // already in pp, signed with a true minus
  ord: (n) => n + (["th","st","nd","rd"][((n % 100) - 20) % 10] || ["th","st","nd","rd"][n % 100] || "th"),
};
function round1(x) { return Math.round(x * 10) / 10; }
function signed(x) { const s = Math.abs(x).toFixed(1); return x < 0 ? "−" + s : x > 0 ? "+" + s : s; }
function signed3(x) { const s = Math.abs(x).toFixed(3); return x < 0 ? "−" + s : s; }
// 95% CI in percentage points, rounded to 0.1 (computed from coef and se to avoid float edge cases)
export function ciPP(c) {
  const lo = Math.round((c.coef - 1.96 * c.se) * 1000) / 10;
  const hi = Math.round((c.coef + 1.96 * c.se) * 1000) / 10;
  return [lo, hi];
}
export const signedPP = (x) => signed(x);
export const isSig = (c) => Math.abs(c.coef / c.se) > 1.96;

// ---------- data ----------
export const D = {};
export async function loadData() {
  const get = (f) => fetch("data/" + f).then((r) => { if (!r.ok) throw new Error(f); return r.json(); });
  const [t2, km, sg, facts, tfr, iso] = await Promise.all(
    ["table2.json", "km_curve.json", "subgroups.json", "baseline_facts.json", "tfr_world.json", "iso_numeric.json"].map(get));
  const byKey = (rows) => Object.fromEntries(rows.map((r) => [r.key, r]));
  D.t2 = { full: byKey(t2.full), inperson: byKey(t2.inperson), paper: byKey(t2.paper), note: t2.replication_note };
  D.t2rows = t2.full.map((r) => r.key);
  D.km = km;
  D.sg = sg.groups;
  D.sgx = { insecurity: sg.authors_insecurity, attrition: sg.attrition };
  D.facts = facts;
  D.tfr = tfr;
  D.iso = iso;
  // derived numbers used in the prose
  const kmAt = (sample, arm, t) => km[sample].curves.find((c) => c.arm === arm).points.find((p) => p.t === t).s;
  const b = D.t2.full.birth.A;
  D.derived = {
    km36_discount: kmAt("full", "discount", 36),
    km36_free: kmAt("full", "free", 36),
    km36_gap: Math.abs(kmAt("full", "free", 36) - kmAt("full", "discount", 36)),
    birth_rel: b.coef / D.t2.full.birth.control_mean,
    birth_t: Math.abs(b.coef / b.se),
    birth_ci_lo: ciPP(b)[0], birth_ci_hi: ciPP(b)[1],
    births_per100: Math.round(Math.abs(b.coef) * 100),
    births_per100_max: Math.round(Math.abs(ciPP(b)[0])),
    wald_voucher: b.coef / D.t2.full.voucher.A.coef,
    tfr_bfa: tfr.countries.BFA.v,
    tfr_bfa_1990: tfr.series.BFA[0].value,
    tfr_ratio: tfr.countries.BFA.v / tfr.world,
    top5: Object.entries(tfr.countries).slice(0, 5).map(([, c]) => c.name.replace(", Fed. Rep.", "").replace(", Dem. Rep.", " (DR)")).join(", "),
    n_drop: D.t2.full.birth.N - D.t2.inperson.birth.N,
    km_inperson_N: km.inperson.N,
  };
  return D;
}

export function lookup(path) {
  return path.split(".").reduce((o, k) => (o == null ? undefined : o[k]), D);
}

// Fill every <span data-bind="path" data-fmt="pp"> with the number from the JSON.
export function bindAll(root = document) {
  root.querySelectorAll("[data-bind]").forEach((el) => {
    const v = lookup(el.dataset.bind);
    if (v === undefined) { console.warn("missing data for", el.dataset.bind); el.textContent = "?"; return; }
    el.textContent = (fmt[el.dataset.fmt || "raw"] || fmt.raw)(v);
  });
  root.querySelectorAll("[data-config]").forEach((el) => {
    const v = CONFIG[el.dataset.config];
    if (el.tagName === "A") el.href = v; else el.textContent = v;
  });
}

// Keep every toggle button group in sync with state (aria-pressed)
export function wireToggles() {
  document.querySelectorAll("[data-set]").forEach((btn) => {
    btn.addEventListener("click", () => {
      const [k, v] = btn.dataset.set.split(":");
      setState({ [k]: v });
    });
  });
  const sync = () => document.querySelectorAll("[data-set]").forEach((btn) => {
    const [k, v] = btn.dataset.set.split(":");
    btn.setAttribute("aria-pressed", String(state[k] === v));
  });
  subscribe(sync); sync();
}

// Tooltip shared by all charts
let tipEl;
export function tip(html, evt) {
  if (!tipEl) { tipEl = document.createElement("div"); tipEl.className = "tooltip"; tipEl.setAttribute("role", "status"); document.body.appendChild(tipEl); }
  if (!html) { tipEl.style.opacity = 0; return; }
  tipEl.innerHTML = html;
  tipEl.style.opacity = 1;
  const pad = 14, w = tipEl.offsetWidth, h = tipEl.offsetHeight;
  let x = evt.clientX + pad, y = evt.clientY + pad;
  if (x + w > window.innerWidth - 8) x = evt.clientX - w - pad;
  if (y + h > window.innerHeight - 8) y = evt.clientY - h - pad;
  tipEl.style.transform = `translate(${Math.max(4, x)}px, ${Math.max(4, y)}px)`;
}

// Animated number counter (respects reduced motion)
export function countTo(el, to, { from = 0, ms = 1200, f = fmt.int } = {}) {
  if (reduceMotion || ms === 0) { el.textContent = f(to); return; }
  const start = performance.now();
  const step = (now) => {
    const k = Math.min(1, (now - start) / ms), e = 1 - Math.pow(1 - k, 3);
    el.textContent = f(from + (to - from) * e);
    if (k < 1) requestAnimationFrame(step);
  };
  requestAnimationFrame(step);
}

// Run fn once when el scrolls into view
export function onVisible(el, fn, threshold = 0.35) {
  const io = new IntersectionObserver((es) => es.forEach((e) => { if (e.isIntersecting) { fn(); io.disconnect(); } }), { threshold });
  io.observe(el);
}

export const COLORS = { discount: "#B5541B", free: "#1D6F84", ink: "#231F4F", muted: "#6B6478", grid: "#E2D3B8" };
export const ARM = {
  discount: { label: "10% discount", color: COLORS.discount, dash: "7 4", shape: "square" },
  free: { label: "Free (100%)", color: COLORS.free, dash: null, shape: "circle" },
};
