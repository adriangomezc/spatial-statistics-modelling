# Data

**All values in this repository are simulated teaching data.** They were generated to
practise spatial methods and do not describe any real place, population or event. Only the
municipal boundaries and names of the province of Castellón (Spain) are real.

| File | Contents | Used in |
|---|---|---|
| `elevation.csv` | 100 locations in a 6 × 6 square: coordinates `x`, `y` and a simulated `elevation` (m) | `analysis/01_geostatistics.R` |
| `point_patterns.csv` | Four simulated point patterns in the unit square (`pattern` = nests, trees, robberies, truffles; coordinates `x`, `y`). The labels are only names for the exercise | `analysis/02_point_patterns.R` |
| `castellon_municipalities.gpkg` | The 135 municipalities of Castellón (real boundaries, WGS84) with simulated attributes | `analysis/03_areal_disease_mapping.R` |

Columns of `castellon_municipalities.gpkg`:

| Column | Meaning |
|---|---|
| `code`, `municipality` | Municipal code and name (real) |
| `participants` | Children tested in the municipality (simulated, 10-20) |
| `cases` | Children with the outcome of interest, e.g. an elevated blood marker (simulated) |
| `income`, `ageing`, `unemployment` | Socioeconomic indices scaled 0-1 (simulated) |

Because the outcome is simulated, the analysis in `03_areal_disease_mapping.R` demonstrates
the workflow (noise vs signal, spatial autocorrelation, random-effect models) and does not
say anything about the health of children in Castellón.
