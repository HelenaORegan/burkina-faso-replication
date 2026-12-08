# =============================================================================
# 05_test_web_data.R – checks that every number the website reads from
# docs/data/*.json equals the tables in our report (PS4, Section 1).
# Run from the repository root:  Rscript code/05_test_web_data.R
# Exits with an error (non-zero status) if anything differs.
# =============================================================================
library(jsonlite)
d  <- function(f) fromJSON(file.path("docs", "data", f), simplifyVector = FALSE)
t2 <- d("table2.json"); km <- d("km_curve.json"); sg <- d("subgroups.json")
bf <- d("baseline_facts.json"); tfr <- d("tfr_world.json")

fails <- 0
ok <- function(got, exp, what) {
  if (is.null(got) || abs(got - exp) > 1e-9) { cat("FAIL", what, ": got", format(got), "expected", exp, "\n"); fails <<- fails + 1 }
}
keys <- c("birth", "preg", "contra", "months", "voucher")
row  <- function(s, k) Filter(function(r) r$key == k, t2[[s]])[[1]]

# --- Table 2 (full sample) and Table 2b (in-person only): coef, se, N, control mean
exp <- list(
  full = list(A = c(-0.017, -0.019, 0.000, -0.318, 0.032), Ase = c(0.012, 0.012, 0.015, 0.399, 0.010),
              B = c(-0.016, -0.018, 0.008, -0.194, 0.035), Bse = c(0.011, 0.011, 0.013, 0.360, 0.009),
              N = c(12542, 12543, 12131, 12107, 12519),    cm  = c(0.623, 0.705, 0.531, 9.609, 0.142)),
  inperson = list(A = c(-0.019, -0.016, 0.023, 0.401, 0.050), Ase = c(0.014, 0.014, 0.017, 0.408, 0.010),
                  B = c(-0.020, -0.018, 0.024, 0.389, 0.050), Bse = c(0.012, 0.013, 0.015, 0.350, 0.010),
                  N = c(8651, 8651, 8633, 8619, 8646),        cm  = c(0.601, 0.682, 0.495, 8.817, 0.108)))
for (s in names(exp)) for (i in seq_along(keys)) {
  r <- row(s, keys[i]); e <- exp[[s]]
  ok(r$A$coef, e$A[i], paste(s, keys[i], "A coef")); ok(r$A$se, e$Ase[i], paste(s, keys[i], "A se"))
  ok(r$B$coef, e$B[i], paste(s, keys[i], "B coef")); ok(r$B$se, e$Bse[i], paste(s, keys[i], "B se"))
  ok(r$N, e$N[i], paste(s, keys[i], "N"));            ok(r$control_mean, e$cm[i], paste(s, keys[i], "control mean"))
  ok(r$A$lo, round(e$A[i] - 1.96 * e$Ase[i], 6), paste(s, keys[i], "A CI lo"))
  ok(r$A$hi, round(e$A[i] + 1.96 * e$Ase[i], 6), paste(s, keys[i], "A CI hi"))
}
# paper's Panel B col. 1 (authors' variables) = -0.017
ok(row("paper", "birth")$B$coef, -0.017, "paper Panel B col 1")
# headline CI for births in percentage points: [-4.1, +0.7]
ok(round(row("full", "birth")$A$lo * 100, 1), -4.1, "birth CI lo (pp)")
ok(round(row("full", "birth")$A$hi * 100, 1),  0.7, "birth CI hi (pp)")

# --- Kaplan-Meier
ok(km$full$N, 12490, "KM N"); ok(km$full$logrank_p, 0.555, "KM log-rank p")
ok(length(km$full$curves[[1]]$points), 41, "KM monthly steps 0-40")

# --- Subgroups (paper Table 3), Panel A
g <- sg$groups; names(g) <- vapply(g, `[[`, "", "key")
sgA <- list(unmet = c(-0.011, 0.015, 0.042), wife_nowant = c(-0.016, 0.013, 0.037), husb_nowant = c(-0.013, 0.016, 0.033),
            nonuser = c(-0.011, 0.012, 0.029), afford = c(-0.025, 0.017, 0.037), near = c(-0.025, 0.028, 0.095),
            neither = c(-0.010, 0.018, 0.035))
for (k in names(sgA)) { ok(g[[k]]$birth_A, sgA[[k]][1], paste("sg", k, "birth")); ok(g[[k]]$birth_se_A, sgA[[k]][2], paste("sg", k, "se")); ok(g[[k]]$voucher_A, sgA[[k]][3], paste("sg", k, "voucher")) }

# --- Baseline facts (paper Table 1)
fx <- c(age = 28, no_school = 0.83, polygamous = 0.45, electricity = 0.01, pregnancies_before = 3.5,
        desired_children = 6.0, want_another = 0.92, using_modern = 0.31, unmet_need = 0.38, cannot_afford = 0.41)
for (k in names(fx)) ok(bf[[k]], fx[[k]], paste("fact", k))

# --- World Bank map data: only informative (the World Bank revises its data; the
#     website text reads these numbers from the JSON, so it stays consistent)
if (tfr$year != 2024 || abs(tfr$countries$BFA$v - 4.11) > 1e-9 || tfr$bfa_rank != 23)
  warning("World Bank data changed since 2 Dec 2026 (now: ", tfr$year, ", Burkina ", tfr$countries$BFA$v,
          ", rank ", tfr$bfa_rank, "). Re-read the map section once.")

if (fails > 0) stop(fails, " check(s) failed") else cat("All web-data checks passed.\n")
