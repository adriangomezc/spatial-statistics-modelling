[![en](https://img.shields.io/badge/lang-en-red.svg)](README.md)
![R](https://img.shields.io/badge/R-sf%20%C2%B7%20gstat%20%C2%B7%20spatstat%20%C2%B7%20spdep%20%C2%B7%20mgcv-276DC3?logo=r&logoColor=white)
[![Informe](https://img.shields.io/badge/informe%20completo-HTML-4c1)](https://adriangomezc.github.io/spatial-statistics-modelling/)
![Licencia: MIT](https://img.shields.io/badge/licencia-MIT-lightgrey.svg)

# Estadística espacial con R

Los datos espaciales se presentan de tres formas, y cada una necesita sus propias herramientas. Este proyecto desarrolla un ejemplo de cada una, desde la exploración hasta un modelo ajustado y comprobado:

- **Geoestadística:** mapa de altitud a partir de 100 mediciones dispersas, con kriging universal.
- **Patrones de puntos:** decidir si unos sucesos son aleatorios, regulares o agregados, y ajustar un proceso que los reproduzca.
- **Datos de área:** prevalencia en áreas pequeñas en los 135 municipios de Castellón, con modelos binomiales que incluyen efectos aleatorios espaciales.

![Altitud por kriging, focos de un patrón agregado y efecto aleatorio espacial por municipio](outputs/figures/fig00_overview.png)

*Las figuras y el informe completo están en inglés.*

> **Todos los valores son datos simulados con fines docentes.** Solo los límites municipales de Castellón son reales. El proyecto muestra métodos y comprobación de modelos; no dice nada sobre lugares ni personas reales. Ver [`data/README.md`](data/README.md).

## Resultados principales

| | Qué se hizo | Resultado |
|---|---|---|
| **Geoestadística** | 3 tendencias × 3 familias de covarianza, comparadas por validación cruzada dejando uno fuera | Todos los modelos predicen casi igual (RMSE 40,0–41,3 m). Lo que decide es si los errores estándar son fiables. Elegido: tendencia cuadrática + covarianza esférica, con un 96% de cobertura de los intervalos |
| | Predicción en el punto no muestreado (3, 3) | **1.167 m**, intervalo del 95% de 1.084 a 1.250 m |
| **Patrones de puntos** | Contrastes de aleatoriedad (CSR) y envolventes Monte Carlo globales de L y G | Nidos: aleatorio. Árboles: regular, sin ningún vecino a menos de 0,06. Robos y trufas: agregados |
| | Modelos ajustados, comprobados con envolventes simuladas desde cada ajuste | Procesos de Poisson, de núcleo duro y de Thomas, todos compatibles con los datos (p = 0,17–0,94) |
| **Datos de área** | Gráfico de embudo y suavizado bayesiano empírico binomial | El doble de varianza de la esperada por el muestreo (dispersión 2,1). 3 municipios fuera de los límites del 99,8%, frente a 0,3 esperados |
| | GLM frente a efectos aleatorios no estructurados y de campo aleatorio de Markov (MRF) | Los efectos aleatorios absorben la sobredispersión (AIC de 704 a 623–626). Solo el efecto MRF elimina la autocorrelación espacial de los residuos (I de Moran de 0,075 a 0,029) |

## 1. Geoestadística

![Predicción y error estándar del kriging universal](outputs/figures/fig04_geo_kriging_maps.png)

- **Hace falta una tendencia.** La altitud aumenta de forma sistemática hacia el norte: un plano en las coordenadas explica el 87% de la varianza, y el variograma sin tendencia nunca se estabiliza ([figura](outputs/figures/fig02_geo_variograms.png)).
- **El modelo se elige por validación cruzada, no a ojo.** Todos los candidatos tienen casi el mismo error de predicción, pero dos de los modelos de media constante dan errores estándar demasiado grandes (error estandarizado cuadrático medio de 0,23–0,44, cuando lo ideal es 1). La regla fue: menor error entre los modelos con la incertidumbre bien calibrada ([figura](outputs/figures/fig03_geo_cross_validation.png)).
- **El efecto pepita limita la precisión.** Supone el 46% de la varianza residual: casi la mitad de la variación local no es predecible espacialmente con esta densidad de muestreo.

## 2. Patrones de puntos

![Función L con envolventes globales del 95% bajo aleatoriedad espacial completa](outputs/figures/fig06_pp_L_envelopes.png)

- **Las envolventes globales** (199 simulaciones) contrastan la curva completa de una vez y evitan el problema de comparaciones múltiples de leer bandas puntuales a muchas distancias.
- **Los contrastes no son el final.** A cada patrón se le ajusta un modelo, que se comprueba con envolventes simuladas *desde el modelo ajustado* ([figura](outputs/figures/fig09_pp_model_check.png)). En los dos patrones agregados, el proceso de Thomas estima unos 19–25 focos por unidad de área con 10–15 sucesos cada uno.
- Más figuras: [vista general](outputs/figures/fig05_pp_overview.png), [función G](outputs/figures/fig07_pp_G_envelopes.png), [focos por núcleo](outputs/figures/fig08_pp_kernel_intensity.png).

## 3. Datos de área: prevalencia en áreas pequeñas

![Gráfico de embudo de las proporciones municipales](outputs/figures/fig10_area_funnel.png)

- **¿Señal o ruido?** Con 10–20 niños por municipio, las proporciones brutas van del 6% al 91% en gran parte por azar. El gráfico de embudo y el suavizado bayesiano empírico separan las diferencias reales del ruido del muestreo ([mapas](outputs/figures/fig11_area_prevalence_maps.png)).
- **Un detalle de implementación importante.** `spdep::EBest` supone conteos de Poisson. Con una prevalencia cercana al 50% lleva todos los municipios al mismo valor, así que se implementa una versión binomial.
- **La sobredispersión cambia las conclusiones.** En un GLM binomial simple el índice de envejecimiento parece casi significativo (p = 0,09). Al modelizar la variación extra, ninguna covariable se asocia con la respuesta ([odds ratios](outputs/figures/fig13_area_odds_ratios.png)).
- **¿Hay estructura espacial?** La evidencia es débil (I de Moran ajustada por tamaño = 0,06, p = 0,11). Aun así, solo el efecto espacialmente estructurado deja residuos sin autocorrelación espacial ([mapa del efecto espacial](outputs/figures/fig14_area_spatial_model.png)).

## Estructura del repositorio

```text
├── run_all.R                        # ejecuta todo, en orden (~2 minutos)
├── R/setup.R                        # paquetes, rutas, estilo de gráficos
├── analysis/
│   ├── 01_geostatistics.R           # selección de tendencia y variograma por CV, kriging universal
│   ├── 02_point_patterns.R          # contrastes CSR, envolventes, intensidad, modelos ajustados
│   ├── 03_areal_disease_mapping.R   # embudo, suavizado EB, I de Moran, GLM frente a efectos aleatorios
│   └── 04_overview_figure.R         # figura resumen del README
├── data/                            # datos simulados + diccionario de datos
├── outputs/figures/ · outputs/tables/
├── report/report.qmd                # código Quarto del informe completo
└── docs/index.html                  # informe renderizado (GitHub Pages)
```

## Cómo reproducirlo

Necesita R (≥ 4.1) y los paquetes `sf`, `gstat`, `spatstat`, `spdep`, `mgcv`, `ggplot2`, `dplyr`, `tidyr`, `readr`, `patchwork`, `scales`, `knitr` y `rmarkdown`. [Quarto](https://quarto.org) es opcional y solo hace falta para el informe HTML.

```bash
git clone https://github.com/adriangomezc/spatial-statistics-modelling.git
cd spatial-statistics-modelling
Rscript run_all.R
```

## Autor

**Adrián Gómez Conde**: modelización estadística y análisis de datos aplicado con R.
