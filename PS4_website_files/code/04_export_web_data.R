# =============================================================================
# 04_export_web_data.R – small JSON files for the website in docs/data/
#
# Run AFTER main.R (needs output/Table2_results.csv and
# output/Table2_nophone_raw.csv). Never ships microdata: only aggregate
# numbers (coefficients, KM curves, published facts) are written.
#
# Writes: docs/data/table2.json, km_curve.json, subgroups.json,
#         baseline_facts.json, tfr_world.json (World Bank, see bottom)
# =============================================================================
library(haven)
library(dplyr)
library(survival)
library(jsonlite)

web <- file.path("docs", "data")
dir.create(web, recursive = TRUE, showWarnings = FALSE)
wj <- function(x, f) write_json(x, file.path(web, f), auto_unbox = TRUE,
                                digits = NA, pretty = TRUE, na = "null")

# -----------------------------------------------------------------------------
# 1. Table 2 (full sample) and Table 2b (in-person only)
# -----------------------------------------------------------------------------
t2  <- read.csv(file.path("output", "Table2_results.csv"))
t2b <- read.csv(file.path("output", "Table2_nophone_raw.csv"))

keys   <- c("birth", "preg", "contra", "months", "voucher")
labels <- c("Had a baby", "Got pregnant", "Used contraception",
            "Months on contraception", "Used the voucher")
unit   <- c("share", "share", "share", "months", "share")

ours  <- t2[t2$version == "B: raw data", ]      # our replication (raw data)
paper <- t2[t2$version == "A: clean data", ]    # authors' variables = published Table 2

# Expected values = report tables (PS4 prompt, Section 1). Stop if anything differs.
expect <- list(
  full_A = c(-0.017, -0.019, 0.000, -0.318, 0.032), full_A_se = c(0.012, 0.012, 0.015, 0.399, 0.010),
  full_B = c(-0.016, -0.018, 0.008, -0.194, 0.035), full_B_se = c(0.011, 0.011, 0.013, 0.360, 0.009),
  full_N = c(12542, 12543, 12131, 12107, 12519),    full_cm   = c(0.623, 0.705, 0.531, 9.609, 0.142),
  np_A   = c(-0.019, -0.016, 0.023, 0.401, 0.050),  np_A_se   = c(0.014, 0.014, 0.017, 0.408, 0.010),
  np_B   = c(-0.020, -0.018, 0.024, 0.389, 0.050),  np_B_se   = c(0.012, 0.013, 0.015, 0.350, 0.010),
  np_N   = c(8651, 8651, 8633, 8619, 8646),         np_cm     = c(0.601, 0.682, 0.495, 8.817, 0.108))
chk <- function(got, exp, what) {
  if (any(abs(round(got, 3) - exp) > 1e-9)) {
    print(rbind(got = round(got, 3), expected = exp))
    stop("Mismatch in ", what, " - check before publishing the website.")
  }
}
chk(ours$coef_A, expect$full_A, "full A");  chk(ours$se_A, expect$full_A_se, "full A se")
chk(ours$coef_B, expect$full_B, "full B");  chk(ours$se_B, expect$full_B_se, "full B se")
chk(ours$N, expect$full_N, "full N");       chk(ours$control_mean, expect$full_cm, "full cm")
chk(t2b$coef_A, expect$np_A, "in-person A"); chk(t2b$se_A, expect$np_A_se, "in-person A se")
chk(t2b$coef_B, expect$np_B, "in-person B"); chk(t2b$se_B, expect$np_B_se, "in-person B se")
chk(t2b$N_B, expect$np_N, "in-person N");    chk(t2b$control_mean, expect$np_cm, "in-person cm")
cat("Table 2 / 2b: all values equal the report tables.\n")

cell <- function(b, s) list(coef = b, se = s, lo = round(b - 1.96 * s, 6), hi = round(b + 1.96 * s, 6))
rows <- function(df, nA, nB) lapply(seq_along(keys), function(i) list(
  key = keys[i], label = labels[i], unit = unit[i],
  A = cell(df$coef_A[i], df$se_A[i]), B = cell(df$coef_B[i], df$se_B[i]),
  N = df[[nB]][i], control_mean = df$control_mean[i]))
wj(list(
  note = "Coefficient on 'Full subsidy' (100% vs 10% voucher). OLS, province FE, SE clustered by health centre. 95% CI = coef +/- 1.96*SE.",
  full     = rows(ours, "N", "N"),
  inperson = rows(t2b, "N_A", "N_B"),
  paper    = rows(paper, "N", "N"),
  replication_note = "Paper (authors' variables) Panel B col. 1 = -0.017; ours = -0.016: 6 births / 5 pregnancies are coded differently in the raw data."
), "table2.json")

# -----------------------------------------------------------------------------
# 2. Kaplan-Meier curves (full sample and in-person only), months 0-40
# -----------------------------------------------------------------------------
env <- new.env()
sys.source(file.path("code", "02_figure2.R"), envir = env)   # builds env$raw (KM data)
km_full <- env$raw

phone <- readRDS(file.path("data", "Clean_data", "04_Endline",
                           "endline_wom_allcomplete_clean_nopii.rds")) |>
  filter(ew_survey_complete == 1) |>
  transmute(new_hhid, phone = as.numeric(zap_labels(TELEPHONIQUE_endline))) |>
  distinct(new_hhid, .keep_all = TRUE)
km_inp <- km_full |> left_join(phone, by = "new_hhid") |> filter(phone %in% 0)

km_json <- function(df) {
  fit <- survfit(Surv(time, fail) ~ arm, data = df)
  s   <- summary(fit, times = 0:40, extend = TRUE)
  arm <- ifelse(grepl("100%", s$strata), "free", "discount")
  lr  <- survdiff(Surv(time, fail) ~ arm, data = df)
  list(N = nrow(df),
       N_by_arm = as.list(table(ifelse(df$arm == "100% Subsidy", "free", "discount"))),
       births = sum(df$fail),
       logrank_p = round(1 - pchisq(lr$chisq, df = 1), 3),
       curves = lapply(c("discount", "free"), function(a) list(
         arm = a,
         points = lapply(which(arm == a), function(j) list(
           t = s$time[j], s = round(s$surv[j], 4), lo = round(s$lower[j], 4),
           hi = round(s$upper[j], 4), n_risk = s$n.risk[j])))))
}
kmf <- km_json(km_full); kmi <- km_json(km_inp)
if (kmf$N != 12490 || kmf$logrank_p != 0.555) stop("KM full sample does not match report (N 12,490; p 0.555)")
wj(list(full = kmf, inperson = kmi,
        note = "Share of women without a new birth since baseline (Kaplan-Meier, 95% CI). Rebuilt from the endline pregnancy roster (code/02_figure2.R)."),
   "km_curve.json")
cat("KM: full N =", kmf$N, "p =", kmf$logrank_p, "| in-person N =", kmi$N, "p =", kmi$logrank_p, "\n")

# -----------------------------------------------------------------------------
# 3. Subgroups - hard-coded from the paper, NOT re-estimated by us.
#    Panel A: paper Table 3. Panel B (with baseline controls): online appendix
#    Table A.6, which also reports the SE of the voucher effect.
# -----------------------------------------------------------------------------
sg <- data.frame(
  key   = c("all", "unmet", "wife_nowant", "husb_nowant", "nonuser", "afford", "near", "neither"),
  label = c("Everyone (our replication)", "had an 'unmet need' for contraception",
            "didn't want a child in the next 2 years", "whose husband didn't want a child soon",
            "weren't using modern contraception", "said they couldn't afford contraception",
            "live less than 2 km from the health centre",
            "where neither spouse wanted a child soon"),
  # Panel A - paper Table 3 (voucher SE not used here)
  birth_A      = c(-0.017, -0.011, -0.016, -0.013, -0.011, -0.025, -0.025, -0.010),
  birth_se_A   = c( 0.012,  0.015,  0.013,  0.016,  0.012,  0.017,  0.028,  0.018),
  voucher_A    = c( 0.032,  0.042,  0.037,  0.033,  0.029,  0.037,  0.095,  0.035),
  voucher_se_A = c( 0.010,     NA,     NA,     NA,     NA,     NA,     NA,     NA),
  # Panel B - appendix Table A.6 (first row = our replication, Panel B)
  birth_B      = c(-0.016, -0.011, -0.019, -0.014, -0.010, -0.027, -0.025, -0.013),
  birth_se_B   = c( 0.011,  0.014,  0.013,  0.016,  0.012,  0.016,  0.028,  0.018),
  voucher_B    = c( 0.035,  0.043,  0.040,  0.036,  0.030,  0.039,  0.088,  0.037),
  voucher_se_B = c( 0.009,  0.014,  0.012,  0.012,  0.009,  0.013,  0.022,  0.014),
  N_B          = c(12542, 4649, 7583, 4724, 8191, 4519, 2060, 3771))
sg$source_A <- c("our replication, Table 2 Panel A", rep("paper Table 3", 7))
sg$source_B <- c("our replication, Table 2 Panel B", rep("paper appendix Table A.6", 7))
stopifnot(abs(sg$birth_A[1] - ours$coef_A[1]) < 1e-9, abs(sg$birth_B[1] - ours$coef_B[1]) < 1e-9,
          abs(sg$voucher_A[1] - ours$coef_A[5]) < 1e-9, abs(sg$voucher_B[1] - ours$coef_B[5]) < 1e-9)
wj(list(note = "Panel A: paper Table 3; Panel B: online appendix Table A.6 (Dupas et al. 2025). Not re-estimated by us.",
        groups = sg,
        # authors' own robustness check closest to our phone check (appendix Table A.7)
        authors_insecurity = list(source = "paper appendix Table A.7, 'Excluding villages affected by insecurity' (with baseline controls)",
                                  birth = -0.020, birth_se = 0.013, voucher = 0.049, voucher_se = 0.011, N = 8280),
        # attrition balance (appendix Table A.3)
        attrition = list(source = "paper appendix Table A.3", coef = -0.016, se = 0.016, control_mean = 0.874)),
   "subgroups.json")

# -----------------------------------------------------------------------------
# 4. Baseline facts - source: paper Table 1 / text
# -----------------------------------------------------------------------------
wj(list(source = "paper Table 1 (baseline, focal wives)",
        age = 28, no_school = 0.83, polygamous = 0.45, electricity = 0.01,
        pregnancies_before = 3.5, desired_children = 6.0, want_another = 0.92,
        using_modern = 0.31, unmet_need = 0.38, cannot_afford = 0.41,
        women = 14500, villages = 499, health_centres = 100, phone_share = 0.34,
        attrition_phone = 0.18, attrition_inperson = 0.10,
        # balance check: appendix Table A.1 (analytic sample), columns "Control" (10%) and "Treatment" (100%)
        balance = list(
          list(label = "Age",                          c = 28.359, t = 28.372, p = 0.59, unit = "years"),
          list(label = "Pregnancies before baseline",  c = 3.493,  t = 3.525,  p = 0.76, unit = "n"),
          list(label = "Children wanted in total",     c = 5.4,    t = 5.479,  p = 0.31, unit = "n"),
          list(label = "Wants another child",          c = 0.924,  t = 0.921,  p = 0.72, unit = "share"),
          list(label = "Uses modern contraception",    c = 0.332,  t = 0.312,  p = 0.34, unit = "share"),
          list(label = "Has an unmet need",            c = 0.378,  t = 0.391,  p = 0.60, unit = "share"),
          list(label = "Says she couldn't afford it",  c = 0.386,  t = 0.436,  p = 0.03, unit = "share"))),
   "baseline_facts.json")

# -----------------------------------------------------------------------------
# 5. World Bank fertility rate (births per woman). NB: indicator code is
#    SP.DYN.TFRT.IN (the API answers "invalid value" to SP.DYN.TFR.IN).
# -----------------------------------------------------------------------------
wb_url <- "https://api.worldbank.org/v2/country/all/indicator/SP.DYN.TFRT.IN?format=json&per_page=20000&date=1990:2025"
wb <- tryCatch(fromJSON(wb_url), error = function(e) NULL)
if (is.null(wb)) {
  message("World Bank API not reachable - keeping existing docs/data/tfr_world.json")
} else {
  ctry <- fromJSON("https://api.worldbank.org/v2/country?format=json&per_page=400")[[2]]
  agg  <- ctry$id[ctry$region$value == "Aggregates"]
  d <- data.frame(iso3 = wb[[2]]$countryiso3code, name = wb[[2]]$country$value,
                  year = as.integer(wb[[2]]$date), value = wb[[2]]$value) |>
    filter(!is.na(value), iso3 != "")
  cover <- table(d$year[!d$iso3 %in% agg])
  yr <- max(as.integer(names(cover)[cover >= 200]))      # latest year with good coverage
  cur <- filter(d, year == yr, !iso3 %in% agg) |> arrange(desc(value))
  wj(list(source_url = wb_url, indicator = "SP.DYN.TFRT.IN", year = yr,
          lastupdated = wb[[1]]$lastupdated,
          world = d$value[d$iso3 == "WLD" & d$year == yr],
          ssa   = d$value[d$iso3 == "SSF" & d$year == yr],
          bfa_rank = which(cur$iso3 == "BFA"), n_countries = nrow(cur),
          countries = setNames(lapply(seq_len(nrow(cur)), function(i)
            list(name = cur$name[i], v = round(cur$value[i], 3))), cur$iso3),
          series = lapply(list(BFA = "BFA", WLD = "WLD", SSF = "SSF"), function(k)
            filter(d, iso3 == k) |> arrange(year) |> select(year, value))),
     "tfr_world.json")
}
cat("Web data written to", normalizePath(web), "\n")
