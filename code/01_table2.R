# =============================================================================
# PS3 – Replikation von Tabelle 2
# Dupas, Jayachandran, Lleras-Muney & Rossi (2025, AER 115(8)):
# "The Negligible Effect of Free Contraception on Fertility:
#  Experimental Evidence from Burkina Faso"  – Replikationspaket openICPSR 215841
#
# -----------------------------------------------------------------------------
# DATEN-BEGRIFFE IN DIESEM SKRIPT
#
#   [RAW DATA]   = Data/Clean_data/...
#                  Die rohesten Daten, die die Autoren veröffentlichen: SurveyCTO-
#                  Exporte der Fragebögen, nur um Personendaten (PII) bereinigt.
#                  Eine Zeile pro Befragte, Original-Fragevariablen
#                  (z. B. ew_s7q7_childyob_new_1 = Geburtsjahr Kind 1).
#                  Achtung: Der Ordner heisst bei den Autoren "Clean_data",
#                  enthält aber noch KEINE konstruierten Outcomes.
#
#   [CLEAN DATA] = Data/Analysis_data/...
#                  Von den Autoren aufbereitete Datensätze (erzeugt mit
#                  Code/02_Create_vars/*.do aus den Raw Data). Enthalten die
#                  fertigen Outcome- und Kontrollvariablen (Präfix an_...).
#
# TEIL A  [CLEAN DATA]  Tabelle 2 komplett (Panel A + B) wie im Paper
# TEIL B  [RAW DATA]    Outcomes (1), (2), (5) selbst aus den Raw Data gebaut,
#                       Tabelle 2 damit erneut geschätzt
# OUTPUT  output/Table2_clean_data.tex, output/Table2_raw_data.tex, .csv
# =============================================================================

# ---- Schritt 0: Pakete & Pfade ---------------------------------------------
# install.packages(c("haven", "dplyr", "fixest"))
library(haven)    # .dta einlesen (inkl. Stata-Missings .d/.r als "tagged NA")
library(dplyr)

# Daten liegen als komprimierte .rds-Dateien im Repository (siehe
# code/00b_convert_data_to_rds.R). read_data() liest die .rds-Version einer
# .dta-Datei; Inhalt identisch (inkl. Labels und Stata-Missings .d/.r).
read_data <- function(path, col_select) {
  d <- readRDS(sub("\\.dta$", ".rds", path))
  if (!missing(col_select)) d <- dplyr::select(d, {{ col_select }})
  d
}

# Pfade relativ zum Hauptordner des Repositories (siehe README / main.R)
out <- "output"                                       # Output-Ordner
dir.create(out, showWarnings = FALSE)
raw_dir   <- file.path("data", "Clean_data")          # [RAW DATA]
clean_dir <- file.path("data", "Analysis_data")       # [CLEAN DATA]

# Schätzfunktion = Stata: reghdfe y X, absorb(PROVINCE) cluster(new_csps)
# Nutzt fixest::feols; falls fixest fehlt, lm + Cluster-SE (identische Zahlen).
use_fixest <- requireNamespace("fixest", quietly = TRUE)
if (!use_fixest) { library(sandwich); library(lmtest) }
estimate <- function(y, X, data) {
  if (use_fixest) {
    f <- as.formula(paste(y, "~", paste(X, collapse = " + "), "| PROVINCE"))
    m <- fixest::feols(f, data = data, cluster = ~new_csps)
    b <- coef(m)["arm_free"]; s <- fixest::se(m)["arm_free"]; n <- nobs(m)
  } else {
    f <- as.formula(paste(y, "~", paste(c(X, "factor(PROVINCE)"), collapse = " + ")))
    m <- lm(f, data = data)
    ct <- coeftest(m, vcov = vcovCL(m, cluster = ~new_csps, type = "HC1"))
    b <- ct["arm_free", 1]; s <- ct["arm_free", 2]; n <- nobs(m)
  }
  c(coef = unname(b), se = unname(s), N = n)
}

# =============================================================================
# TEIL A  –  [CLEAN DATA]  (Data/Analysis_data)
# =============================================================================

# ---- A1: Einlesen [CLEAN DATA] ---------------------------------------------
bw <- read_data(file.path(clean_dir, "baseline_woman_outcomes_nopii.dta"))
bh <- read_data(file.path(clean_dir, "baseline_husband_outcomes_nopii.dta"))
ew <- read_data(file.path(clean_dir, "endline_woman_outcomes_nopii.dta"))
eh <- read_data(file.path(clean_dir, "endline_husband_outcomes_nopii.dta"))

# ---- A2: Mergen wie in "Final Tables.do" -----------------------------------
# Stata "merge 1:1" behält bei gleichnamigen Variablen den Wert des Masters
# -> aus dem Using-Datensatz nur NEUE Spalten übernehmen.
add_new <- function(master, using, flag) {
  using <- using[, c("new_hhid", setdiff(names(using), names(master)))]
  using[[flag]] <- 1
  left_join(master, using, by = "new_hhid")     # = drop if _merge==2
}
ew <- select(ew, -any_of("eh_survey_complete")) # Stata: drop eh_survey_complete

d <- bw |>
  add_new(bh, "in_bh") |>
  add_new(ew, "in_ew") |>
  add_new(eh, "in_eh") |>
  mutate(ew_survey_complete = ifelse(is.na(in_ew), 0, ew_survey_complete),
         eh_survey_complete = ifelse(is.na(in_eh), 0, eh_survey_complete))

# ---- A3: Stichprobe ---------------------------------------------------------
d <- d |> filter(bw_survey_complete == 1, bw_eligible_mistake != 1)
cat("Frauen mit Baseline-Interview:", nrow(d), "\n")    # 14'609

# ---- A4: Kontrollvariablen --------------------------------------------------
d <- d |> mutate(ew_survey_date_num = as.numeric(ew_survey_date))
endline_controls <- c("ew_survey_date_num", "TELEPHONIQUE_endline")

# Baseline-Kontrollen: fehlend -> 0 + Missing-Dummy (Stata: mvencode)
boc <- c("an_ew_pregnancies_before_BL", "an_bw_modern_cmeth_curr_s11q5",
         "an_bw_s8q1_childdesired", "bh_s4q8_childdesired",
         "an_bw_u5mortality_s9q4", "an_bw_s13q1_QQtradeoff",
         "an_bw_s13q2_nonorms", "an_bw_s13q3_proFP", "an_bh_s11q1_QQtradeoff",
         "an_bh_s11q2_nonorms", "an_bh_s11q3_proFP")
oc  <- c("an_bw_s3q5_age", "bh_survey_complete", "an_agegap",
         "an_husb_age_missing", "an_bw_polygamous", "bw_s3q6_schoolyn",
         "bw_children_died_yn", "bw_s2q19a_radioyn", "DMI_commune", "DMI_active")
for (v in c(boc, oc)) {
  x <- as.numeric(zap_labels(d[[v]]))
  d[[paste0("m_", v)]] <- as.numeric(is.na(x))
  d[[paste0(v, "_b")]] <- ifelse(is.na(x), 0, x)
}
baseline_controls <- c(paste0(c(boc, oc), "_b"), paste0("m_", c(boc, oc)))

# ---- A5: Regressionen Tabelle 2 [CLEAN DATA] -------------------------------
outcomes <- c(
  "an_ew_any_deliveries_ab_s7q4",  # (1) Lebendgeburt seit Baseline
  "an_ew_at_least_1preg_ab",       # (2) Schwangerschaft seit Baseline
  "an_ew_contra_modern_lst3y",     # (3) Medizinische Verhütung, letzte 3 J.
  "an_ew_contra_mod_dur_lst3yrs",  # (4) Monate moderne Verhütung, letzte 3 J.
  "an_ew_coupon_use_s15q7")        # (5) IPA-Voucher genutzt

run_table2 <- function(data, ys) {
  A <- sapply(ys, function(y) estimate(y, c("arm_free", endline_controls), data))
  B <- sapply(ys, function(y) estimate(y, c("arm_free", endline_controls, baseline_controls), data))
  cm <- sapply(ys, function(y) mean(data[[y]][data$arm_free == 0], na.rm = TRUE))
  list(A = A, B = B, cm = cm)
}
tab_clean <- run_table2(d, outcomes)

# =============================================================================
# TEIL B  –  [RAW DATA]  (Data/Clean_data/04_Endline)
# Nachbau von Code/02_Create_vars/ew_create_vars.do für Spalten (1), (2), (5)
# =============================================================================

# ---- B1: Einlesen [RAW DATA] -------------------------------------------------
ewr <- read_data(file.path(raw_dir, "04_Endline",
                          "endline_wom_allcomplete_clean_nopii.dta")) |>
  filter(ew_survey_complete == 1)
# Baseline-Interviewdatum fehlt in den Endline-Rohdaten -> wie die Autoren
# (ew_clean_extra.do) aus der Baseline-Datei dazuholen
ewr <- ewr |> select(-any_of("bw_survey_date")) |>
  left_join(select(bw, new_hhid, bw_survey_date), by = "new_hhid")

# Stata unterscheidet "." von ".d" (weiss nicht) und ".r" (verweigert).
# haven liest .d/.r als tagged NA -> mit na_tag() unterscheidbar.
tag_is   <- function(x, tags) is.na(x) & na_tag(x) %in% tags
st_nonmiss <- function(x) !is.na(x) | tag_is(x, letters)   # Stata: x != .
num <- function(x) as.numeric(zap_labels(x))
make_date <- function(yr, mo) {
  ok <- !is.na(yr) & !is.na(mo)
  out <- rep(as.Date(NA), length(yr))
  out[ok] <- as.Date(sprintf("%04d-%02d-01", as.integer(yr[ok]), as.integer(mo[ok])))
  out
}

# ---- B2: Schwangerschafts-Roster (bis zu 13 Einträge) ------------------------
birth_after_bl <- rep(FALSE, nrow(ewr))
preg_after_jul18 <- rep(FALSE, nrow(ewr))
for (i in 1:13) {
  yob_raw <- ewr[[paste0("ew_s7q7_childyob_new_", i)]]; yob <- num(yob_raw)
  mob_raw <- ewr[[paste0("ew_s7q7_childmob_new_", i)]]; mob <- num(mob_raw)
  mob[tag_is(mob_raw, c("d", "r")) & !is.na(yob)] <- 7     # Monat unbekannt -> Juli
  myr_raw <- ewr[[paste0("ew_s7q6a_misscar_yrs_", i)]]; myr <- num(myr_raw)
  mmo_raw <- ewr[[paste0("ew_s7q6b_misscar_mo_", i)]]; mmo <- num(mmo_raw)
  mmo[tag_is(mmo_raw, c("d", "r")) & !is.na(myr)] <- 7
  
  dob  <- make_date(yob, mob)                          # Geburtsdatum
  dprg <- dob; dprg[is.na(dprg)] <- make_date(myr, mmo)[is.na(dprg)]  # Geburt od. Fehlgeburt
  
  birth_after_bl   <- birth_after_bl   | (!is.na(dob)  & dob  >= ewr$bw_survey_date)
  preg_after_jul18 <- preg_after_jul18 | (!is.na(dprg) & dprg >= as.Date("2018-07-01"))
}

# Anzahl Schwangerschaften insgesamt (inkl. aktueller)
preg_now_raw <- ewr$ew_s7q2_pregnow
preg_now <- ifelse(st_nonmiss(preg_now_raw) & !tag_is(preg_now_raw, "r"),
                   as.numeric(num(preg_now_raw) %in% 1 | tag_is(preg_now_raw, "d")), NA)
nb_preg <- num(ewr$ew_s7q3_nbpreglife) + (num(preg_now_raw) %in% 1)

# (1) Lebendgeburt seit Baseline  [RAW DATA]
nb_deliv <- num(ewr$ew_s7q4_nbdelivery)
nb_deliv[!is.na(nb_preg) & nb_preg == 0] <- 0
ewr$raw_birth <- ifelse(is.na(nb_deliv), NA, as.numeric(birth_after_bl))

# (2) Schwangerschaft seit Baseline  [RAW DATA]
ewr$raw_preg <- ifelse(is.na(nb_preg), NA,
                       as.numeric(preg_after_jul18 | (preg_now %in% 1)))

# (5) IPA-Voucher genutzt  [RAW DATA]
rec <- ifelse(st_nonmiss(ewr$ew_s15q4_ipavoucher), as.numeric(num(ewr$ew_s15q4_ipavoucher) %in% 1), NA)
use <- ifelse(st_nonmiss(ewr$ew_s15q7_vouchuse),   as.numeric(num(ewr$ew_s15q7_vouchuse) %in% 1), NA)
use[!is.na(rec) & rec == 0] <- 0
use[tag_is(ewr$ew_s15q7_vouchuse, "r")] <- NA
ewr$raw_voucher <- use

# ---- B3: Mit Analyse-Stichprobe verbinden & vergleichen ----------------------
d <- d |> left_join(select(ewr, new_hhid, raw_birth, raw_preg, raw_voucher), by = "new_hhid")
cat("\nVergleich RAW (Zeilen) vs. CLEAN (Spalten):\n")
print(table(raw = d$raw_birth,   clean = d$an_ew_any_deliveries_ab_s7q4, useNA = "ifany"))
print(table(raw = d$raw_preg,    clean = d$an_ew_at_least_1preg_ab,      useNA = "ifany"))
print(table(raw = d$raw_voucher, clean = d$an_ew_coupon_use_s15q7,       useNA = "ifany"))

# ---- B4: Tabelle 2 mit Raw-Data-Outcomes ------------------------------------
# Spalten (3) und (4) (Verhütungsdauer aus Verhütungsspells) bleiben aus den
# CLEAN DATA; Kontrollvariablen ebenfalls aus den CLEAN DATA.
outcomes_raw <- c("raw_birth", "raw_preg", "an_ew_contra_modern_lst3y",
                  "an_ew_contra_mod_dur_lst3yrs", "raw_voucher")
tab_raw <- run_table2(d, outcomes_raw)

# =============================================================================
# OUTPUT: Tabelle 2 im Format des Papers (LaTeX + CSV + Konsole)
# =============================================================================
col_heads <- c("Had a live birth since baseline", "Had a pregnancy since baseline",
               "Used medical contraception in last 3 years",
               "Month(s) used modern contraception (last spell of each type) in last 3 years",
               "Used IPA subsidy voucher")
f3 <- function(x) formatC(x, format = "f", digits = 3)
fN <- function(x) formatC(x, format = "d", big.mark = ",")

write_table2 <- function(tab, file, caption, source_row) {
  r <- function(lab, x) paste0(lab, " & ", paste(x, collapse = " & "), " \\\\")
  L <- c(
    "% benötigt \\usepackage{booktabs,array}",
    "\\begin{table}[htbp]\\centering\\small",
    paste0("\\caption{", caption, "}"),
    "\\begin{tabular}{l*{5}{>{\\centering\\arraybackslash}p{2.2cm}}}",
    "\\toprule",
    r("", col_heads),
    r("", paste0("(", 1:5, ")")),
    "\\midrule",
    "\\multicolumn{6}{l}{\\textit{Panel A. With only endline controls}} \\\\",
    r("Full subsidy", f3(tab$A["coef", ])),
    r("", paste0("(", f3(tab$A["se", ]), ")")),
    r("Baseline controls", rep("No", 5)),
    "\\addlinespace",
    "\\multicolumn{6}{l}{\\textit{Panel B. With endline and baseline controls}} \\\\",
    r("Full subsidy", f3(tab$B["coef", ])),
    r("", paste0("(", f3(tab$B["se", ]), ")")),
    r("Baseline controls", rep("Yes", 5)),
    r("Province fixed effects", rep("Yes", 5)),
    "\\addlinespace",
    r("Observations", fN(tab$B["N", ])),
    r("Control (10\\% subsidy) mean", f3(tab$cm)),
    r("Outcome data source", source_row),
    "\\bottomrule",
    "\\end{tabular}",
    paste0("\\par\\vspace{1ex}\\begin{minipage}{0.95\\textwidth}\\footnotesize ",
           "\\textit{Notes:} OLS, equation (1). Endline controls: phone survey at endline ",
           "(security), endline survey date. Panel B adds 21 baseline controls (missing values set to 0 ",
           "plus missing indicators). Province fixed effects in all specifications. Standard errors ",
           "clustered at the health-center (CSPS) level in parentheses.\\end{minipage}"),
    "\\end{table}")
  writeLines(L, file)
}
write_table2(tab_clean, file.path(out, "Table2_clean_data.tex"),
             "Treatment Effects on Primary Outcomes (replication, clean data)",
             rep("[CLEAN]", 5))
write_table2(tab_raw, file.path(out, "Table2_raw_data.tex"),
             "Treatment Effects on Primary Outcomes (replication, outcomes rebuilt from raw data)",
             c("[RAW]", "[RAW]", "[CLEAN]", "[CLEAN]", "[RAW]"))

to_df <- function(tab, version, src) data.frame(
  version = version, column = 1:5, outcome = col_heads, data_source = src,
  coef_A = round(tab$A["coef", ], 3), se_A = round(tab$A["se", ], 3),
  coef_B = round(tab$B["coef", ], 3), se_B = round(tab$B["se", ], 3),
  N = tab$B["N", ], control_mean = round(tab$cm, 3), row.names = NULL)
res <- rbind(to_df(tab_clean, "A: clean data", rep("CLEAN", 5)),
             to_df(tab_raw,   "B: raw data",   c("RAW", "RAW", "CLEAN", "CLEAN", "RAW")))
write.csv(res, file.path(out, "Table2_results.csv"), row.names = FALSE)
print(res[, -3])

# Paper (AER 2025, Tabelle 2) zum Vergleich:
#   Panel A: -0.017 (0.012) | -0.019 (0.012) | 0.000 (0.015) | -0.318 (0.399) | 0.032 (0.010)
#   Panel B: -0.017 (0.011) | -0.018 (0.011) | 0.008 (0.013) | -0.194 (0.360) | 0.035 (0.009)
#   N:        12,542        | 12,543         | 12,131        | 12,107         | 12,519
#   Kontrollmittel: 0.623 | 0.705 | 0.531 | 9.609 | 0.142

# =============================================================================
# OUTPUT 2: Tabelle 2 als PNG und Word (.docx) im Format des Papers
# install.packages(c("flextable", "officer", "ragg"))   # einmalig
# =============================================================================
library(flextable)
library(officer)

make_ft <- function(tab, title, source_row) {
  rows <- rbind(
    c("Panel A. With only endline controls", rep("", 5)),
    c("Full subsidy", f3(tab$A["coef", ])),
    c("", paste0("(", f3(tab$A["se", ]), ")")),
    c("Baseline controls", rep("No", 5)),
    c("Panel B. With endline and baseline controls", rep("", 5)),
    c("Full subsidy", f3(tab$B["coef", ])),
    c("", paste0("(", f3(tab$B["se", ]), ")")),
    c("Baseline controls", rep("Yes", 5)),
    c("Province fixed effects", rep("Yes", 5)),
    c("Observations", fN(tab$B["N", ])),
    c("Control (10% subsidy) mean", f3(tab$cm)),
    c("Outcome data source", source_row))
  df <- as.data.frame(rows, stringsAsFactors = FALSE)
  names(df) <- c("lab", paste0("c", 1:5))
  panel_rows <- c(1, 5)
  
  ft <- flextable(df) |>
    set_header_labels(values = setNames(as.list(c("", col_heads)), names(df))) |>
    add_header_row(values = c("", paste0("(", 1:5, ")")), top = FALSE) |>
    add_header_lines(values = title) |>
    merge_at(i = 1, j = 1:6, part = "body") |>
    merge_at(i = 5, j = 1:6, part = "body") |>
    italic(i = panel_rows, j = 1, part = "body") |>
    align(j = 2:6, align = "center", part = "all") |>
    align(i = 1, align = "left", part = "header") |>
    bold(i = 1, part = "header") |>
    border_remove() |>
    hline_top(part = "header", border = fp_border(width = 1)) |>
    hline(i = 1, part = "header", border = fp_border(width = 1)) |>
    hline_bottom(part = "header", border = fp_border(width = 0.75)) |>
    hline(i = 4, part = "body", border = fp_border(width = 0.5, color = "grey60")) |>
    hline(i = 9, part = "body", border = fp_border(width = 0.5, color = "grey60")) |>
    hline_bottom(part = "body", border = fp_border(width = 1)) |>
    add_footer_lines(paste(
      "Notes: OLS, equation (1). Endline controls: phone survey at endline (security) and endline",
      "survey date. Panel B adds 21 baseline controls (missing values set to 0 plus missing indicators).",
      "Province fixed effects in all specifications. Standard errors clustered at the health-center",
      "(CSPS) level in parentheses.")) |>
    font(fontname = "Times New Roman", part = "all") |>
    fontsize(size = 10, part = "all") |>
    fontsize(size = 8, part = "footer") |>
    width(j = 1, width = 2.4) |>
    width(j = 2:6, width = 1.25) |>
    padding(padding.top = 2, padding.bottom = 2, part = "all") |>
    bg(bg = "white", part = "all")
  ft
}

ft_clean <- make_ft(tab_clean,
                    "Table 2 - Treatment Effects on Primary Outcomes (replication, CLEAN data)",
                    rep("[CLEAN]", 5))
ft_raw <- make_ft(tab_raw,
                  "Table 2 - Treatment Effects on Primary Outcomes (outcomes (1), (2), (5) rebuilt from RAW data)",
                  c("[RAW]", "[RAW]", "[CLEAN]", "[CLEAN]", "[RAW]"))

# PNG (je eine Datei) mit weissem Hintergrund
# (flextable::save_as_image speichert immer transparent -> eigene Funktion)
save_png_white <- function(ft, path, res = 200, margin = 0.15) {
  gr <- gen_grob(ft, fit = "fixed", just = "center")
  dims <- dim(gr)
  ragg::agg_png(path, width = dims$width + 2 * margin, height = dims$height + 2 * margin,
                units = "in", res = res, background = "white")
  plot(gr)
  invisible(dev.off())
}
save_png_white(ft_clean, file.path(out, "Table2_clean_data.png"))
save_png_white(ft_raw,   file.path(out, "Table2_raw_data.png"))

# Word: beide Tabellen in einem Dokument, Querformat
landscape <- prop_section(page_size = page_size(orient = "landscape"))
save_as_docx(`Table 2 (CLEAN data)` = ft_clean,
             `Table 2 (RAW data outcomes)` = ft_raw,
             path = file.path(out, "Table2.docx"), pr_section = landscape)

cat("\nFertig. Dateien in", normalizePath(out), ":\n"); print(list.files(out))
