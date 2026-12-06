[![es](https://img.shields.io/badge/lang-es-yellow.svg)](README.es.md)
![R](https://img.shields.io/badge/R-sf%20%C2%B7%20gstat%20%C2%B7%20spatstat%20%C2%B7%20spdep%20%C2%B7%20mgcv-276DC3?logo=r&logoColor=white)
[![Report](https://img.shields.io/badge/full%20report-HTML-4c1)](https://adriangomezc.github.io/spatial-statistics-modelling/)
![License: MIT](https://img.shields.io/badge/license-MIT-lightgrey.svg)

# Spatial statistics in R

Spatial data come in three forms, and each needs its own tools. This project works through one example of each, from exploration to a fitted model that has been checked:

- **Geostatistics:** mapping elevation from 100 scattered measurements with universal kriging.
- **Point patterns:** deciding whether events are random, regular or clustered, and fitting a process that reproduces them.
- **Areal data:** small-area prevalence across the 135 municipalities of Castellón, with binomial models that include spatial random effects.

![Kriged elevation, kernel hotspots of a clustered pattern and a municipal spatial random effect](outputs/figures/fig00_overview.png)

> **All values are simulated teaching data.** Only the municipal boundaries of Castellón (Spain) are real. The project demonstrates methods and model checking; it makes no claim about real places or people. See [`data/README.md`](data/README.md).

## Key results

| | What was done | Result |
|---|---|---|
| **Geostatistics** | 3 trends × 3 covariance families, compared by leave-one-out cross-validation | All models predict about equally well (RMSE 40.0–41.3 m). The decisive criterion is whether the standard errors are honest. Selected: quadratic trend + spherical covariance, 96% interval coverage |
| | Prediction at the unsampled point (3, 3) | **1,167 m**, 95% interval 1,084–1,250 m |
| **Point patterns** | CSR tests and global Monte Carlo envelopes of L and G | Nests: random. Trees: regular, with no neighbour closer than 0.06. Robberies and truffles: clustered |
| | Fitted models, checked with envelopes simulated from each fit | Poisson, hard-core and Thomas cluster processes, all consistent with the data (p = 0.17–0.94) |
| **Areal data** | Funnel plot and binomial empirical Bayes smoothing | Twice the variance expected from sampling alone (dispersion 2.1). 3 municipalities outside the 99.8% limits, against 0.3 expected |
| | GLM vs unstructured vs Markov random field (MRF) random effects | Random effects absorb the overdispersion (AIC 704 → 623–626). Only the MRF effect removes the residual spatial autocorrelation (Moran's I 0.075 → 0.029) |

## 1. Geostatistics

![Universal kriging prediction and standard error](outputs/figures/fig04_geo_kriging_maps.png)

- **A trend is needed.** Elevation rises steadily towards the north: a plane in the coordinates explains 87% of the variance, and the raw variogram never levels off ([figure](outputs/figures/fig02_geo_variograms.png)).
- **The model was chosen by cross-validation, not by eye.** All candidate models have almost the same prediction error, but two of the constant-mean models give standard errors that are far too large (mean squared standardised error 0.23–0.44, where 1 is ideal). The rule was therefore: lowest error among models with calibrated uncertainty ([figure](outputs/figures/fig03_geo_cross_validation.png)).
- **The nugget limits precision.** It is 46% of the residual variance: almost half of the local variation is not spatially predictable at this sampling density.

## 2. Point patterns

![L function with 95% global envelopes under complete spatial randomness](outputs/figures/fig06_pp_L_envelopes.png)

- **Global envelopes** (199 simulations) test the whole curve at once, avoiding the multiple-testing problem of reading pointwise bands at many distances.
- **Tests are not the end of it.** A model is fitted to each pattern and checked with envelopes simulated *from the fitted model* ([figure](outputs/figures/fig09_pp_model_check.png)). For the two clustered patterns, the Thomas process estimates about 19–25 clusters per unit area with 10–15 events each.
- Further figures: [overview](outputs/figures/fig05_pp_overview.png), [G function](outputs/figures/fig07_pp_G_envelopes.png), [kernel hotspots](outputs/figures/fig08_pp_kernel_intensity.png).

## 3. Areal data: small-area prevalence

![Funnel plot of municipal proportions](outputs/figures/fig10_area_funnel.png)

- **Signal or noise?** With 10–20 children per municipality, raw proportions range from 6% to 91% largely by chance. The funnel plot and empirical Bayes smoothing separate real differences from sampling noise ([maps](outputs/figures/fig11_area_prevalence_maps.png)).
- **An implementation detail that matters.** `spdep::EBest` assumes Poisson counts. With a prevalence near 50% it shrinks every municipality to the same value, so a binomial version is implemented instead.
- **Overdispersion changes the conclusions.** In a plain binomial GLM the ageing index looks borderline (p = 0.09). Once the extra variation is modelled, no covariate is associated with the outcome ([odds ratios](outputs/figures/fig13_area_odds_ratios.png)).
- **Is there spatial structure?** The evidence is weak (rate-adjusted Moran's I = 0.06, p = 0.11). A spatially structured effect is still the only model that leaves residuals without spatial autocorrelation ([spatial effect map](outputs/figures/fig14_area_spatial_model.png)).

## Repository structure

```text
├── run_all.R                        # runs everything, in order (~2 minutes)
├── R/setup.R                        # packages, paths, plot theme
├── analysis/
│   ├── 01_geostatistics.R           # trend + variogram selection by CV, universal kriging
│   ├── 02_point_patterns.R          # CSR tests, envelopes, kernel intensity, fitted models
│   ├── 03_areal_disease_mapping.R   # funnel plot, EB smoothing, Moran's I, GLM vs random effects
│   └── 04_overview_figure.R         # README overview figure
├── data/                            # simulated datasets + data dictionary
├── outputs/figures/ · outputs/tables/
├── report/report.qmd                # Quarto source of the full report
└── docs/index.html                  # rendered report (GitHub Pages)
```

## How to reproduce

Requires R (≥ 4.1) and the packages `sf`, `gstat`, `spatstat`, `spdep`, `mgcv`, `ggplot2`, `dplyr`, `tidyr`, `readr`, `patchwork`, `scales`, `knitr` and `rmarkdown`. [Quarto](https://quarto.org) is optional and only needed for the HTML report.

```bash
git clone https://github.com/adriangomezc/spatial-statistics-modelling.git
cd spatial-statistics-modelling
Rscript run_all.R
```

## Author

**Adrián Gómez Conde**: statistical modelling and applied data analysis in R.
