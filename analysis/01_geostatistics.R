# =============================================================================
# 01 - Geostatistics: mapping elevation from 100 scattered measurements
#
# Question: what is the elevation surface over the whole region, how
# uncertain is it, and what is the elevation at the unsampled location (3, 3)?
#
# Steps: exploration -> trend + variogram candidates -> leave-one-out
# cross-validation to choose among them -> kriging map, standard error map
# and point prediction.
# =============================================================================

source("R/setup.R")
suppressPackageStartupMessages(library(gstat))

elev <- read_csv("data/elevation.csv", show_col_types = FALSE)
pts  <- st_as_sf(elev, coords = c("x", "y"), remove = FALSE)   # planar coordinates, no CRS

# ---- 1. Exploration ---------------------------------------------------------------
summ <- elev |> summarise(n = n(), mean = mean(elevation), sd = sd(elevation),
                          min = min(elevation), max = max(elevation))
save_tab(summ, "geo_summary", digits = 1)

trend_fit <- lm(elevation ~ x + y, data = elev)
save_tab(data.frame(term = names(coef(trend_fit)), estimate = coef(trend_fit),
                    std_error = summary(trend_fit)$coefficients[, 2],
                    r_squared = summary(trend_fit)$r.squared),
         "geo_linear_trend", digits = 2)

p_map <- ggplot(elev, aes(x, y, colour = elevation)) +
  geom_point(size = 3) +
  scale_colour_gradientn(colours = pal_seq[-1], name = "Elevation (m)") +
  coord_equal() +
  theme(legend.position = "right") +
  labs(title = "Sampling locations", x = "x", y = "y")
p_xy <- elev |>
  pivot_longer(c(x, y), names_to = "coordinate", values_to = "value") |>
  ggplot(aes(value, elevation)) +
  geom_point(colour = "#191919", alpha = 0.6, size = 1.6) +
  geom_smooth(method = "lm", formula = y ~ x, se = FALSE, colour = pal_cat[2], linewidth = 0.8) +
  facet_wrap(~coordinate, ncol = 1) +
  labs(title = "Elevation against each coordinate", x = "Coordinate", y = "Elevation (m)")
p1 <- (p_map | p_xy) + plot_layout(widths = c(1.2, 1)) +
  plot_annotation(
    title = "Elevation rises steadily towards the north",
    subtitle = sprintf("100 measurements. A linear trend in the coordinates explains %.0f%% of the variance",
                       100 * summary(trend_fit)$r.squared),
    caption = "Simulated teaching data.", theme = theme_project())
save_fig(p1, "fig01_geo_exploration", height = 5.5)

# ---- 2. Candidate models: trend x variogram family ---------------------------------
trends <- list("Constant (ordinary kriging)" = elevation ~ 1,
               "Linear trend"                = elevation ~ x + y,
               "Quadratic trend"             = elevation ~ x + y + I(x^2) + I(y^2) + I(x * y))
families <- c(Exponential = "Exp", Spherical = "Sph", "Matern (kappa = 1.5)" = "Mat")
cutoff <- 4; width <- 0.4

fit_vgm <- function(formula, family) {
  v <- variogram(formula, pts, cutoff = cutoff, width = width)
  s2 <- var(residuals(lm(formula, data = elev)))
  init <- vgm(psill = 0.6 * s2, model = family, range = 1.5, nugget = 0.4 * s2,
              kappa = if (family == "Mat") 1.5 else 0.5)
  m <- suppressWarnings(fit.variogram(v, init))
  ok <- !isTRUE(attr(m, "singular")) && all(m$range >= 0) && all(m$psill >= 0)
  list(v = v, m = m, converged = ok)
}

cv_rows <- list(); fits <- list()
for (tn in names(trends)) for (fn in names(families)) {
  f <- fit_vgm(trends[[tn]], families[[fn]])
  fits[[paste(tn, fn, sep = " | ")]] <- f
  if (!f$converged) {   # e.g. negative range: the family cannot describe these residuals
    cv_rows[[length(cv_rows) + 1]] <- data.frame(trend = tn, variogram = fn, fit_converged = FALSE)
    next
  }
  cv <- krige.cv(trends[[tn]], pts, model = f$m, nfold = nrow(pts), verbose = FALSE)
  z <- cv$residual / sqrt(cv$var1.var)
  cv_rows[[length(cv_rows) + 1]] <- data.frame(
    trend = tn, variogram = fn, fit_converged = TRUE,
    nugget = f$m$psill[1], partial_sill = f$m$psill[2], range = f$m$range[2],
    nugget_share_pct = 100 * f$m$psill[1] / sum(f$m$psill),
    cv_mean_error = mean(cv$residual), cv_rmse = sqrt(mean(cv$residual^2)),
    cv_mae = mean(abs(cv$residual)),
    cv_mean_sq_std_error = mean(z^2),                 # ~1 if the kriging variance is right
    cv_coverage95 = 100 * mean(abs(z) <= qnorm(0.975)))
}
cv_tab <- bind_rows(cv_rows) |> arrange(!fit_converged, cv_rmse)
save_tab(cv_tab, "geo_model_selection_cv", digits = 2)

# Selection rule: lowest cross-validated RMSE among models whose kriging variance
# is calibrated (mean squared standardised error between 0.8 and 1.2).
cv_tab <- cv_tab |>
  mutate(calibrated = fit_converged & cv_mean_sq_std_error >= 0.8 & cv_mean_sq_std_error <= 1.2)
save_tab(cv_tab, "geo_model_selection_cv", digits = 2)
best <- cv_tab |> filter(calibrated) |> slice_min(cv_rmse, n = 1)
best_key <- paste(best$trend, best$variogram, sep = " | ")
best_formula <- trends[[best$trend]]
best_model <- fits[[best_key]]$m
message("Selected: ", best_key)

# ---- 3. Variograms: why a trend is needed, and the fitted models -------------------
v_raw <- variogram(elevation ~ 1, pts, cutoff = cutoff, width = width)
v_res <- fits[[paste(best$trend, names(families)[1], sep = " | ")]]$v
vg_df <- bind_rows(
  data.frame(type = "Raw elevation (no trend removed)", dist = v_raw$dist, gamma = v_raw$gamma),
  data.frame(type = paste0("Residuals after ", tolower(best$trend)), dist = v_res$dist, gamma = v_res$gamma))
p_v1 <- ggplot(vg_df, aes(dist, gamma, colour = type)) +
  geom_point(size = 2) + geom_line(linewidth = 0.4) +
  scale_colour_manual(values = c("#9a9a9a", "#191919"), name = NULL) +
  guides(colour = guide_legend(ncol = 1)) +
  labs(title = "Removing the trend stabilises the variogram",
       x = "Distance", y = "Semivariance")

ok_families <- names(families)[vapply(names(families), function(fn)
  fits[[paste(best$trend, fn, sep = " | ")]]$converged, logical(1))]
line_df <- bind_rows(lapply(ok_families, function(fn) {
  m <- fits[[paste(best$trend, fn, sep = " | ")]]$m
  l <- variogramLine(m, maxdist = cutoff, n = 200)
  data.frame(family = fn, dist = l$dist, gamma = l$gamma)
}))
p_v2 <- ggplot() +
  geom_point(data = data.frame(dist = v_res$dist, gamma = v_res$gamma), aes(dist, gamma),
             colour = "#191919", size = 2) +
  geom_line(data = filter(line_df, family == best$variogram), aes(dist, gamma),
            colour = pal_cat[2], linewidth = 0.9) +
  expand_limits(y = 0) +
  labs(title = paste("Selected model:", tolower(best$variogram), "covariance"),
       x = "Distance", y = "Semivariance")
p2 <- (p_v1 | p_v2) +
  plot_annotation(
    subtitle = sprintf("Empirical variograms (bins of %.1f up to distance %d). Nugget = %.0f%% of the residual variance in the selected model",
                       width, cutoff, best$nugget_share_pct),
    caption = "Simulated teaching data.", theme = theme_project())
save_fig(p2, "fig02_geo_variograms", height = 5)

# ---- 4. Cross-validation figure ------------------------------------------------------
p3 <- cv_tab |>
  filter(fit_converged) |>
  mutate(trend = factor(trend, levels = names(trends))) |>
  ggplot(aes(cv_rmse, trend, colour = variogram)) +
  geom_point(aes(shape = calibrated), size = 3.5, position = position_dodge(width = 0.5)) +
  scale_shape_manual(values = c(`TRUE` = 16, `FALSE` = 1),
                     labels = c(`TRUE` = "Calibrated variance", `FALSE` = "Variance off by > 20%"),
                     name = NULL) +
  scale_colour_manual(values = setNames(pal_cat[1:3], names(families)), name = NULL) +
  scale_x_continuous(limits = c(35, 45)) +
  labs(title = "All candidate models predict about equally well",
       subtitle = "Leave-one-out CV. Hollow points: kriging standard errors badly mis-calibrated (MSSE outside 0.8-1.2)",
       x = "Cross-validated RMSE (m)", y = NULL, caption = "Simulated teaching data.")
save_fig(p3, "fig03_geo_cross_validation", height = 4.2)

# ---- 5. Kriging map and uncertainty --------------------------------------------------------
grid <- expand.grid(x = seq(0, 6, length.out = 121), y = seq(0, 6, length.out = 121))
grid_sf <- st_as_sf(grid, coords = c("x", "y"), remove = FALSE)
kr <- krige(best_formula, pts, grid_sf, model = best_model, debug.level = 0)
grid$pred <- kr$var1.pred
grid$se   <- sqrt(pmax(kr$var1.var, 0))   # tiny negative values are numerical noise

k1 <- ggplot(grid, aes(x, y)) +
  geom_raster(aes(fill = pred)) +
  geom_contour(aes(z = pred), colour = "white", linewidth = 0.25, bins = 10) +
  geom_point(data = elev, aes(x, y), inherit.aes = FALSE, size = 0.7, colour = "#191919") +
  scale_fill_gradientn(colours = pal_seq[-1], name = "Elevation (m)") +
  coord_equal(expand = FALSE) +
  theme(legend.position = "right", legend.key.height = unit(1.1, "cm")) +
  labs(title = "Predicted elevation", x = NULL, y = NULL)
k2 <- ggplot(grid, aes(x, y)) +
  geom_raster(aes(fill = se)) +
  geom_point(data = elev, aes(x, y), inherit.aes = FALSE, size = 0.7, colour = "#191919") +
  scale_fill_gradientn(colours = c("#fff7ef", "#f9c49a", "#f47230", "#a8431a"), name = "SE (m)",
                       limits = c(floor(quantile(grid$se, 0.01)), ceiling(max(grid$se))),
                       oob = scales::squish) +
  coord_equal(expand = FALSE) +
  theme(legend.position = "right", legend.key.height = unit(1.1, "cm")) +
  labs(title = "Kriging standard error", x = NULL, y = NULL)
p4 <- (k1 | k2) + plot_annotation(
  title = paste0("Universal kriging: ", tolower(best$trend), ", ", tolower(best$variogram), " covariance"),
  subtitle = "Black dots = sampled locations. Uncertainty grows away from the data and towards the edges",
  caption = "Simulated teaching data.", theme = theme_project())
save_fig(p4, "fig04_geo_kriging_maps", height = 5.2)
dir.create("outputs/cache", showWarnings = FALSE)
saveRDS(k1 + labs(title = "Geostatistics", subtitle = "Universal kriging of elevation") + theme_map() +
          theme(legend.position = "bottom", legend.key.width = unit(1, "cm"), legend.title = element_blank()),
        "outputs/cache/hero_geo.rds")

# ---- 6. Point prediction at (3, 3) -------------------------------------------------------
target <- st_as_sf(data.frame(x = 3, y = 3), coords = c("x", "y"), remove = FALSE)
kp <- krige(best_formula, pts, target, model = best_model, debug.level = 0)
pp <- data.frame(x = 3, y = 3, model = best_key,
                 prediction = kp$var1.pred, standard_error = sqrt(kp$var1.var),
                 lower95 = kp$var1.pred - qnorm(0.975) * sqrt(kp$var1.var),
                 upper95 = kp$var1.pred + qnorm(0.975) * sqrt(kp$var1.var))
save_tab(pp, "geo_point_prediction", digits = 1)

message("01_geostatistics.R done")
