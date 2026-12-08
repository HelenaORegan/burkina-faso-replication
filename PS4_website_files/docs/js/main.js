// main.js — boots the page: load data → bind numbers → build charts → wire scrollytelling.
import { loadData, bindAll, wireToggles, state, setState, subscribe, D, CONFIG } from "./state.js";
import { initMap } from "./map.js";
import { initFacts, initLottery } from "./facts.js";
import { kmChart, initKmControls, wireNumberToggles } from "./km.js";
import { coefChart, initSubgroups } from "./coef.js";
import { initCI } from "./ci.js";
import { initPhone } from "./phone.js";
import { initTable } from "./table.js";
import { initQuiz } from "./quiz.js";
import { initToc } from "./toc.js";

const ready = () => new Promise((r) => (document.readyState === "complete" ? r() : window.addEventListener("load", r)));

async function boot() {
  const loading = document.getElementById("loading");
  try {
    await ready();
    if (!window.d3 || !window.topojson || !window.scrollama) throw new Error("chart libraries could not be loaded (offline?)");
    await loadData();
    readUrlState();
    bindAll();
    document.getElementById("wb-link").href = D.tfr.source_url;
    wireToggles();
    wireNumberToggles();

    const facts = initFacts();
    initLottery();
    const km = kmChart("#km-main");
    initKmControls(km);
    kmChart("#km-mini", { mini: true });
    initSubgroups();
    coefChart("#coef-main");
    coefChart("#coef-mini", { mini: true });
    initCI();
    initPhone();
    initTable();
    initQuiz();
    initToc();
    const map = await initMap();

    // mobile: keep only the chart sticky, put the KM controls below the scrolly
    const mq = window.matchMedia("(max-width: 820px)");
    const placeKm = () => {
      const fig = document.querySelector("#km-scrolly .sticky-fig"), after = document.getElementById("km-after");
      const parts = ["#km-scrolly .controls", "#km-desc", "#km-scrolly .numbers-toggle", "#km-table"].map((s) => document.querySelector(s) || document.querySelector(s.replace("#km-scrolly ", "#km-after ")));
      parts.forEach((p) => (mq.matches ? after : fig).appendChild(p));
    };
    placeKm(); mq.addEventListener("change", placeKm);

    scrolly("#map-scrolly", (el) => map.step(el.dataset.step));
    scrolly("#facts-scrolly", (el) => facts.step(el.dataset.fact));
    scrolly("#km-scrolly", (el) => km.step(+el.dataset.km));

    subscribe(writeUrlState);
    loading.classList.add("done");
  } catch (err) {
    console.error(err);
    loading.textContent = "Sorry, something went wrong loading the charts: " + err.message;
    loading.classList.add("error");
  }
}

function scrolly(sel, onEnter) {
  const steps = document.querySelectorAll(`${sel} .step`);
  const s = scrollama();
  s.setup({ step: steps, offset: 0.6 }).onStepEnter(({ element }) => {
    steps.forEach((st) => st.classList.toggle("is-active", st === element));
    onEnter(element);
  });
  window.addEventListener("resize", () => s.resize());
}

// Shareable views (Streamlit-style): ?panel=B&sample=inperson&sg=afford
function readUrlState() {
  const q = new URLSearchParams(location.search);
  const patch = {};
  if (["A", "B"].includes(q.get("panel"))) patch.panel = q.get("panel");
  if (["full", "inperson"].includes(q.get("sample"))) patch.sample = q.get("sample");
  if (q.get("sg") && D.sg.some((g) => g.key === q.get("sg"))) patch.subgroup = q.get("sg");
  setState(patch);
}
function writeUrlState() {
  const q = new URLSearchParams();
  if (state.panel !== "A") q.set("panel", state.panel);
  if (state.sample !== "full") q.set("sample", state.sample);
  if (state.subgroup !== "all") q.set("sg", state.subgroup);
  const s = q.toString();
  history.replaceState(null, "", location.pathname + (s ? "?" + s : "") + location.hash);
}

boot();
