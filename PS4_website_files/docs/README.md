# Website: "What if contraception were free?"

Interactive, scroll-driven explainer of Dupas, Jayachandran, Lleras-Muney & Rossi (2025, *AER*) and our replication (PS4, Empirical Methods, UZH HS 2026).

## Run locally

```bash
cd docs
python -m http.server 8000
# open http://localhost:8000
```

(Opening `index.html` directly as a file does not work, because the page loads its data with `fetch`.)

## How it is built

- Static site, no build step: HTML + CSS + vanilla JS modules. D3 v7, topojson-client and Scrollama are loaded from jsDelivr with pinned versions. There are no trackers, cookies or API keys.
- `js/state.js` loads the data, holds the shared UI state (controls on/off, full sample vs. in-person, subgroup) and fills every number in the text from the JSON files. The authors shown at the top and in the footer are set in `CONFIG.authors` there.
- One module per section: `map.js`, `facts.js` (baseline facts and lottery), `km.js` (Kaplan–Meier), `coef.js` (coefficient chart and subgroups), `ci.js`, `phone.js`, `table.js`, `quiz.js`.
- The current view can be shared: e.g. `?panel=B&sample=inperson&sg=afford`.

## Data (`docs/data/`)

All files are small aggregates. No microdata is published.

| File | Made by | Content |
|---|---|---|
| `table2.json` | `code/04_export_web_data.R` | Table 2 and 2b (our replication), plus the regressions on the authors' variables |
| `km_curve.json` | `code/04_export_web_data.R` | Kaplan–Meier curves, months 0–40, 95% CI, full and in-person samples |
| `subgroups.json` | `code/04_export_web_data.R` | Paper Table 3 and appendix Tables A.6, A.7 and A.3 (hard-coded) |
| `baseline_facts.json` | `code/04_export_web_data.R` | Paper Table 1 and the appendix Table A.1 balance checks |
| `tfr_world.json` | World Bank API (`SP.DYN.TFRT.IN`, 2024) | Births per woman by country |
| `iso_numeric.json` | pycountry | ISO numeric → ISO3 mapping for the world-atlas shapes |

To regenerate: run `main.R`, then `Rscript code/04_export_web_data.R`, then `Rscript code/05_test_web_data.R`. The last script checks every number against the report tables.

## Deploy (GitHub Pages)

Settings → Pages → Build and deployment → Source: *Deploy from a branch* → Branch `main`, folder `/docs` → Save.
