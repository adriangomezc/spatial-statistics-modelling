# =============================================================================
# Run the whole analysis from the project root:
#     Rscript run_all.R
# or open the folder in RStudio / VS Code and source this file.
# Runtime: about 2-3 minutes (the point-pattern envelopes take most of it).
# =============================================================================

if (!file.exists("run_all.R")) {
  stop("Run this script from the project root (the folder that contains run_all.R).")
}

needed <- c("ggplot2", "dplyr", "tidyr", "readr", "patchwork", "scales", "sf",
            "gstat", "spatstat", "spdep", "mgcv", "knitr", "rmarkdown")
missing <- needed[!vapply(needed, requireNamespace, logical(1), quietly = TRUE)]
if (length(missing) > 0) {
  stop("Missing packages: ", paste(missing, collapse = ", "),
       "\nInstall them with: install.packages(c(",
       paste0('"', missing, '"', collapse = ", "), "))")
}

steps <- c("analysis/01_geostatistics.R",
           "analysis/02_point_patterns.R",
           "analysis/03_areal_disease_mapping.R",
           "analysis/04_overview_figure.R")
for (s in steps) {
  message("\n==> ", s)
  source(s, local = new.env(), encoding = "UTF-8")
}

writeLines(capture.output(sessionInfo()), "outputs/session_info.txt")

if (nzchar(Sys.which("quarto"))) {
  message("\n==> Rendering report/report.qmd -> docs/index.html")
  system2("quarto", c("render", "report/report.qmd"))
} else {
  message("\nQuarto not found: skipping the HTML report (figures and tables are in outputs/).")
}
message("\nDone.")
