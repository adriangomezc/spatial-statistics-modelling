# =============================================================================
# Project setup: packages, paths and the shared plotting style.
# Sourced at the top of every analysis script.
# =============================================================================

suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(tidyr)
  library(readr)
  library(patchwork)
  library(scales)
  library(sf)
})

set.seed(2026)

dir_fig <- "outputs/figures"
dir_tab <- "outputs/tables"
for (d in c(dir_fig, dir_tab)) dir.create(d, recursive = TRUE, showWarnings = FALSE)

data_caption <- "Simulated teaching data. Municipal boundaries of Castell\u00f3n are real; all values are simulated."

# Colours: one categorical set (fixed order) plus sequential and diverging ramps.
pal_cat <- c("#257de0", "#f47230", "#00b894", "#6a4ce2")
pal_seq <- c("#f4f8fd", "#c5dcf6", "#8cbcef", "#4f98e6", "#1f6cc4", "#14498a")
pal_div <- c(low = "#b8442c", mid = "#f2f2f2", high = "#1f6cc4")

theme_project <- function(base_size = 12) {
  theme_minimal(base_size = base_size) +
    theme(
      plot.title.position = "plot",
      plot.title    = element_text(face = "bold", size = rel(1.15)),
      plot.subtitle = element_text(colour = "#555555", margin = margin(b = 8)),
      plot.caption  = element_text(colour = "#777777", size = rel(0.75), hjust = 0),
      panel.grid.minor = element_blank(),
      panel.grid.major = element_line(colour = "#e6e6e6", linewidth = 0.3),
      axis.title    = element_text(colour = "#555555", size = rel(0.85)),
      axis.text     = element_text(colour = "#555555"),
      legend.position = "top",
      legend.justification = "left",
      strip.text    = element_text(face = "bold", hjust = 0)
    )
}
theme_set(theme_project())

# Maps: no axes or grid.
theme_map <- function() {
  theme(axis.text = element_blank(), axis.title = element_blank(),
        panel.grid.major = element_blank(), legend.position = "right")
}

save_fig <- function(plot, name, width = 10, height = 5.5) {
  ggsave(file.path(dir_fig, paste0(name, ".png")), plot,
         width = width, height = height, dpi = 200, bg = "white")
  invisible(plot)
}

save_tab <- function(df, name, digits = 3) {
  df <- dplyr::mutate(df, dplyr::across(where(is.numeric), ~ round(.x, digits)))
  readr::write_csv(df, file.path(dir_tab, paste0(name, ".csv")))
  invisible(df)
}
