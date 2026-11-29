# =============================================================================
# PS3 – Replikation von Figure 2 AUS DEN ROHDATEN (inkl. eigenem Cleaning)
# Dupas, Jayachandran, Lleras-Muney & Rossi (2025, AER)
#
#   [RAW DATA]   = Data/Clean_data/...    (Fragebogen-Exporte, ohne PII)
#   [CLEAN DATA] = Data/Analysis_data/... (von den Autoren aufbereitet)
#
# Wir bauen die Zeit bis zur ersten Geburt nach Baseline und die
# Zensierungszeit selbst aus dem Schwangerschafts-Roster der Endline-Rohdaten
# nach (Nachbau von Code/01_Cleaning/ew_clean_extra.do und
# Code/02_Create_vars/ew_create_vars.do) und vergleichen mit der Version aus den
# CLEAN DATA (= replicate_figure2.R).
#
# OUTPUT: output/Figure2_raw_data.png        (Figure 2 nur aus RAW DATA)
#         output/Figure2_raw_vs_clean.png    (beide Versionen nebeneinander)
#         output/Figure2_raw_vs_clean.csv    (Kennzahlen im Vergleich)
# =============================================================================

# ---- Schritt 0: Pakete & Pfade ---------------------------------------------
# install.packages(c("haven", "dplyr", "survival", "ragg"))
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
library(survival)

# Pfade relativ zum Hauptordner des Repositories (siehe README / main.R)
out <- "output"                                       # Output-Ordner
dir.create(out, showWarnings = FALSE)
raw_dir   <- file.path("data", "Clean_data")          # [RAW DATA]
clean_dir <- file.path("data", "Analysis_data")       # [CLEAN DATA]
corr_dir  <- file.path("data", "author_corrections")  # manuelle Korrekturen der Autoren (siehe 00_*.R)

# Hilfsfunktionen für Stata-Missings (.d = weiss nicht, .r = verweigert)
tag_is <- function(x, tags) is.na(x) & na_tag(x) %in% tags
num    <- function(x) as.numeric(zap_labels(x))
make_date <- function(yr, mo) {
  ok <- !is.na(yr) & !is.na(mo)
  out <- rep(as.Date(NA), length(yr))
  out[ok] <- as.Date(sprintf("%04d-%02d-01", as.integer(yr[ok]), as.integer(mo[ok])))
  out
}
# Stata-Monatszählung der Autoren: 1 + Anzahl i mit Tage >= 1 + 30*i (i = 1..imax)
stata_months <- function(days, imax) {
  m <- ifelse(is.na(days), NA, 1)
  for (i in 1:imax) m <- m + ifelse(!is.na(days) & days >= 1 + 30 * i, 1, 0)
  m
}

# =============================================================================
# SCHRITT 1 [RAW DATA]: Baseline-Rohdaten -> Stichprobe, Arm, Baseline-Datum
# =============================================================================
bwr <- read_data(file.path(raw_dir, "02_Baseline", "01_Individual",
                          "baseline_focal_wife_clean_nopii.dta"),
                col_select = c(new_hhid, bw_survey_complete, bw_eligible_mistake,
                               bw_survey_date, arm_free)) |>
  filter(bw_survey_complete == 1, !(bw_eligible_mistake %in% 1)) |>
  distinct(new_hhid, .keep_all = TRUE)
cat("[RAW] Frauen mit Baseline-Interview:", nrow(bwr), "\n")

# =============================================================================
# SCHRITT 2 [RAW DATA]: Endline-Rohdaten, Schwangerschafts-Roster
# =============================================================================
roster_vars <- c(paste0("ew_s7q7_childyob_new_", 1:13),
                 paste0("ew_s7q7_childmob_new_", 1:13))
ewr <- read_data(file.path(raw_dir, "04_Endline",
                          "endline_wom_allcomplete_clean_nopii.dta"),
                col_select = c(new_hhid, new_womid_final, ew_survey_complete,
                               endline_date, ew_s7q2_pregnow, ew_s7q3_nbpreglife,
                               ew_s7q4_nbdelivery, all_of(roster_vars))) |>
  filter(ew_survey_complete == 1)

# ---- 2a: Manuelle Korrekturen der Autoren (ew_clean_extra.do) ---------------
# Die Autoren korrigieren 82 Geburtsjahre/-monate einzelner Kinder per Hand
# (Code/01_Cleaning/ew_clean_extra.do). Diese Korrekturen wurden mit
# code/00_extract_author_corrections.R in eine CSV-Datei übertragen.
fixes <- as.matrix(read.csv(file.path(corr_dir, "dob_corrections.csv"),
                            colClasses = "character"))   # Spalten: variable, value, new_womid_final
n_fixed <- 0
for (k in seq_len(nrow(fixes))) {
  rows <- which(ewr$new_womid_final == fixes[k, 3])
  if (length(rows)) {
    ewr[[fixes[k, 1]]][rows] <- as.numeric(fixes[k, 2]); n_fixed <- n_fixed + length(rows)
  }
}
cat("[RAW] Angewendete manuelle Datumskorrekturen:", n_fixed, "\n")

# Frauen mit "unmöglichen" Geburtsdaten, die die Autoren nicht klären konnten
# (an_ew_dob_uncertain) -> ihre Geburtsabstände werden auf fehlend gesetzt
dob_uncertain_ids <- read.csv(file.path(corr_dir, "dob_uncertain_ids.csv"),
                              colClasses = "character")$new_womid_final
ewr$dob_uncertain <- ewr$new_womid_final %in% dob_uncertain_ids
cat("[RAW] Frauen mit unsicheren Geburtsdaten:", sum(ewr$dob_uncertain), "\n")

# ---- 2b: Baseline-Datum dazu (wie ew_clean_extra.do) ------------------------
ewr <- ewr |> left_join(select(bwr, new_hhid, bw_survey_date), by = "new_hhid")

# ---- 2c: Geburtsdaten aus dem Roster & erste Geburt nach Baseline -----------
first_dob <- rep(as.Date(NA), nrow(ewr))   # erste Geburt nach Baseline (vor Endline)
any_birth <- rep(FALSE, nrow(ewr))         # irgendeine Geburt ab Baseline
for (i in 1:13) {
  yob <- num(ewr[[paste0("ew_s7q7_childyob_new_", i)]])
  mob_raw <- ewr[[paste0("ew_s7q7_childmob_new_", i)]]; mob <- num(mob_raw)
  mob[tag_is(mob_raw, c("d", "r")) & !is.na(yob)] <- 7   # Monat unbekannt -> Juli
  dob <- make_date(yob, mob)                             # Geburten: 1. des Monats
  
  after <- !is.na(dob) & dob > ewr$bw_survey_date & dob < ewr$endline_date
  first_dob <- as.Date(ifelse(after & (is.na(first_dob) | dob < first_dob),
                              dob, first_dob), origin = "1970-01-01")
  any_birth <- any_birth | (!is.na(dob) & dob >= ewr$bw_survey_date)
}

# Lebendgeburt seit Baseline (0/1), definiert wenn Anzahl Geburten erfragt wurde
nb_preg  <- num(ewr$ew_s7q3_nbpreglife) + (num(ewr$ew_s7q2_pregnow) %in% 1)
nb_deliv <- num(ewr$ew_s7q4_nbdelivery)
nb_deliv[!is.na(nb_preg) & nb_preg == 0] <- 0
ewr$raw_birth <- ifelse(is.na(nb_deliv), NA, as.numeric(any_birth))

# ---- 2d: Monate bis zur ersten Geburt & bis zur Endline ---------------------
ewr <- ewr |>
  mutate(
    raw_spacing_days = as.numeric(first_dob - bw_survey_date),
    raw_spacing_mon  = stata_months(raw_spacing_days, 38),    # wie Autoren
    raw_spacing_mon  = ifelse(dob_uncertain, NA, raw_spacing_mon),
    raw_maxtime_mon  = stata_months(as.numeric(endline_date - bw_survey_date), 40)
  )

# =============================================================================
# SCHRITT 3 [RAW DATA]: Survival-Datensatz (wie "Final Graphs.do")
# =============================================================================
make_km_data <- function(df, spacing, birth, maxtime) {
  df |>
    mutate(fail = case_when(!is.na({{spacing}}) | {{birth}} %in% 1 ~ 1,
                            is.na({{spacing}}) & {{birth}} %in% 0  ~ 0),
           time = ifelse(fail == 1, {{spacing}}, {{maxtime}}),
           arm  = factor(arm_free, levels = c(0, 1),
                         labels = c("10% Subsidy", "100% Subsidy"))) |>
    filter(!is.na(fail), !is.na(time), time > 0)   # Stata stset: nur Zeit > 0
}
raw <- bwr |>
  left_join(select(ewr, new_hhid, raw_spacing_mon, raw_birth, raw_maxtime_mon),
            by = "new_hhid") |>
  make_km_data(raw_spacing_mon, raw_birth, raw_maxtime_mon)

# =============================================================================
# SCHRITT 4 [CLEAN DATA]: dieselbe Analyse mit den Variablen der Autoren
# =============================================================================
cln <- read_data(file.path(clean_dir, "baseline_woman_outcomes_nopii.dta"),
                col_select = c(new_hhid, arm_free)) |>
  left_join(read_data(file.path(clean_dir, "endline_woman_outcomes_nopii.dta"),
                     col_select = c(new_hhid, an_ew_spcng_BL_1st_brth_mon,
                                    an_ew_any_deliveries_ab_s7q4, max_time_months)),
            by = "new_hhid") |>
  mutate(across(c(an_ew_spcng_BL_1st_brth_mon, an_ew_any_deliveries_ab_s7q4,
                  max_time_months), num)) |>
  make_km_data(an_ew_spcng_BL_1st_brth_mon, an_ew_any_deliveries_ab_s7q4, max_time_months)

# =============================================================================
# SCHRITT 5: Kaplan-Meier, Log-Rank-Test, Vergleich RAW vs. CLEAN
# =============================================================================
km_raw <- survfit(Surv(time, fail) ~ arm, data = raw)
km_cln <- survfit(Surv(time, fail) ~ arm, data = cln)
lr_p <- function(df) { t <- survdiff(Surv(time, fail) ~ arm, data = df)
1 - pchisq(t$chisq, df = 1) }

# Vergleich auf Personenebene
cmp <- inner_join(select(raw, new_hhid, t_raw = time, f_raw = fail),
                  select(cln, new_hhid, t_cln = time, f_cln = fail), by = "new_hhid")
cat("\nFrauen in beiden Analysen:", nrow(cmp),
    "| nur RAW:", nrow(raw) - nrow(cmp), "| nur CLEAN:", nrow(cln) - nrow(cmp), "\n")
cat("Gleiches Ereignis (Geburt ja/nein):", sum(cmp$f_raw == cmp$f_cln),
    " | gleiche Zeit in Monaten:", sum(cmp$t_raw == cmp$t_cln), "\n")

surv_at <- function(km, t) round(summary(km, times = t, extend = TRUE)$surv, 3)
res <- data.frame(
  version = c("CLEAN DATA (Autoren)", "RAW DATA (eigenes Cleaning)"),
  N = c(nrow(cln), nrow(raw)),
  births = c(sum(cln$fail), sum(raw$fail)),
  logrank_p = round(c(lr_p(cln), lr_p(raw)), 3),
  surv_m9_10pct  = c(surv_at(km_cln, 9)[1],  surv_at(km_raw, 9)[1]),
  surv_m9_100pct = c(surv_at(km_cln, 9)[2],  surv_at(km_raw, 9)[2]),
  surv_m36_10pct = c(surv_at(km_cln, 36)[1], surv_at(km_raw, 36)[1]),
  surv_m36_100pct= c(surv_at(km_cln, 36)[2], surv_at(km_raw, 36)[2]))
print(res)
write.csv(res, file.path(out, "Figure2_raw_vs_clean.csv"), row.names = FALSE)

# =============================================================================
# SCHRITT 6: Grafiken (weisser Hintergrund)
# =============================================================================
draw_km <- function(km, title, p) {
  par(mar = c(7.5, 4.5, 2.5, 1), las = 1)
  plot(NA, xlim = c(0, 40), ylim = c(0, 1), axes = FALSE, xlab = "",
       ylab = "Share without a birth since baseline", main = title,
       cex.main = 1, font.main = 1)
  abline(h = seq(0, 1, 0.25), col = "grey85")
  lines(km[1], conf.int = FALSE, mark.time = FALSE, col = "grey25", lwd = 1.6)
  lines(km[2], conf.int = FALSE, mark.time = FALSE, col = "grey60", lwd = 1.6)
  abline(v = 9, lwd = 1.2)
  axis(1, at = seq(0, 40, 10))
  axis(2, at = seq(0, 1, 0.25), labels = formatC(seq(0, 1, 0.25), format = "f", digits = 2))
  box()
  mtext("Months since baseline", side = 1, line = 2.5)
  text(39, 0.95, sprintf("Log-rank p = %.2f", p), adj = 1, cex = 0.85)
  legend("bottom", inset = c(0, -0.42), xpd = TRUE, horiz = TRUE,
         legend = c("10% Subsidy", "100% Subsidy"), col = c("grey25", "grey60"),
         lwd = 1.6, text.width = 12)
}

# (a) nur RAW DATA
ragg::agg_png(file.path(out, "Figure2_raw_data.png"), width = 7, height = 5,
              units = "in", res = 200, background = "white")
draw_km(km_raw, "Figure 2 [RAW DATA]: births rebuilt from endline pregnancy roster", lr_p(raw))
dev.off()

# (b) RAW vs. CLEAN nebeneinander
ragg::agg_png(file.path(out, "Figure2_raw_vs_clean.png"), width = 13, height = 5,
              units = "in", res = 200, background = "white")
par(mfrow = c(1, 2))
draw_km(km_cln, "(a) [CLEAN DATA] authors' variables", lr_p(cln))
draw_km(km_raw, "(b) [RAW DATA] own cleaning from survey exports", lr_p(raw))
dev.off()

cat("Gespeichert in", normalizePath(out), "\n")

# =============================================================================
# SCHRITT 7: Figure 2 [RAW DATA] als reine LaTeX-Datei (pgfplots, kein PNG nötig)
# In Overleaf: \usepackage{pgfplots} \pgfplotsset{compat=1.17} in die Präambel,
#              dann \input{Figure2_raw_data.tex}
# =============================================================================
months <- 0:39                                   # Zeit ist in ganzen Monaten gemessen
s_m <- summary(km_raw, times = months, extend = TRUE)
surv_by_arm <- split(s_m$surv, s_m$strata)
coords <- function(v) paste(sprintf("(%d,%.4f)", months, v), collapse = " ")
p_raw <- lr_p(raw)

tex <- c(
  "% Figure 2 (RAW DATA) - benötigt \\usepackage{pgfplots} und \\pgfplotsset{compat=1.17}",
  "\\begin{figure}[htbp]\\centering",
  "\\begin{tikzpicture}",
  "\\begin{axis}[width=0.85\\textwidth, height=0.55\\textwidth,",
  "  xmin=-1, xmax=41, ymin=0, ymax=1.03, xtick={0,10,20,30,40},",
  "  ytick={0,0.25,0.5,0.75,1}, yticklabel style={/pgf/number format/.cd,fixed,fixed zerofill,precision=2},",
  "  ymajorgrids, grid style={gray!25}, xlabel={Months since baseline},",
  "  ylabel={Share without a birth since baseline},",
  "  legend style={at={(0.5,-0.22)}, anchor=north, legend columns=2, draw=black, /tikz/every even column/.append style={column sep=0.4cm}},",
  "  legend cell align=left, tick label style={font=\\small}, label style={font=\\small}]",
  paste0("\\addplot[const plot, black!80, thick] coordinates {", coords(surv_by_arm[[1]]), "};"),
  "\\addlegendentry{10\\% Subsidy}",
  paste0("\\addplot[const plot, black!40, thick] coordinates {", coords(surv_by_arm[[2]]), "};"),
  "\\addlegendentry{100\\% Subsidy}",
  "\\draw[black] (axis cs:9,0) -- (axis cs:9,1.03);",
  "\\end{axis}",
  "\\end{tikzpicture}",
  paste0("\\caption{Share of women who have not given birth since baseline, by treatment arm ",
         "(Kaplan-Meier estimates). The vertical line marks 9 months after baseline. ",
         sprintf("N = %s women; log-rank test of equal survival curves: p = %.3f.}",
                 format(nrow(raw), big.mark = ","), p_raw)),
  "\\label{fig:km_birth}",
  "\\end{figure}")
writeLines(tex, file.path(out, "Figure2_raw_data.tex"))
cat("LaTeX-Figure gespeichert:", file.path(out, "Figure2_raw_data.tex"), "\n")
