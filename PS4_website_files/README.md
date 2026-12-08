# Replication Package – PS3, Empirical Methods (UZH, HS 2026)

Replication of:
Dupas, P., Jayachandran, S., Lleras-Muney, A. & Rossi, P. (2025). "The Negligible Effect of Free Contraception on Fertility: Experimental Evidence from Burkina Faso." *American Economic Review*, 115(8): 2659–2688. https://doi.org/10.1257/aer.20241305

**Group:**
- Sophie Hipfinger (26-739-813)
- Ilaria Kissling (22-050-447)
- Helena O'Regan (23-919-350)

## Website (PS4)

**Interactive website:** https://helenaoregan.github.io/burkina-faso-replication/PS4_website_files/docs/ (served from `docs/`; see `docs/README.md`).

## How to run

1. Open `burkina-faso-replication.Rproj` in RStudio. This sets the working directory to this folder.
2. Run `main.R`. It installs missing packages and runs all scripts in order.
3. All tables and figures are saved in `output/`.

Required R packages: `haven`, `dplyr`, `fixest`, `survival`, `flextable`, `officer`, `ragg`, `jsonlite`.

## Folder structure

```
burkina-faso-replication/
├── README.md
├── main.R                                  runs everything
├── burkina-faso-replication.Rproj
├── code/
│   ├── 00_extract_author_corrections.R     documentation only, does not need to be run
│   ├── 00b_convert_data_to_rds.R           documentation only, does not need to be run
│   ├── 01_table2.R
│   ├── 02_figure2.R
│   ├── 03_table2_robustness_nophone.R
│   ├── 04_export_web_data.R               JSON for the website
│   └── 05_test_web_data.R                 checks the website numbers
├── docs/                                   the website (GitHub Pages)
├── data/
│   ├── Analysis_data/                      "clean" data prepared by the authors
│   ├── Clean_data/                         "raw" survey exports (PII removed)
│   └── author_corrections/                 authors' manual birth-date corrections (CSV)
└── output/                                 created when the code is run
```

## Which script produces what

| Script | Produces | Output files |
|---|---|---|
| `code/01_table2.R` | **Table 2** (treatment effects on primary outcomes). Version A uses the authors' clean data. Version B rebuilds outcomes (1), (2) and (5) ourselves from the raw survey data. | `Table2_clean_data.*`, `Table2_raw_data.*`, `Table2.docx`, `Table2_results.csv` |
| `code/02_figure2.R` | **Figure 2** (Kaplan-Meier: share of women without a birth since baseline), rebuilt from the raw pregnancy roster and compared with the authors' variables | `Figure2_raw_data.png/.tex`, `Figure2_raw_vs_clean.png/.csv` |
| `code/03_table2_robustness_nophone.R` | **Robustness check (Table 2b):** Table 2 excluding women interviewed by phone at endline | `Table2_nophone_raw.png/.tex/.docx/.csv` |
| `code/04_export_web_data.R` | Small JSON files for the website (stops if any number differs from the report) | `docs/data/*.json` |
| `code/05_test_web_data.R` | Test: every website number equals the report tables | console |

## Data

All data come from the authors' replication package (openICPSR project 215841, V1). We use the following files. To stay within GitHub's file size limits, we converted the original Stata `.dta` files to compressed R `.rds` files with identical content (`code/00b_convert_data_to_rds.R`):

| File | Used in |
|---|---|
| `data/Analysis_data/baseline_woman_outcomes_nopii.rds` | 01, 02, 03 |
| `data/Analysis_data/baseline_husband_outcomes_nopii.rds` | 01, 03 |
| `data/Analysis_data/endline_woman_outcomes_nopii.rds` | 01, 02, 03 |
| `data/Analysis_data/endline_husband_outcomes_nopii.rds` | 01, 03 |
| `data/Clean_data/02_Baseline/01_Individual/baseline_focal_wife_clean_nopii.rds` | 02 |
| `data/Clean_data/04_Endline/endline_wom_allcomplete_clean_nopii.rds` | 01, 02, 03 |
| `data/author_corrections/dob_corrections.csv` | 02, 03 |
| `data/author_corrections/dob_uncertain_ids.csv` | 02 |

**Note on naming:** the authors call their survey exports "Clean_data". These files still contain the original questionnaire variables and no constructed outcomes, so in our code we call them **[RAW DATA]**. The authors' processed files with ready-made outcome variables (`Analysis_data`) are called **[CLEAN DATA]**.

The two CSV files in `data/author_corrections/` contain the 82 manual birth-date corrections and the list of women with uncertain birth dates. The authors apply these in `Code/01_Cleaning/ew_clean_extra.do`. We copied only these values, not the authors' code. `code/00_extract_author_corrections.R` documents how they were extracted.

## References

Original authors' replication package (not included in this repository):
https://www.openicpsr.org/openicpsr/project/215841/version/V1/view?path=/openicpsr/215841/fcr:versions/V1/BFAB_Replication&type=folder
