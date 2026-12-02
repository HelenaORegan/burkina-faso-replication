// quiz.js — section 11: three exam-style questions. Hint first, then the model answer
// (the answer stays locked until the hint has been opened). Numbers come from the JSON.
import { D, fmt, ciPP } from "./state.js";

export function initQuiz() {
  const b = D.t2.full.birth.A, v = D.t2.full.voucher.A, c3 = D.t2.full.contra.A;
  const bi = D.t2.inperson.birth.A;
  const cm = D.t2.full.birth.control_mean;
  const t = Math.abs(b.coef / b.se), lo = b.coef - 1.96 * b.se, hi = b.coef + 1.96 * b.se;
  const rel = b.coef / cm, wald = b.coef / v.coef;
  const f3 = (x) => (x < 0 ? "−" : "") + Math.abs(x).toFixed(3);

  const Q = [
    {
      level: "Easy · Interpretation",
      q: `<p>In Table 2, Panel A, the coefficient on <i>Full subsidy</i> for “had a live birth since baseline” is <b>${f3(b.coef)}</b> (SE ${b.se.toFixed(3)}). The control-group (10% subsidy) mean is ${cm.toFixed(3)}.</p>
        <ol type="a"><li>Interpret the coefficient in words, both in absolute terms and relative to the control mean.</li>
        <li>Is it statistically significant at the 5% level? Construct the 95% confidence interval.</li>
        <li>Why do the authors estimate the effect of being <i>offered</i> the subsidy (intention-to-treat) rather than comparing women who actually used contraception with women who did not?</li></ol>`,
      hint: "The outcome is a 0/1 variable, so the coefficient is a difference in probabilities. For (c), ask yourself who chooses to use contraception.",
      a: `<ol type="a"><li>Being offered free (instead of 10%-subsidised) contraception lowers the probability of a live birth over the study period by ${Math.abs(b.coef * 100).toFixed(1)} percentage points. Relative to the control mean of ${(cm * 100).toFixed(1)}%, that is a change of −${Math.abs(rel * 100).toFixed(1)}%, i.e. about ${Math.abs(rel * 100).toFixed(1)}% fewer women giving birth.</li>
        <li>t = ${f3(b.coef)} / ${b.se.toFixed(3)} ≈ ${t.toFixed(2)} &lt; 1.96, so it is <b>not</b> significant at 5%. 95% CI = ${f3(b.coef)} ± 1.96 × ${b.se.toFixed(3)} ≈ [${f3(lo)}, ${f3(hi)}]. We can rule out reductions larger than about ${Math.abs(Math.round(lo * 1000) / 10).toFixed(1)} pp.</li>
        <li>Only the <i>offer</i> was randomised. Women who choose to use contraception differ systematically from non-users (desired fertility, age, education, partner's wishes…). Comparing users with non-users reintroduces this selection bias. The ITT compares the randomised groups, so it keeps the identification from the lottery and answers the policy question “what happens if we offer free contraception?”.</li></ol>`,
    },
    {
      level: "Medium · Robustness & measurement",
      q: `<p>${fmt.pct(D.facts.phone_share)} of villages were surveyed by phone at endline because of insecurity. Attrition was ${fmt.pct(D.facts.attrition_phone)} among phone villages vs ${fmt.pct(D.facts.attrition_inperson)} in person. Our in-person-only regression gives ${f3(bi.coef)} (SE ${bi.se.toFixed(3)}) for live births.</p>
        <ol type="a"><li>Why do the authors include a phone-survey dummy as a control, and why does it drop out of our in-person-only regression?</li>
        <li>Under which condition does differential attrition bias the treatment effect? Why is “attrition rates are balanced between arms” not a sufficient argument?</li>
        <li>Our in-person-only estimate has a larger standard error. Why? Can we conclude that the phone survey biased the original estimate?</li></ol>`,
      hint: "Think about what is constant within a subsample, about who drops out (not just how many), and about what makes the in-person villages special.",
      a: `<ol type="a"><li>Survey mode can shift reported outcomes (shorter questionnaire, social desirability on the phone). The dummy absorbs these mode-level differences and improves precision. In the in-person subsample it equals 0 for everyone, so it is perfectly collinear with the intercept and is dropped.</li>
        <li>Attrition biases the ITT if the <i>composition</i> of drop-outs differs by arm in ways related to fertility, e.g. if free-voucher women who had a baby are more likely to drop out than 10% women who had a baby. In this study the authors show that being surveyed at endline is balanced across arms (appendix Table A.3: ${f3(D.sgx.attrition.coef)}, SE ${D.sgx.attrition.se.toFixed(3)}), but equal attrition <i>rates</i> can hide different <i>types</i> of leavers, so one should also compare baseline characteristics of stayers across arms or bound the effect (e.g. Lee bounds).</li>
        <li>N falls from ${fmt.int(D.t2.full.birth.N)} to ${fmt.int(D.t2.inperson.birth.N)}, so there is less information and the SE rises (${b.se.toFixed(3)} → ${bi.se.toFixed(3)}). <b>No:</b> the two estimates (${f3(b.coef)} vs ${f3(bi.coef)}) are not statistically different. Also, the in-person subsample is selected (safer areas), so a difference could reflect heterogeneous effects rather than mode bias.</li></ol>`,
    },
    {
      level: "Hard · Identification & IV",
      q: `<ol type="a"><li>In 2020 the government made contraception free nationwide, including in the control (10%) areas. In which direction does this bias the estimated effect of the full subsidy? Does it threaten the validity of the randomisation?</li>
        <li>A student wants the causal effect of <i>using contraception</i> on births and proposes an IV with <i>Full subsidy</i> as the instrument. Using Table 2, column 3 (first stage for “used medical contraception”: ${f3(c3.coef)}, SE ${c3.se.toFixed(3)}), evaluate relevance and the exclusion restriction. What would the Wald estimate look like?</li>
        <li>Instead, the student instruments <i>voucher use</i> (column 5: ${f3(v.coef)}). Compute the Wald estimate ${f3(b.coef)} / ${f3(v.coef)} and explain why it cannot be read as the effect of contraception on births.</li></ol>`,
      hint: "(a) What happens to the treatment–control contrast? (b) Divide by something close to zero. (c) Did voucher users use more contraception, or the same contraception paid for differently?",
      a: `<ol type="a"><li>The control group also gets free access from 2020, so the difference in prices between arms shrinks. The ITT is <b>attenuated towards zero</b>. Randomisation is still valid (the policy hit both arms equally), so the estimate remains causal, but for a different estimand: the effect of free access during roughly 2018–2020 rather than for the full three years.</li>
        <li><b>Relevance fails:</b> the first stage is ${f3(c3.coef)} with SE ${c3.se.toFixed(3)}. The instrument does not move overall contraceptive use. The Wald ratio ${f3(b.coef)} / ${f3(c3.coef)} is undefined or explodes, and it is a weak-instrument problem with no informative estimate. Exclusion is also doubtful, because the subsidy could affect births through channels other than use (e.g. income from the saved money, or switching methods).</li>
        <li>Wald = ${f3(b.coef)} / ${f3(v.coef)} ≈ <b>${wald.toFixed(2)}</b>. Read naively, using the voucher lowers birth probability by ${Math.abs(wald * 100).toFixed(0)} pp. But voucher use ≠ additional contraception: most voucher users are <b>inframarginal</b> women who would have used (and paid for) contraception anyway, and they simply switched source. The exclusion restriction (“the subsidy affects births only through voucher use”) and the interpretation as extra use both fail, so the number is not a meaningful causal effect of contraception on births.</li></ol>`,
    },
  ];

  const host = document.getElementById("quiz-list");
  host.innerHTML = Q.map((q, i) => `
    <article class="q" aria-labelledby="q${i}-h">
      <h3 id="q${i}-h">Question ${i + 1} <span class="badge q-level">${q.level}</span></h3>
      ${q.q}
      <details class="hint-d"><summary>Show hint</summary><div><p>${q.hint}</p></div></details>
      <details class="answer" aria-disabled="true"><summary>Reveal model answer <span class="hint">(open the hint first)</span></summary><div>${q.a}</div></details>
    </article>`).join("");
  host.querySelectorAll(".q").forEach((q) => {
    const h = q.querySelector(".hint-d"), a = q.querySelector(".answer");
    const unlock = () => { a.setAttribute("aria-disabled", "false"); const s = a.querySelector("summary .hint"); if (s) s.remove(); };
    h.addEventListener("toggle", () => { if (h.open) unlock(); });
    a.querySelector("summary").addEventListener("click", (e) => { if (a.getAttribute("aria-disabled") === "true") { e.preventDefault(); h.open = true; h.querySelector("summary").focus(); } });
  });
}
