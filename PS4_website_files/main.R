# =============================================================================
# main.R – reproduces all tables and figures of our PS3 replication report
# Dupas, Jayachandran, Lleras-Muney & Rossi (2025, AER 115(8))
#
# How to run: open burkina-faso-replication.Rproj in RStudio (this sets the
# working directory to the repository folder), then run this file.
# All results are written to the folder output/.
# =============================================================================

# Install any missing packages (only the first time)
pkgs <- c("haven", "dplyr", "fixest", "survival", "flextable", "officer", "ragg", "jsonlite")
missing <- pkgs[!pkgs %in% rownames(installed.packages())]
if (length(missing) > 0) install.packages(missing)

if (!file.exists("main.R")) stop("Please set the working directory to the repository folder.")

source(file.path("code", "01_table2.R"), echo = FALSE)                    # Table 2 (clean + raw data)
rm(list = ls())
source(file.path("code", "02_figure2.R"), echo = FALSE)                   # Figure 2 (Kaplan-Meier)
rm(list = ls())
source(file.path("code", "03_table2_robustness_nophone.R"), echo = FALSE) # Table 2b robustness
rm(list = ls())
source(file.path("code", "04_export_web_data.R"), echo = FALSE)          # JSON for the website (docs/data)
rm(list = ls())
source(file.path("code", "05_test_web_data.R"), echo = FALSE)            # checks website numbers

cat("\nDone. All results are in the folder output/\n")
