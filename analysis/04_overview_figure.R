# =============================================================================
# 04 - Overview figure for the README: one panel per type of spatial data.
# Combines panels saved by scripts 01-03 in outputs/cache/.
# =============================================================================

source("R/setup.R")

panels <- lapply(c("hero_geo", "hero_pp", "hero_area"),
                 function(f) readRDS(file.path("outputs/cache", paste0(f, ".rds"))))
p <- wrap_plots(panels, nrow = 1) +
  plot_annotation(
    title = "Three kinds of spatial data, three modelling frameworks",
    caption = "Simulated teaching data. Municipal boundaries of Castell\u00f3n are real; all values are simulated.",
    theme = theme_project())
save_fig(p, "fig00_overview", width = 12, height = 4.8)
message("04_overview_figure.R done")
