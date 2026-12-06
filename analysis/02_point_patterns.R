# =============================================================================
# 02 - Point patterns: random, regular or clustered?
#
# Four patterns of events in the unit square (nests, trees, robberies,
# truffles). For each one: test complete spatial randomness (CSR) with
# quadrat counts, the Clark-Evans index and Monte Carlo envelopes of the
# L and G functions; then fit a point-process model that matches the
# detected structure and check its fit with new envelopes.
# =============================================================================

source("R/setup.R")
suppressPackageStartupMessages({
  library(spatstat.geom); library(spatstat.explore); library(spatstat.model)
})

nsim <- 199                                   # Monte Carlo simulations per envelope
W <- owin(c(0, 1), c(0, 1))                   # observation window: the unit square
raw <- read_csv("data/point_patterns.csv", show_col_types = FALSE)
pattern_names <- c("nests", "trees", "robberies", "truffles")
pp <- lapply(setNames(pattern_names, pattern_names),
             function(p) with(filter(raw, pattern == p), ppp(x, y, window = W)))
label <- c(nests = "Nests", trees = "Trees", robberies = "Robberies", truffles = "Truffles")

# ---- 1. Overview -------------------------------------------------------------------
p1 <- raw |>
  mutate(pattern = factor(label[pattern], levels = label)) |>
  ggplot(aes(x, y)) +
  geom_point(size = 0.9, colour = "#191919") +
  facet_wrap(~pattern, nrow = 1) +
  coord_equal(xlim = c(0, 1), ylim = c(0, 1), expand = FALSE) +
  scale_x_continuous(breaks = c(0, 0.5, 1)) + scale_y_continuous(breaks = c(0, 0.5, 1)) +
  theme(panel.border = element_rect(fill = NA, colour = "#bbbbbb"),
        panel.spacing = unit(1.2, "lines")) +
  labs(title = "Four point patterns in the unit square",
       subtitle = sprintf("%s events",
                          paste(sprintf("%s: %d", label, sapply(pp, npoints)), collapse = ", ")),
       x = NULL, y = NULL, caption = "Simulated teaching data.")
save_fig(p1, "fig05_pp_overview", height = 3.6)

# ---- 2. CSR tests -------------------------------------------------------------------
csr <- bind_rows(lapply(pattern_names, function(p) {
  X <- pp[[p]]
  qt <- quadrat.test(X, nx = 4, ny = 4)
  ce <- clarkevans.test(X, correction = "Donnelly", alternative = "two.sided", nsim = 999)
  dclf <- dclf.test(X, Lest, nsim = nsim, verbose = FALSE)
  data.frame(pattern = p, n = npoints(X), intensity = intensity(X),
             mean_nn_distance = mean(nndist(X)), min_nn_distance = min(nndist(X)),
             quadrat_chi2 = unname(qt$statistic), quadrat_p = qt$p.value,
             clark_evans_R = unname(ce$statistic), clark_evans_p = ce$p.value,
             dclf_L_p = dclf$p.value)
})) |>
  mutate(structure = case_when(dclf_L_p >= 0.05 & clark_evans_p >= 0.05 ~ "compatible with CSR",
                               clark_evans_R > 1 ~ "regular (inhibition)",
                               TRUE ~ "clustered"))
save_tab(csr, "pp_csr_tests", digits = 4)

# ---- 3. L and G functions with global envelopes under CSR ---------------------------------
env_df <- function(fun, transform = NULL) {
  bind_rows(lapply(pattern_names, function(p) {
    e <- envelope(pp[[p]], fun, nsim = nsim, global = TRUE, verbose = FALSE,
                  correction = if (identical(fun, Lest)) "isotropic" else "km")
    d <- as.data.frame(e)
    if (!is.null(transform)) d <- transform(d)
    d$pattern <- p
    d
  }))
}
L_env <- env_df(Lest, function(d) within(d, { obs <- obs - r; theo <- theo - r; lo <- lo - r; hi <- hi - r }))
G_env <- env_df(Gest)

plot_env <- function(d, ylab, title, subtitle) {
  d |>
    mutate(pattern = factor(label[pattern], levels = label)) |>
    ggplot(aes(r)) +
    geom_ribbon(aes(ymin = lo, ymax = hi), fill = "#cfd8e3") +
    geom_line(aes(y = theo), linetype = "dashed", colour = "#555555", linewidth = 0.4) +
    geom_line(aes(y = obs), colour = pal_cat[2], linewidth = 0.8) +
    facet_wrap(~pattern, nrow = 1, scales = "free_y") +
    theme(panel.spacing = unit(1.2, "lines")) +
    labs(title = title, subtitle = subtitle, x = "Distance r", y = ylab,
         caption = "Simulated teaching data.")
}
p2 <- plot_env(L_env, "L(r) - r",
               "Robberies and truffles cluster; trees repel each other",
               sprintf("Orange = observed. Grey = 95%% global envelope from %d CSR simulations.\nAbove the band = clustering, below = regularity", nsim))
save_fig(p2, "fig06_pp_L_envelopes", height = 3.8)
p3 <- plot_env(G_env, "G(r)",
               "Nearest-neighbour distances tell the same story",
               "G(r) = share of events whose nearest neighbour is within r.\nAbove the band = clustered, below = regular (trees: no neighbour closer than 0.06)")
save_fig(p3, "fig07_pp_G_envelopes", height = 3.8)

# ---- 4. Kernel intensity ----------------------------------------------------------------
dens <- bind_rows(lapply(pattern_names, function(p) {
  X <- pp[[p]]
  # For patterns without clustering the CV criterion keeps decreasing (it prefers a flat
  # surface) and bw.diggle warns that the optimum is at the edge of the search interval.
  d <- density(X, sigma = suppressWarnings(bw.diggle(X, hmax = 0.25)), dimyx = 100)
  df <- as.data.frame(d)
  df$rel <- df$value / intensity(X)            # relative to the average intensity
  df$pattern <- p
  df
}))
p4 <- dens |>
  mutate(pattern = factor(label[pattern], levels = label)) |>
  ggplot(aes(x, y, fill = rel)) +
  geom_raster() +
  geom_point(data = mutate(raw, pattern = factor(label[pattern], levels = label)),
             aes(x, y), inherit.aes = FALSE, size = 0.25, colour = "#191919", alpha = 0.6) +
  facet_wrap(~pattern, nrow = 1) +
  scale_fill_gradient2(low = pal_div[["low"]], mid = pal_div[["mid"]], high = pal_div[["high"]],
                       midpoint = 0, trans = "log2", breaks = c(0.25, 0.5, 1, 2, 4, 8),
                       labels = c("1/4", "1/2", "1", "2", "4", "8"), name = "Intensity vs.\naverage",
                       oob = scales::squish, limits = c(0.25, 8)) +
  coord_equal(expand = FALSE) +
  theme_map() +
  labs(title = "Where are the hotspots?",
       subtitle = "Kernel intensity relative to each pattern's average (bandwidth by cross-validation, bw.diggle)",
       caption = "Simulated teaching data.")
save_fig(p4, "fig08_pp_kernel_intensity", height = 3.6)
dir.create("outputs/cache", showWarnings = FALSE)
hero_pp <- dens |> filter(pattern == "robberies") |>
  ggplot(aes(x, y, fill = rel)) + geom_raster() +
  geom_point(data = filter(raw, pattern == "robberies"), aes(x, y), inherit.aes = FALSE,
             size = 0.3, colour = "#191919") +
  scale_fill_gradient2(low = pal_div[["low"]], mid = pal_div[["mid"]], high = pal_div[["high"]],
                       midpoint = 0, trans = "log2", limits = c(0.25, 8), oob = scales::squish,
                       breaks = c(0.25, 1, 4), labels = c("1/4", "1", "4")) +
  coord_equal(expand = FALSE) + theme_map() +
  theme(legend.position = "bottom", legend.key.width = unit(1, "cm"), legend.title = element_blank()) +
  labs(title = "Point patterns", subtitle = "Hotspots of a clustered pattern")
saveRDS(hero_pp, "outputs/cache/hero_pp.rds")

# ---- 5. Fitted point-process models --------------------------------------------------------
fit_model <- function(p, structure) {
  X <- pp[[p]]
  if (structure == "compatible with CSR") {
    fit <- ppm(X ~ 1)
    desc <- sprintf("Homogeneous Poisson, intensity = %.0f", intensity(X))
  } else if (structure == "regular (inhibition)") {
    prof <- profilepl(data.frame(r = seq(0.02, 0.12, by = 0.005)), Strauss, X ~ 1)
    fit <- as.ppm(prof)
    pr <- parameters(fit)
    desc <- if (pr$gamma < 0.01) {
      sprintf("Strauss with gamma ~ 0, i.e. a hard core: no two events closer than r = %.3f", pr$r)
    } else sprintf("Strauss, interaction radius r = %.3f, gamma = %.2f", pr$r, pr$gamma)
  } else {
    fit <- kppm(X ~ 1, clusters = "Thomas")
    pr <- parameters(fit)
    desc <- sprintf("Thomas cluster, %.1f parents per unit area, %.1f offspring each, cluster sd = %.3f",
                    pr$kappa, pr$mu, sqrt(pr$scale^2))
  }
  gof <- dclf.test(fit, Lest, nsim = nsim, verbose = FALSE)
  list(fit = fit, row = data.frame(pattern = p, structure = structure, model = desc,
                                   gof_dclf_L_p = gof$p.value))
}
models <- lapply(pattern_names, function(p) fit_model(p, csr$structure[csr$pattern == p]))
names(models) <- pattern_names
save_tab(bind_rows(lapply(models, `[[`, "row")), "pp_fitted_models", digits = 3)

L_fit <- bind_rows(lapply(pattern_names, function(p) {
  e <- envelope(models[[p]]$fit, Lest, nsim = nsim, global = TRUE, verbose = FALSE,
                correction = "isotropic")
  d <- as.data.frame(e)
  if (!"theo" %in% names(d)) d$theo <- d$mmean   # simulated mean under the fitted model
  d <- within(d, { obs <- obs - r; theo <- theo - r; lo <- lo - r; hi <- hi - r })
  d$pattern <- p
  d
}))
p5 <- plot_env(L_fit, "L(r) - r",
               "The fitted models reproduce each pattern",
               "Grey = 95% global envelope simulated from each fitted model (Poisson, Strauss, Thomas).\nObserved curve inside the band = adequate fit")
save_fig(p5, "fig09_pp_model_check", height = 3.8)

message("02_point_patterns.R done")
