# =============================================================================
# 03 - Areal data: small-area prevalence across the 135 municipalities of
#      Castellón (simulated outcome on real municipal boundaries)
#
# Each municipality has a number of tested children (10-20) and a number of
# "cases". With such small samples the raw proportions are noisy, so the
# analysis (1) separates noise from signal with a funnel plot and empirical
# Bayes smoothing, (2) tests spatial autocorrelation with a rate-adjusted
# Moran's I, and (3) compares binomial regressions without and with
# unstructured and spatially structured (Markov random field) random effects.
# =============================================================================

source("R/setup.R")
suppressPackageStartupMessages({ library(spdep); library(mgcv) })

muni <- st_read("data/castellon_municipalities.gpkg", quiet = TRUE) |>
  st_make_valid() |>
  st_transform(25830) |>                                 # ETRS89 / UTM 30N, metres
  mutate(id = factor(code), prop = cases / participants)

# ---- 1. Summary -----------------------------------------------------------------
summ <- muni |> st_drop_geometry() |>
  summarise(municipalities = n(), children = sum(participants), cases = sum(cases),
            overall_prevalence_pct = 100 * sum(cases) / sum(participants),
            min_children = min(participants), max_children = max(participants))
save_tab(summ, "areal_summary", digits = 2)
p_bar <- sum(muni$cases) / sum(muni$participants)

# ---- 2. Noise vs signal: funnel plot and empirical Bayes smoothing -------------------
n_seq <- seq(min(muni$participants), max(muni$participants), by = 0.25)
limits <- data.frame(n = n_seq,
                     lo95 = qbinom(0.025, round(n_seq), p_bar) / round(n_seq),
                     hi95 = qbinom(0.975, round(n_seq), p_bar) / round(n_seq),
                     lo998 = qbinom(0.001, round(n_seq), p_bar) / round(n_seq),
                     hi998 = qbinom(0.999, round(n_seq), p_bar) / round(n_seq))
outside <- muni |> st_drop_geometry() |>
  mutate(lo = qbinom(0.001, participants, p_bar) / participants,
         hi = qbinom(0.999, participants, p_bar) / participants) |>
  summarise(n_outside_998 = sum(prop < lo | prop > hi),
            expected_outside_998 = n() * 0.002)
glm0 <- glm(cbind(cases, participants - cases) ~ 1, family = binomial, data = muni)
dispersion0 <- sum(residuals(glm0, type = "pearson")^2) / df.residual(glm0)
save_tab(cbind(outside, dispersion_null_model = dispersion0), "areal_funnel_outliers", digits = 2)

p_funnel <- ggplot(st_drop_geometry(muni), aes(participants, prop)) +
  geom_step(data = limits, aes(n, lo998), colour = "#9a9a9a", linetype = "dashed") +
  geom_step(data = limits, aes(n, hi998), colour = "#9a9a9a", linetype = "dashed") +
  geom_step(data = limits, aes(n, lo95), colour = "#9a9a9a") +
  geom_step(data = limits, aes(n, hi95), colour = "#9a9a9a") +
  geom_hline(yintercept = p_bar, colour = "#191919", linewidth = 0.4) +
  geom_jitter(width = 0.15, height = 0, size = 1.8, alpha = 0.7, colour = pal_cat[1]) +
  scale_y_continuous(labels = label_percent()) +
  labs(title = "More variation than chance alone would produce",
       subtitle = sprintf("Funnel plot: 95%% (solid) and 99.8%% (dashed) binomial limits around the overall %.1f%%.\n%d municipalities fall outside the 99.8%% limits (about %.1f expected); dispersion ratio = %.2f",
                          100 * p_bar, outside$n_outside_998, outside$expected_outside_998, dispersion0),
       x = "Children tested in the municipality", y = "Proportion of cases", caption = data_caption)
save_fig(p_funnel, "fig10_area_funnel", height = 5)

# Empirical Bayes smoothing for proportions (beta-binomial, method of moments).
# spdep::EBest assumes Poisson counts (variance p/n); with a prevalence near 50%
# that overstates the sampling noise and shrinks every municipality to the mean,
# so the binomial version is computed directly.
n_i <- muni$participants; r_i <- muni$prop
s2  <- sum(n_i * (r_i - p_bar)^2) / sum(n_i)
tau2 <- max(s2 - p_bar * (1 - p_bar) / mean(n_i), 0)          # between-municipality variance
w_i <- tau2 / (tau2 + p_bar * (1 - p_bar) / n_i)               # weight on the municipality's own data
muni$prop_eb <- w_i * r_i + (1 - w_i) * p_bar
save_tab(data.frame(between_variance = tau2, between_sd_pct = 100 * sqrt(tau2),
                    mean_weight_own_data = mean(w_i), min_weight = min(w_i), max_weight = max(w_i)),
         "areal_eb_shrinkage", digits = 3)
map_df <- bind_rows(
  muni |> transmute(panel = "Raw proportion", value = prop),
  muni |> transmute(panel = "Empirical Bayes smoothed", value = prop_eb)) |>
  mutate(panel = factor(panel, levels = c("Raw proportion", "Empirical Bayes smoothed")))
p_maps <- ggplot(map_df) +
  geom_sf(aes(fill = value), colour = "white", linewidth = 0.1) +
  facet_wrap(~panel) +
  scale_fill_gradientn(colours = pal_seq, labels = label_percent(), name = "Prevalence",
                       limits = range(map_df$value)) +
  theme_map() +
  labs(title = "Smoothing pulls small, extreme municipalities towards the average",
       subtitle = "Same colour scale in both maps", caption = data_caption)
save_fig(p_maps, "fig11_area_prevalence_maps", height = 5.5)

# ---- 3. Neighbours and spatial autocorrelation ---------------------------------------
nb <- poly2nb(muni, queen = TRUE)
lw <- nb2listw(nb, style = "W")
moran_raw <- moran.test(muni$prop, lw)
# Rate-adjusted version: Moran's I of the Pearson residuals of the intercept-only
# binomial model, which standardises each proportion by its own sampling error.
moran_adj <- moran.mc(residuals(glm0, type = "pearson"), lw, nsim = 999)

cent <- st_coordinates(st_point_on_surface(st_geometry(muni)))
edges <- bind_rows(lapply(seq_along(nb), function(i) {
  j <- nb[[i]][nb[[i]] > i]
  if (length(j) == 0) return(NULL)
  data.frame(x = unname(cent[i, 1]), y = unname(cent[i, 2]),
             xend = unname(cent[j, 1]), yend = unname(cent[j, 2]))
}))
p_nb <- ggplot() +
  geom_sf(data = muni, fill = "#f4f4f4", colour = "#bbbbbb", linewidth = 0.15) +
  geom_segment(data = edges, aes(x, y, xend = xend, yend = yend), colour = pal_cat[1], linewidth = 0.3) +
  geom_point(data = as.data.frame(cent), aes(X, Y), size = 0.6, colour = "#191919") +
  theme_map() +
  labs(title = "Who is whose neighbour",
       subtitle = sprintf("Queen contiguity: municipalities sharing a border or a corner.\n%d to %d neighbours per municipality, mean %.1f",
                          min(card(nb)), max(card(nb)), mean(card(nb))),
       caption = data_caption)
save_fig(p_nb, "fig12_area_neighbours", width = 7, height = 7)

# ---- 4. Models --------------------------------------------------------------------------
# Covariates are 0-1 indices; odds ratios are reported per +0.1 of each index.
nb_mrf <- lapply(nb, as.integer); names(nb_mrf) <- levels(muni$id)
dat <- st_drop_geometry(muni) |> mutate(fail = participants - cases)
form <- cbind(cases, fail) ~ income + ageing + unemployment

models <- list(
  "Binomial GLM"                    = glm(form, family = binomial, data = dat),
  "Quasi-binomial GLM"              = glm(form, family = quasibinomial, data = dat),
  "Binomial + unstructured effect"  = gam(update(form, . ~ . + s(id, bs = "re")),
                                         family = binomial, data = dat, method = "REML"),
  "Binomial + spatial effect (MRF)" = gam(update(form, . ~ . + s(id, bs = "mrf", xt = list(nb = nb_mrf))),
                                         family = binomial, data = dat, method = "REML")
)

or_tab <- bind_rows(lapply(names(models), function(m) {
  fit <- models[[m]]
  if (inherits(fit, "gam")) {
    est <- coef(fit)[c("income", "ageing", "unemployment")]
    se  <- sqrt(diag(vcov(fit)))[c("income", "ageing", "unemployment")]
  } else {
    cs <- summary(fit)$coefficients[c("income", "ageing", "unemployment"), ]
    est <- cs[, 1]; se <- cs[, 2]
  }
  data.frame(model = m, term = names(est),
             odds_ratio_per_0.1 = exp(0.1 * est),
             lower95 = exp(0.1 * (est - 1.96 * se)), upper95 = exp(0.1 * (est + 1.96 * se)),
             p_value = 2 * pnorm(-abs(est / se)))
}))
save_tab(or_tab, "areal_odds_ratios", digits = 3)

resid_moran <- function(fit) {
  r <- residuals(fit, type = "deviance")
  moran.mc(r, lw, nsim = 999)
}
cmp <- bind_rows(lapply(names(models), function(m) {
  fit <- models[[m]]
  rm <- resid_moran(fit)
  data.frame(
    model = m,
    AIC = if (m == "Quasi-binomial GLM") NA_real_ else AIC(fit),
    effective_df = if (inherits(fit, "gam")) sum(fit$edf) else length(coef(fit)),
    random_effect_edf = if (inherits(fit, "gam")) sum(fit$edf[grepl("^s\\(id", names(fit$edf))]) else NA_real_,
    dispersion = if (m == "Quasi-binomial GLM") summary(fit)$dispersion else
      sum(residuals(fit, type = "pearson")^2) / (nrow(dat) - sum(if (inherits(fit, "gam")) fit$edf else length(coef(fit)))),
    residual_moran_I = unname(rm$statistic), residual_moran_p = rm$p.value)
}))
save_tab(cmp, "areal_model_comparison", digits = 3)

save_tab(data.frame(test = c("Moran's I, raw proportions (analytical test)",
                             "Moran's I, standardised binomial residuals (999 permutations)"),
                    statistic = c(unname(moran_raw$estimate[1]), unname(moran_adj$statistic)),
                    p_value = c(moran_raw$p.value, moran_adj$p.value)),
         "areal_moran_tests", digits = 3)

# ---- 5. Odds ratio figure ------------------------------------------------------------------
term_lab <- c(income = "Income index", ageing = "Ageing index", unemployment = "Unemployment index")
model_cols <- setNames(c("#9a9a9a", pal_cat[c(2, 3, 1)]), names(models))
p_or <- or_tab |>
  mutate(term = factor(term_lab[term], levels = rev(term_lab)),
         model = factor(model, levels = names(models))) |>
  ggplot(aes(odds_ratio_per_0.1, term, colour = model)) +
  geom_vline(xintercept = 1, colour = "#555555", linetype = "dashed") +
  geom_pointrange(aes(xmin = lower95, xmax = upper95), position = position_dodge(width = 0.6),
                  size = 0.35, linewidth = 0.7) +
  scale_colour_manual(values = model_cols, name = NULL) +
  scale_x_log10() +
  guides(colour = guide_legend(nrow = 2)) +
  labs(title = "Accounting for extra variation widens the intervals",
       subtitle = "Odds ratio per +0.1 of each index, 95% confidence intervals (log scale)",
       x = "Odds ratio", y = NULL, caption = data_caption)
save_fig(p_or, "fig13_area_odds_ratios", height = 4.8)

# ---- 6. Maps of the spatial model -------------------------------------------------------------
best_spatial <- models[["Binomial + spatial effect (MRF)"]]
muni$fitted <- fitted(best_spatial)
muni$spatial_effect <- predict(best_spatial, type = "terms")[, "s(id)"]
lim <- max(abs(muni$spatial_effect))
s1 <- ggplot(muni) +
  geom_sf(aes(fill = fitted), colour = "white", linewidth = 0.1) +
  scale_fill_gradientn(colours = pal_seq, labels = label_percent(), name = "Prevalence",
                       limits = range(map_df$value)) +
  theme_map() + labs(title = "Fitted prevalence")
s2 <- ggplot(muni) +
  geom_sf(aes(fill = spatial_effect), colour = "white", linewidth = 0.1) +
  scale_fill_gradient2(low = pal_div[["low"]], mid = pal_div[["mid"]], high = pal_div[["high"]],
                       midpoint = 0, limits = c(-lim, lim), name = "Log-odds") +
  theme_map() + labs(title = "Spatial random effect")
p_sp <- (s1 | s2) + plot_annotation(
  title = "Binomial model with a Markov random field (ICAR-type) spatial effect",
  subtitle = "Left: smoothed prevalence after covariates and the spatial effect. Right: the spatial effect itself",
  caption = data_caption, theme = theme_project())
save_fig(p_sp, "fig14_area_spatial_model", height = 5.5)
dir.create("outputs/cache", showWarnings = FALSE)
saveRDS(s2 + labs(title = "Areal data", subtitle = "Spatial random effect") +
          theme(legend.position = "bottom", legend.key.width = unit(1, "cm"), legend.title = element_blank()),
        "outputs/cache/hero_area.rds")

message("03_areal_disease_mapping.R done")
