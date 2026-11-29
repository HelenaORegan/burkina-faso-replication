# =============================================================================
# 00 – Manuelle Datumskorrekturen der Autoren als CSV speichern (EINMALIG)
#
# Die Autoren korrigieren in Code/01_Cleaning/ew_clean_extra.do (in ihrem
# Replikationspaket, openICPSR 215841) 82 Geburtsjahre/-monate per Hand und
# markieren Frauen mit unsicheren Geburtsdaten (an_ew_dob_uncertain).
# Da wir den Code der Autoren nicht in unser Repository stellen, übertragen wir
# nur diese Korrekturwerte (= Daten) in zwei CSV-Dateien:
#   data/author_corrections/dob_corrections.csv
#   data/author_corrections/dob_uncertain_ids.csv
#
# Diese CSV-Dateien liegen bereits im Repository -> dieses Skript muss für die
# Replikation NICHT ausgeführt werden. Es dokumentiert, woher die Werte stammen.
# Zum erneuten Erzeugen: Pfad unten auf die Datei ew_clean_extra.do aus dem
# Replikationspaket der Autoren setzen und das Skript ausführen.
# =============================================================================

do_file <- "C:/Users/helen/Downloads/215841-V1/Code/01_Cleaning/ew_clean_extra.do"

extra <- readLines(do_file, warn = FALSE)

# replace ew_s7q7_child[y|m]ob_new_X = WERT if new_womid_final == "ID"
fix_re <- '^\\s*replace (ew_s7q7_child[ym]ob_new_[0-9]+) = ([0-9]+) if new_womid_final == "([0-9]+)"'
fixes  <- regmatches(extra, regexec(fix_re, extra))
fixes  <- do.call(rbind, lapply(fixes[lengths(fixes) == 4], function(m) m[2:4]))
fixes  <- data.frame(variable = fixes[, 1], value = fixes[, 2],
                     new_womid_final = fixes[, 3])

unc_line <- grep("an_ew_dob_uncertain = 1", extra, value = TRUE)
unc_ids  <- regmatches(unc_line, gregexpr("[0-9]{10}", unc_line))[[1]]

dir.create(file.path("data", "author_corrections"), showWarnings = FALSE, recursive = TRUE)
write.csv(fixes, file.path("data", "author_corrections", "dob_corrections.csv"),
          row.names = FALSE)
write.csv(data.frame(new_womid_final = unc_ids),
          file.path("data", "author_corrections", "dob_uncertain_ids.csv"),
          row.names = FALSE)
cat("Korrekturen:", nrow(fixes), "| unsichere Geburtsdaten:", length(unc_ids), "\n")
