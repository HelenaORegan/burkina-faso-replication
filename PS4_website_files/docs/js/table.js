// table.js — section 9: the required results table (Table 2 / 2b) with toggles:
// Panel A/B, full sample / in-person only, and the paper's numbers side by side.
// Clicking a row highlights the same outcome in the coefficient chart (cross-filter).
import { D, state, subscribe, setState, fmt, isSig } from "./state.js";

export function initTable() {
  const tbl = document.getElementById("results-table");
  const cap = document.getElementById("table-caption");
  const paperBox = document.getElementById("show-paper");
  paperBox.setAttribute("role", "switch");
  let showPaper = false;
  paperBox.addEventListener("change", () => { showPaper = paperBox.checked; render(true); });

  const effect = (r, c) => r.unit === "months"
    ? `${c.coef < 0 ? "−" : "+"}${Math.abs(c.coef).toFixed(2)} months`
    : `${fmt.pp(c.coef)} pp`;
  const ci = (r, c) => {
    const lo = c.coef - 1.96 * c.se, hi = c.coef + 1.96 * c.se;
    return r.unit === "months" ? `${lo.toFixed(2)} to ${hi.toFixed(2)}` : `${(Math.round(lo * 1000) / 10).toFixed(1)} to ${(Math.round(hi * 1000) / 10).toFixed(1)}`;
  };
  const sig = (c) => isSig(c)
    ? `<span class="sig yes"><svg width="14" height="14" aria-hidden="true"><circle cx="7" cy="7" r="6" fill="#1D6F84"/><path d="M4 7l2 2 4-4" stroke="#fff" stroke-width="1.8" fill="none"/></svg>Clear effect</span>`
    : `<span class="sig no"><svg width="14" height="14" aria-hidden="true"><circle cx="7" cy="7" r="5.5" fill="none" stroke="#6B6478" stroke-width="1.5"/><path d="M4.5 7h5" stroke="#6B6478" stroke-width="1.5"/></svg>No detectable effect</span>`;

  function render(flash = false) {
    const P = state.panel, S = state.sample;
    const paperOK = showPaper && S === "full";
    cap.textContent = `Effect of the free voucher (vs 10% voucher). ${S === "full" ? "All women" : "In-person interviews only"}. ${P === "A" ? "Panel A: endline controls only." : "Panel B: endline + 21 baseline controls."}${showPaper && S !== "full" ? " (The paper has no in-person-only table, so its numbers are hidden.)" : ""}`;
    const head = `<thead><tr><th scope="col">Outcome</th><th scope="col">Effect of free voucher</th><th scope="col">95% CI</th><th scope="col">Verdict</th>${paperOK ? '<th scope="col" class="paper-col">Paper</th>' : ""}<th scope="col">N</th><th scope="col">10% group average</th></tr></thead>`;
    const body = D.t2rows.map((k) => {
      const r = D.t2[S][k], c = r[P], pr = D.t2.paper[k][P];
      const main = k === "birth";
      const avg = r.unit === "months" ? `${r.control_mean.toFixed(1)} months` : fmt.pct1(r.control_mean);
      return `<tr data-key="${k}" class="${state.hl === k ? "hl" : ""}" tabindex="0">
        <th scope="row">${r.label}${main ? ' <span class="badge ours">main result</span>' : ""}</th>
        <td class="${main ? "main-cell" : ""}">${effect(r, c)}<span class="cell-sub">coef ${fmt.dec3(c.coef)} (SE ${c.se.toFixed(3)})</span></td>
        <td>${ci(r, c)}</td><td>${sig(c)}</td>
        ${paperOK ? `<td class="paper-col">${fmt.dec3(pr.coef)}<span class="cell-sub">(${pr.se.toFixed(3)})</span></td>` : ""}
        <td>${fmt.int(P === "A" ? r.N : r.N)}</td><td>${avg}</td></tr>`;
    }).join("");
    tbl.innerHTML = `<caption id="table-caption">${cap.textContent}</caption>${head}<tbody>${body}</tbody>`;
    tbl.querySelectorAll("tbody tr").forEach((tr) => {
      const go = () => setState({ hl: state.hl === tr.dataset.key ? null : tr.dataset.key });
      tr.addEventListener("click", go);
      tr.addEventListener("keydown", (e) => { if (e.key === "Enter" || e.key === " ") { e.preventDefault(); go(); } });
      if (flash) tr.querySelectorAll("td").forEach((td) => { td.classList.remove("flash"); void td.offsetWidth; td.classList.add("flash"); });
    });
  }
  subscribe((s, p) => { if ("panel" in p || "sample" in p) render(true); if ("hl" in p) tbl.querySelectorAll("tbody tr").forEach((tr) => tr.classList.toggle("hl", tr.dataset.key === s.hl)); });
  render();
}
