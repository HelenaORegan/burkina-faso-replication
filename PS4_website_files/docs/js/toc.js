// toc.js — table of contents (structure like a research paper, parts I–VI).
// Built once from TOC below into three places: the inline card under the summary,
// a fixed side menu (wide screens) and a "Contents" drawer (smaller screens).
// The entry for the section currently on screen is highlighted.

export const TOC = [
  { part: "I", title: "The question", items: [
    ["summary", "Summary"],
    ["map-section", "Fertility worldwide"],
    ["facts", "The women in the study"] ] },
  { part: "II", title: "The method", items: [
    ["lottery", "The lottery (randomized trial)"],
    ["balance-box", "Was the draw fair?"] ] },
  { part: "III", title: "The results", items: [
    ["km-section", "Births over time (main result)"],
    ["coef-section", "Effects on all outcomes, by subgroup"],
    ["ci-section", "Uncertainty: the 95% interval"] ] },
  { part: "IV", title: "Our replication", items: [
    ["phone-section", "Robustness: in-person interviews only"],
    ["table-section", "Full results table"] ] },
  { part: "V", title: "What it means", items: [
    ["why", "Why families want many children"],
    ["policy", "Policy & next steps"] ] },
  { part: "VI", title: "Test yourself", items: [
    ["quiz", "Exam questions"] ] },
];

// Only the six parts are shown; each links to the first section of its part.
// The sections listed under each part are used to know which part is on screen.
const list = () => `<ol class="toc-parts">${TOC.map((p) => `
  <li class="toc-part" data-part="${p.part}">
    <a class="toc-link" href="#${p.items[0][0]}" data-part="${p.part}"><span class="toc-num">${p.part}.</span> ${p.title}</a>
  </li>`).join("")}</ol>`;

export function initToc() {
  // 1) inline card
  document.getElementById("toc-inline").insertAdjacentHTML("beforeend", list());
  // 2) side menu
  const side = document.getElementById("toc-side");
  side.insertAdjacentHTML("beforeend", list());
  // 3) drawer for smaller screens
  const btn = document.getElementById("toc-button"), drawer = document.getElementById("toc-drawer");
  drawer.insertAdjacentHTML("beforeend", list());
  const setOpen = (open) => {
    drawer.hidden = !open; btn.setAttribute("aria-expanded", String(open));
    if (open) drawer.querySelector("a").focus();
  };
  btn.addEventListener("click", () => setOpen(drawer.hidden));
  document.getElementById("toc-close").addEventListener("click", () => { setOpen(false); btn.focus(); });
  document.addEventListener("keydown", (e) => { if (e.key === "Escape" && !drawer.hidden) { setOpen(false); btn.focus(); } });

  // the drawer closes after a jump
  drawer.querySelectorAll(".toc-link").forEach((a) => a.addEventListener("click", () => setOpen(false)));

  // the side menu and the button only appear once the reader is past the inline card
  const inline = document.getElementById("toc-inline");

  // highlight the section in view: the last target whose top has passed 40% of the viewport
  const ids = TOC.flatMap((p) => p.items.map(([id]) => id));
  const targets = ids.map((id) => document.getElementById(id)).filter(Boolean);
  let ticking = false;
  const update = () => {
    ticking = false;
    document.body.classList.toggle("toc-past", inline.getBoundingClientRect().bottom < 0);
    const line = window.innerHeight * 0.4;
    let cur = null;
    for (const t of targets) if (t.getBoundingClientRect().top <= line) cur = t.id;
    const part = cur && TOC.find((p) => p.items.some(([id]) => id === cur));
    document.querySelectorAll(".toc-link").forEach((a) => {
      const on = !!part && a.dataset.part === part.part;
      a.classList.toggle("active", on);
      if (on) a.setAttribute("aria-current", "location"); else a.removeAttribute("aria-current");
    });
    btn.querySelector(".toc-btn-now").textContent = part ? `${part.part}. ${part.title}` : "";
  };
  const onScroll = () => { if (!ticking) { ticking = true; requestAnimationFrame(update); } };
  window.addEventListener("scroll", onScroll, { passive: true });
  window.addEventListener("resize", onScroll);
  update();
}
