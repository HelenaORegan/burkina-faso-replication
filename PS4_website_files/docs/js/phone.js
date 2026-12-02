// phone.js — section 8: "Hang up the phone" robustness check.
// Hanging up switches the whole page to the in-person-only sample (global state),
// animates N, and shows Streamlit-style metric cards with deltas vs. the full sample.
import { D, state, setState, subscribe, countTo, fmt, ciPP, isSig, reduceMotion, signedPP } from "./state.js";

export function initPhone() {
  const btn = document.getElementById("hangup");
  const phone = document.getElementById("phone-svg");
  const nEl = document.getElementById("n-counter");
  if (reduceMotion) phone.classList.remove("ringing");
  nEl.textContent = fmt.int(D.t2.full.birth.N);

  btn.addEventListener("click", () => setState({ sample: state.sample === "full" ? "inperson" : "full" }));

  let last = state.sample;
  const upd = () => {
    const ip = state.sample === "inperson";
    btn.textContent = ip ? "Pick up again" : "Hang up the phone";
    btn.setAttribute("aria-pressed", String(ip));
    phone.classList.toggle("hung", ip);
    phone.classList.toggle("ringing", !ip && !reduceMotion);
    phone.setAttribute("aria-label", ip ? "A telephone with the handset hung up" : "An old telephone, ringing");
    if (last !== state.sample) countTo(nEl, D.t2[state.sample].birth.N, { from: D.t2[last].birth.N, ms: 1200 });
    last = state.sample;
    metrics();
  };

  function metrics() {
    const P = state.panel, f = D.t2.full, s = D.t2[state.sample];
    const card = (label, now, base, f2, unit, invert = false) => {
      const d = now - base;
      const cls = Math.abs(d) < 1e-9 ? "flat" : (d > 0) !== invert ? "up" : "down";
      const delta = state.sample === "full" ? "full sample" : `${d > 0 ? "▲" : d < 0 ? "▼" : "•"} ${f2(Math.abs(d))}${unit} vs all women`;
      return `<div class="metric"><span class="ml">${label}</span><span class="mv">${f2(now, true)}${unit}</span><span class="md ${state.sample === "full" ? "flat" : cls}">${delta}</span></div>`;
    };
    const pp = (v, signed) => { const r = Math.round(v * 1000) / 10; return signed ? (r > 0 ? "+" : r < 0 ? "−" : "") + Math.abs(r).toFixed(1) : Math.abs(r).toFixed(1); };
    const wid = (c) => { const [lo, hi] = ciPP(c); return (hi - lo) / 100; };
    document.getElementById("phone-metrics").innerHTML =
      card("Women in the analysis", s.birth.N, f.birth.N, (v) => fmt.int(v), "") +
      card("Effect on having a baby", s.birth[P].coef, f.birth[P].coef, pp, " pp") +
      card("Effect on voucher use", s.voucher[P].coef, f.voucher[P].coef, pp, " pp");
    const b = s.birth[P], v = s.voucher[P], [lo, hi] = ciPP(b);
    document.getElementById("phone-verdict").innerHTML = state.sample === "full"
      ? `All women: births ${fmt.pp(b.coef)} pp (95% CI ${signedPP(lo)} to ${signedPP(hi)}), voucher use ${fmt.pp(v.coef)} pp. Hang up to see what changes.`
      : `<b>Same conclusion.</b> Births: ${fmt.pp(b.coef)} pp, still ${isSig(b) ? "significant" : "not significant"} (95% CI ${signedPP(lo)} to ${signedPP(hi)}). The interval is <b>wider</b> (${(wid(b) * 100).toFixed(1)} vs ${(wid(f.birth[P]) * 100).toFixed(1)} points) because fewer women means more uncertainty. Voucher use rises to ${fmt.pp(v.coef)} pp.<br><span class="badge paper">from the paper</span> The authors ran a similar check, excluding villages affected by insecurity (appendix Table A.7): births ${fmt.pp(D.sgx.insecurity.birth)} pp (SE ${D.sgx.insecurity.birth_se.toFixed(3)}), voucher use ${fmt.pp(D.sgx.insecurity.voucher)} pp, N = ${fmt.int(D.sgx.insecurity.N)}. That is almost identical to ours.`;
  }
  subscribe((s, p) => { if ("sample" in p || "panel" in p) upd(); });
  upd();
}
