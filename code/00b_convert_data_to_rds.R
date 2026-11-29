# =============================================================================
# 00b – Convert the authors' .dta files to compressed .rds files (RUN ONCE)
#
# The original .dta files are too large for GitHub (> 25-100 MB). This script
# reads each .dta file with haven::read_dta() and saves exactly the same data
# frame as a compressed .rds file (labels and Stata missing values .d/.r are
# kept). The .dta copies in data/ are then deleted, because only the .rds files
# go into the repository.
#
# The .rds files are already in the repository -> this script does NOT need to
# be run to replicate our results. It documents how the data files were made.
# =============================================================================

library(haven)

files <- c(
  file.path("data", "Analysis_data", "baseline_woman_outcomes_nopii.dta"),
  file.path("data", "Analysis_data", "baseline_husband_outcomes_nopii.dta"),
  file.path("data", "Analysis_data", "endline_woman_outcomes_nopii.dta"),
  file.path("data", "Analysis_data", "endline_husband_outcomes_nopii.dta"),
  file.path("data", "Clean_data", "02_Baseline", "01_Individual", "baseline_focal_wife_clean_nopii.dta"),
  file.path("data", "Clean_data", "04_Endline", "endline_wom_allcomplete_clean_nopii.dta")
)

for (f in files) {
  if (!file.exists(f)) { cat("NOT FOUND:", f, "\n"); next }
  rds <- sub("\\.dta$", ".rds", f)
  d <- read_dta(f)
  saveRDS(d, rds, compress = "xz")
  stopifnot(identical(readRDS(rds), d))   # check: content is identical
  file.remove(f)
  cat(sprintf("%-75s %6.1f MB\n", rds, file.size(rds) / 1024^2))
}
cat("\nDone. Every file should be below 25 MB.\n")
