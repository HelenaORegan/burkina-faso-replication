# =============================================================================
# PS3 – Robustness Check: Tabelle 2 OHNE Telefon-Interviews – RAW-DATA-VERSION
# Dupas, Jayachandran, Lleras-Muney & Rossi (2025, AER)
#
# Idee: In ~1/3 der Dörfer musste die Endline wegen Unsicherheit per Telefon
# erhoben werden (TELEPHONIQUE_endline = 1, Appendix Figure A6). Telefon-
# interviews waren kürzer, Attrition war höher (18% vs. 10%). Wir schätzen
# Tabelle 2 nur mit den persönlich (in-person) befragten Frauen.
#
# DATEN:
#   [RAW DATA]   = Data/Clean_data (Fragebogen-Exporte ohne PII). Daraus bauen wir
#                  selbst: Outcomes (1) Lebendgeburt, (2) Schwangerschaft,
#                  (5) Voucher genutzt, sowie Telefon-Status und Interviewdatum
#                  der Endline. Inkl. der 82 manuellen Datumskorrekturen der
#                  Autoren (gelesen aus Code/01_Cleaning/ew_clean_extra.do).
#   [CLEAN DATA] = Data/Analysis_data: Outcomes (3), (4) (Verhütungsspells) und
#                  die 21 Baseline-Kontrollen (wie in replicate_table2.R Teil B).
#
# Tabelle (Table 2b): nur Frauen ohne Telefon-Interview (TELEPHONIQUE_endline == 0),
#   Panel A (Endline-Kontrollen) und Panel B (+ Baseline-Kontrollen)
#
# OUTPUT: output/Table2_nophone_raw.png, .docx, .tex, .csv
# =============================================================================

# install.packages(c("haven", "dplyr", "fixest", "flextable", "officer", "ragg"))
library(haven)
library(dplyr)

# Daten liegen als komprimierte .rds-Dateien im Repository (siehe
# code/00b_convert_data_to_rds.R). read_data() liest die .rds-Version einer
# .dta-Datei; Inhalt identisch (inkl. Labels und Stata-Missings .d/.r).
read_data <- function(path, col_select) {
  d <- readRDS(sub("\\.dta$", ".rds", path))
  if (!missing(col_select)) d <- dplyr::select(d, {{ col_select }})
  d
}
library(flextable)
library(officer)

# Pfade relativ zum Hauptordner des Repositories (siehe README / main.R)
out <- "output"                                       # Output-Ordner
dir.create(out, showWarnings = FALSE)
raw_dir   <- file.path("data", "Clean_data")          # [RAW DATA]
clean_dir <- file.path("data", "Analysis_data")       # [CLEAN DATA]
corr_dir  <- file.path("data", "author_corrections")  # manuelle Korrekturen der Autoren (siehe 00_*.R)

# ---- Schätzfunktion: reghdfe y X, absorb(PROVINCE) cluster(new_csps) -------
use_fixest <- requireNamespace("fixest", quietly = TRUE)
if (!use_fixest) { library(sandwich); library(lmtest) }
estimate <- function(y, X, data, coef_name = "arm_free") {
  if (use_fixest) {
    f <- as.formula(paste(y, "~", paste(X, collapse = " + "), "| PROVINCE"))
    m <- fixest::feols(f, data = data, cluster = ~new_csps)
    b <- coef(m)[coef_name]; s <- fixest::se(m)[coef_name]
    p <- fixest::pvalue(m)[coef_name]; n <- nobs(m)
  } else {
    f <- as.formula(paste(y, "~", paste(c(X, "factor(PROVINCE)"), collapse = " + ")))
    m <- lm(f, data = data)
    ct <- coeftest(m, vcov = vcovCL(m, cluster = ~new_csps, type = "HC1"),
                   df = length(unique(data$new_csps[!is.na(data[[y]])])) - 1)
    b <- ct[coef_name, 1]; s <- ct[coef_name, 2]; p <- ct[coef_name, 4]; n <- nobs(m)
  }
  c(coef = unname(b), se = unname(s), p = unname(p), N = n)
}

# =============================================================================
# SCHRITT 1 [CLEAN DATA]: Stichprobe + Baseline-Kontrollen wie in replicate_table2.R
# =============================================================================
bw <- read_data(file.path(clean_dir, "baseline_woman_outcomes_nopii.dta"))
bh <- read_data(file.path(clean_dir, "baseline_husband_outcomes_nopii.dta"))
ew <- read_data(file.path(clean_dir, "endline_woman_outcomes_nopii.dta"))
eh <- read_data(file.path(clean_dir, "endline_husband_outcomes_nopii.dta"))

add_new <- function(master, using, flag) {
  using <- using[, c("new_hhid", setdiff(names(using), names(master)))]
  using[[flag]] <- 1
  left_join(master, using, by = "new_hhid")
}
ew <- select(ew, -any_of("eh_survey_complete"))
d <- bw |> add_new(bh, "in_bh") |> add_new(ew, "in_ew") |> add_new(eh, "in_eh") |>
  mutate(ew_survey_complete = ifelse(is.na(in_ew), 0, ew_survey_complete)) |>
  filter(bw_survey_complete == 1, bw_eligible_mistake != 1) |>
  mutate(ew_survey_date_num = as.numeric(ew_survey_date),
         phone = as.numeric(zap_labels(TELEPHONIQUE_endline)))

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

outcomes <- c("an_ew_any_deliveries_ab_s7q4", "an_ew_at_least_1preg_ab",
              "an_ew_contra_modern_lst3y", "an_ew_contra_mod_dur_lst3yrs",
              "an_ew_coupon_use_s15q7")
col_heads <- c("Had a live birth since baseline", "Had a pregnancy since baseline",
               "Used medical contraception in last 3 years",
               "Month(s) used modern contraception (last spell of each type) in last 3 years",
               "Used IPA subsidy voucher")

# =============================================================================
# SCHRITT 2 [RAW DATA]: Outcomes, Telefon-Status und Datum aus den Rohdaten
# =============================================================================
tag_is <- function(x, tags) is.na(x) & na_tag(x) %in% tags
st_nonmiss <- function(x) !is.na(x) | tag_is(x, letters)   # Stata: x != .
num <- function(x) as.numeric(zap_labels(x))
make_date <- function(yr, mo) {
  ok <- !is.na(yr) & !is.na(mo); o <- rep(as.Date(NA), length(yr))
  o[ok] <- as.Date(sprintf("%04d-%02d-01", as.integer(yr[ok]), as.integer(mo[ok]))); o
}

ewr <- read_data(file.path(raw_dir, "04_Endline", "endline_wom_allcomplete_clean_nopii.dta")) |>
  filter(ew_survey_complete == 1) |>
  select(-any_of("bw_survey_date"))

# 2a: manuelle Datumskorrekturen der Autoren (ew_clean_extra.do) anwenden
# Die Autoren korrigieren 82 Geburtsjahre/-monate einzelner Kinder per Hand
# (Code/01_Cleaning/ew_clean_extra.do). Diese Korrekturen wurden mit
# code/00_extract_author_corrections.R in eine CSV-Datei übertragen.
fixes <- as.matrix(read.csv(file.path(corr_dir, "dob_corrections.csv"),
                            colClasses = "character"))   # Spalten: variable, value, new_womid_final
for (k in seq_len(nrow(fixes))) {
  r <- which(ewr$new_womid_final == fixes[k, 3])
  if (length(r)) ewr[[fixes[k, 1]]][r] <- as.numeric(fixes[k, 2])
}
cat("[RAW] manuelle Datumskorrekturen angewendet:", nrow(fixes), "\n")

# 2b: Baseline-Datum (wie ew_clean_extra.do) dazuholen
ewr <- ewr |> left_join(select(bw, new_hhid, bw_survey_date), by = "new_hhid")

# 2c: Schwangerschafts-Roster (bis zu 13 Einträge)
birth_after_bl <- rep(FALSE, nrow(ewr)); preg_after_jul18 <- rep(FALSE, nrow(ewr))
for (i in 1:13) {
  yob <- num(ewr[[paste0("ew_s7q7_childyob_new_", i)]])
  mob_raw <- ewr[[paste0("ew_s7q7_childmob_new_", i)]]; mob <- num(mob_raw)
  mob[tag_is(mob_raw, c("d", "r")) & !is.na(yob)] <- 7          # Monat unbekannt -> Juli
  myr <- num(ewr[[paste0("ew_s7q6a_misscar_yrs_", i)]])
  mmo_raw <- ewr[[paste0("ew_s7q6b_misscar_mo_", i)]]; mmo <- num(mmo_raw)
  mmo[tag_is(mmo_raw, c("d", "r")) & !is.na(myr)] <- 7
  dob  <- make_date(yob, mob)
  dprg <- dob; dprg[is.na(dprg)] <- make_date(myr, mmo)[is.na(dprg)]
  birth_after_bl   <- birth_after_bl   | (!is.na(dob)  & dob  >= ewr$bw_survey_date)
  preg_after_jul18 <- preg_after_jul18 | (!is.na(dprg) & dprg >= as.Date("2018-07-01"))
}
pn_raw   <- ewr$ew_s7q2_pregnow
preg_now <- ifelse(st_nonmiss(pn_raw) & !tag_is(pn_raw, "r"),
                   as.numeric(num(pn_raw) %in% 1 | tag_is(pn_raw, "d")), NA)
nb_preg  <- num(ewr$ew_s7q3_nbpreglife) + (num(pn_raw) %in% 1)
nb_deliv <- num(ewr$ew_s7q4_nbdelivery); nb_deliv[!is.na(nb_preg) & nb_preg == 0] <- 0

ewr$raw_birth <- ifelse(is.na(nb_deliv), NA, as.numeric(birth_after_bl))            # (1)
ewr$raw_preg  <- ifelse(is.na(nb_preg), NA, as.numeric(preg_after_jul18 | preg_now %in% 1))  # (2)
rec <- ifelse(st_nonmiss(ewr$ew_s15q4_ipavoucher), as.numeric(num(ewr$ew_s15q4_ipavoucher) %in% 1), NA)
use <- ifelse(st_nonmiss(ewr$ew_s15q7_vouchuse),   as.numeric(num(ewr$ew_s15q7_vouchuse) %in% 1), NA)
use[!is.na(rec) & rec == 0] <- 0; use[tag_is(ewr$ew_s15q7_vouchuse, "r")] <- NA
ewr$raw_voucher <- use                                                               # (5)

# 2d: Telefon-Status und Interviewdatum der Endline aus den Rohdaten
ewr$raw_phone     <- num(ewr$TELEPHONIQUE_endline)
ewr$raw_ew_date   <- as.numeric(as.Date(ewr$ew_survey_date))

d <- d |> left_join(select(ewr, new_hhid, raw_birth, raw_preg, raw_voucher,
                           raw_phone, raw_ew_date), by = "new_hhid")
cat("[RAW] Telefon-Status identisch mit CLEAN:",
    sum(d$raw_phone == d$phone, na.rm = TRUE), "von", sum(!is.na(d$raw_phone)), "\n")

# Ab hier: Outcomes (1),(2),(5), Telefon-Status und Datum aus RAW DATA
outcomes <- c("raw_birth", "raw_preg", "an_ew_contra_modern_lst3y",
              "an_ew_contra_mod_dur_lst3yrs", "raw_voucher")
src_row  <- c("[RAW]", "[RAW]", "[CLEAN]", "[CLEAN]", "[RAW]")
d <- d |> mutate(phone = raw_phone, TELEPHONIQUE_endline = raw_phone,
                 ew_survey_date_num = raw_ew_date)

# =============================================================================
# SCHRITT 3: Tabelle 2 für beide Stichproben
# =============================================================================
endline_controls <- c("ew_survey_date_num", "TELEPHONIQUE_endline")
run <- function(data, drop_phone_ctrl = FALSE) {
  ec <- if (drop_phone_ctrl) "ew_survey_date_num" else endline_controls  # Telefon-Dummy ist
  A <- sapply(outcomes, function(y) estimate(y, c("arm_free", ec), data))  # dort konstant = 0
  B <- sapply(outcomes, function(y) estimate(y, c("arm_free", ec, baseline_controls), data))
  cm <- sapply(outcomes, function(y) mean(data[[y]][data$arm_free == 0], na.rm = TRUE))
  list(A = A, B = B, cm = cm)
}
t_nophn <- run(filter(d, phone == 0), drop_phone_ctrl = TRUE)

# =============================================================================
# SCHRITT 4: Tabelle im Paper-Format (PNG + Word + CSV)
# =============================================================================
f3 <- function(x) formatC(x, format = "f", digits = 3)
fN <- function(x) formatC(x, format = "d", big.mark = ",")
st <- function(p) ifelse(p < .01, "***", ifelse(p < .05, "**", ifelse(p < .1, "*", "")))
cf <- function(t, P) f3(t[[P]]["coef", ])   # ohne Sterne (wie im Paper)
se <- function(t, P) paste0("(", f3(t[[P]]["se", ]), ")")

tt <- t_nophn   # nur Stichprobe ohne Telefon-Interviews

rows <- list(); panel_idx <- c()
for (P in c("A", "B")) {
  rows[[length(rows) + 1]] <- c(if (P == "A") "Panel A. With only endline controls"
                                else "Panel B. With endline and baseline controls", rep("", 5))
  panel_idx <- c(panel_idx, length(rows))
  rows[[length(rows) + 1]] <- c("Full subsidy", cf(tt, P))
  rows[[length(rows) + 1]] <- c("", se(tt, P))
  rows[[length(rows) + 1]] <- c("Baseline controls", rep(if (P == "A") "No" else "Yes", 5))
}
rows[[length(rows) + 1]] <- c("Province fixed effects", rep("Yes", 5))
rows[[length(rows) + 1]] <- c("Observations", fN(tt$B["N", ]))
rows[[length(rows) + 1]] <- c("Control (10% subsidy) mean", f3(tt$cm))
rows[[length(rows) + 1]] <- c("Outcome data source", src_row)
df <- as.data.frame(do.call(rbind, rows), stringsAsFactors = FALSE)
names(df) <- c("lab", paste0("c", 1:5))

ft <- flextable(df) |>
  set_header_labels(values = setNames(as.list(c("", col_heads)), names(df))) |>
  add_header_row(values = c("", paste0("(", 1:5, ")")), top = FALSE) |>
  add_header_lines("Table 2b - Treatment Effects on Primary Outcomes, Excluding Phone Interviews at Endline") |>
  italic(i = panel_idx, j = 1, part = "body") |>
  align(j = 2:6, align = "center", part = "all") |>
  align(i = 1, align = "left", part = "header") |> bold(i = 1, part = "header") |>
  border_remove() |>
  hline_top(part = "header", border = fp_border(width = 1)) |>
  hline(i = 1, part = "header", border = fp_border(width = 1)) |>
  hline_bottom(part = "header", border = fp_border(width = 0.75)) |>
  hline(i = panel_idx[2] - 1, part = "body", border = fp_border(width = 0.5, color = "grey60")) |>
  hline_bottom(part = "body", border = fp_border(width = 1)) |>
  add_footer_lines(paste(
    "Notes: Sample restricted to women surveyed in person at endline (TELEPHONIQUE_endline = 0).",
    "OLS as in Table 2 with province fixed effects; SEs clustered at the health-center (CSPS) level.",
    "Endline control: endline survey date (the phone-survey dummy is constant in this sample).",
    "Panel B adds 21 baseline controls.")) |>
  font(fontname = "Times New Roman", part = "all") |>
  fontsize(size = 10, part = "all") |> fontsize(size = 8, part = "footer") |>
  width(j = 1, width = 2.8) |> width(j = 2:6, width = 1.2) |>
  padding(padding.top = 2, padding.bottom = 2, part = "all") |>
  bg(bg = "white", part = "all")

save_png_white <- function(ft, path, res = 200, margin = 0.15) {
  gr <- gen_grob(ft, fit = "fixed", just = "center"); dims <- dim(gr)
  ragg::agg_png(path, width = dims$width + 2 * margin, height = dims$height + 2 * margin,
                units = "in", res = res, background = "white")
  plot(gr); invisible(dev.off())
}
save_png_white(ft, file.path(out, "Table2_nophone_raw.png"))
save_as_docx(`Table 2 robustness` = ft, path = file.path(out, "Table2_nophone_raw.docx"),
             pr_section = prop_section(page_size = page_size(orient = "landscape")))


# ---- LaTeX-Export (benötigt \usepackage{booktabs,array}) --------------------
tex_row <- function(lab, x) paste0(lab, " & ", paste(x, collapse = " & "), " \\\\")
esc <- function(x) gsub("%", "\\\\%", x)
L <- c("% benötigt \\usepackage{booktabs,array}",
       "\\begin{table}[htbp]\\centering\\small",
       "\\caption{Treatment Effects on Primary Outcomes, Excluding Phone Interviews at Endline}",
       "\\begin{tabular}{l*{5}{>{\\centering\\arraybackslash}p{2.2cm}}}",
       "\\toprule", tex_row("", col_heads), tex_row("", paste0("(", 1:5, ")")), "\\midrule")
for (P in c("A", "B")) {
  L <- c(L, paste0("\\multicolumn{6}{l}{\\textit{",
                   if (P == "A") "Panel A. With only endline controls"
                   else "Panel B. With endline and baseline controls", "}} \\\\"))
  L <- c(L, tex_row("Full subsidy", cf(tt, P)), tex_row("", se(tt, P)),
         tex_row("Baseline controls", rep(if (P == "A") "No" else "Yes", 5)), "\\addlinespace")
}
L <- c(L, tex_row("Province fixed effects", rep("Yes", 5)), "\\addlinespace",
       tex_row("Observations", fN(tt$B["N", ])),
       tex_row("Control (10\\% subsidy) mean", f3(tt$cm)),
       tex_row("Outcome data source", src_row))
L <- c(L, "\\bottomrule", "\\end{tabular}",
       paste0("\\par\\vspace{1ex}\\begin{minipage}{0.95\\textwidth}\\footnotesize \\textit{Notes:} ",
              "Sample restricted to women surveyed in person at endline. OLS as in Table 2 with province ",
              "fixed effects; standard errors clustered at the health-center (CSPS) level in parentheses. ",
              "Endline control: endline survey date (the phone-survey dummy is constant in this sample). ",
              "Panel B adds 21 baseline controls.",
              "\\end{minipage}"),
       "\\end{table}")
writeLines(L, file.path(out, "Table2_nophone_raw.tex"))

to_df <- function(t, lab) data.frame(sample = lab, outcome = col_heads, data_source = src_row,
                                     coef_A = round(t$A["coef", ], 3), se_A = round(t$A["se", ], 3), N_A = t$A["N", ],
                                     coef_B = round(t$B["coef", ], 3), se_B = round(t$B["se", ], 3), N_B = t$B["N", ],
                                     control_mean = round(t$cm, 3), row.names = NULL)
res <- to_df(tt, "Excluding phone interviews")
write.csv(res, file.path(out, "Table2_nophone_raw.csv"), row.names = FALSE)
print(res[, c("sample", "coef_A", "se_A", "coef_B", "se_B", "N_B")])
cat("Gespeichert in", normalizePath(out), "\n")
