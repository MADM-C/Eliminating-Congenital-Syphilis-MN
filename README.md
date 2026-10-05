# Minnesota congenital syphilis model

This is the authoritative code repository for the Minnesota congenital syphilis
manuscript. It contains the model, analysis settings, fitted parameters, public
aggregate inputs, and code to generate the figures and supporting results.
The analysis uses 2,000 simulations, historical years 2018–2025, and projections
for 2026–2030.

Numerical values in the manuscript are rounded where appropriate for ease of
reporting and simpler presentation. The code and CSV tables retain the underlying
values used or produced by the analysis. Reporting conventions are documented
[below](#manuscript-reporting-notes).

## Run the analysis

The verified runtime is R 4.3.1. The simulation uses base R; figures use
`ggplot2`, `ggrepel`, and `viridisLite`. Package versions are in `renv.lock`.
To install the locked dependencies, run from this project folder:

```r
install.packages("renv", repos = "https://cloud.r-project.org")
renv::restore(prompt = FALSE)
```

The entry point uses the restored project library when present, or your regular
R library when the plotting packages are already installed. See the
[renv restore](https://rstudio.github.io/renv/reference/restore.html) documentation.

Run the full analysis:

```sh
Rscript run_all.R
```

This runs the figure scenarios, searches elimination thresholds, writes figures
and tables, and builds `results/manuscript_results.html`. A full run takes several
minutes; the console reports progress.

For a run without the threshold search, use `Rscript run_all.R --skip-thresholds`.
After a completed run, use `Rscript run_all.R --figures-only` to regenerate figures
and the report from the local simulation cache.

## Files and folders

| Location | Purpose |
|---|---|
| `run_all.R` | Run the analysis |
| `analysis_settings.R` | Years, simulation counts, seeds, scenarios, and national trend convention |
| `analysis_code/` | All model functions and scripts that run the analysis |
| `data/` | Fitted distributions and public aggregate inputs |
| `results/` | Generated figures, tables, HTML report, and check summary |

The four numbered scripts in `analysis_code/` run scenarios, find elimination
thresholds, create figures, and write the report. The other scripts load inputs,
project maternal syphilis, simulate CS, summarize results, and check model
consistency and data safety.

Adjust settings in `analysis_settings.R`. Cached draws are checked against the
simulation settings and inputs before reuse. The national trend setting is
separate from simulation settings.

## Data inputs

| File in `data/` | Contents and source |
|---|---|
| `fitted_parameters.csv` | Beta shapes for pregnancy, adequate treatment, treated-CS risk, and timely testing from Minnesota fitted posteriors; Dirichlet shapes for incomplete-treatment outcomes from California fitted distributions. |
| `diagnosis_timing.csv` | Two fitted California diagnosis-timing densities, each with 512 grid points from pregnancy day 0 to 300 and sampling weights. These are density grids, not observed records. |
| `minnesota_surveillance.csv` | Annual early, UDLS, and CS totals for 2018–2025: CDC AtlasPlus aggregates through 2023 and Minnesota surveillance totals for 2024–2025. |
| `population_denominators.csv` | Female ages 15–44 denominators: ACS five-year B01001 estimates for 2018–2023, Census Vintage 2025 estimates for 2024–2025, and Minnesota projected growth for 2026–2030 anchored to Census 2025. |
| `national_syphilis_trends.csv` | Public 2018 and 2023 state totals and populations for females ages 15–44 from CDC AtlasPlus, retrieved September 18, 2026. Six nonoverlapping age bands are summed; CDC suppression flags are honored. |

Case counts are annual aggregates; rates are per 100,000 females ages 15–44.
UDLS means CDC's unknown duration or late syphilis grouping. Early syphilis
combines primary/secondary and early non-primary/non-secondary syphilis.

Beta rows use `yes` as the event shape and `no` as the complementary shape.
Dirichlet categories are `no_signs`, `signs`, and `stillbirth`. R normalizes the
diagnosis-timing weights during sampling, so they need not sum to one. The model
loads fitted distributions directly; fitting records are not needed.

Public source portals: [CDC AtlasPlus](https://www.cdc.gov/nchhstp/about/atlasplus.html),
[ACS data](https://www.census.gov/programs-surveys/acs/data.html),
[Census population estimates](https://www.census.gov/programs-surveys/popest.html),
and [Minnesota population projections](https://mn.gov/admin/demography/data-by-topic/population-data/our-projections/).

## How the model works

1. Use observed maternal early and unknown-duration/late (UDLS) case counts
   through 2025.
2. Apply a constant annual rate change during 2026–2030, multiply by projected
   female populations, and round maternal case counts to integers.
3. For each simulation, randomly draw uncertain pregnancy, treatment, testing,
   and outcome probabilities from their fitted distributions. Hold that
   simulation's probabilities fixed across years.
4. In each year, randomly draw event counts using those probabilities: pregnancies,
   adequate treatment, timely testing, and CS outcomes. Binomial and multinomial
   draws represent variation in the realized counts. All births after inadequate
   treatment count as CS, including births without signs and stillbirths.
5. Use fitted diagnosis timing and uniform calendar diagnosis dates to carry
   eligible births into the next year, assuming delivery at pregnancy day 300.
   Births after untimely diagnoses in inadequately treated pregnancies remain
   in the current year.
6. Summarize total and stage-specific CS counts with medians, empirical 95%
   intervals, and probabilities of zero or at most two cases.

There are two layers of randomness:

1. **Parameter uncertainty:** each simulation receives its own sampled set of
   probabilities. Beta distributions describe pregnancy, adequate treatment,
   treated-CS risk, and timely testing; Dirichlet distributions describe the
   outcome probabilities after inadequate treatment. These sampled probabilities
   remain fixed for that simulation across all years.
2. **Random outcome variation:** conditional on those probabilities, the model
   draws event counts separately for each year and stage. Diagnosis timing and
   calendar dates are also sampled. Even with identical probabilities, two
   simulations can produce different numbers of CS cases.

For example, if a simulation draws a pregnancy probability of 15%, then 100
maternal syphilis cases produce a random number of pregnancies with an expected
count of 15. The count can differ from 15. Maternal syphilis case counts themselves
are fixed by the surveillance inputs and the chosen rate scenario.

Seeds make these random draws reproducible. The code resets the same parameter
seed before drawing the corresponding parameter for early syphilis and UDLS.
Because pregnancy and treated-CS risk have identical fitted distributions for
both stages, they also have identical sampled probabilities within a simulation.
For example, a sampled pregnancy probability of 15% is used for both stages in
that simulation. This is the dependence between stage draws: those shared
parameters do not vary independently between stages.

Other stage-specific distributions, such as adequate treatment, differ, so
reusing their seed does not make their sampled probabilities equal. Event counts
for the two stages still receive separate random draws. Per-simulation/year seeds
control these outcome draws. Corresponding simulations also reuse parameter
draws across scenario comparisons, with the fixed treatment and risk assumptions
described below applied where relevant.

Historical treatment uses fitted posteriors. Improved treatment fixes adequate
UDLS treatment at 95% in projection years; early treatment follows its posterior.
Historical years use fitted treatment in both scenarios. The sensitivity analysis
fixes CS risk after adequate treatment at 3.5%.

Elimination requires P(CS = 0) > 50% in 2030. The relaxed target requires
P(CS ≤ 2) > 50%. The threshold search starts at zero and evaluates successive
integer annual declines, with a default range of 0%–60%.

## Manuscript reporting notes

The manuscript rounds rates, percentage changes, parameter summaries, and
scenario labels for ease of reporting. The following conventions explain the
relationship between those descriptions and the computed results:

- The historical-treatment scenario labeled a 40% decline uses 39%; its
  improved-treatment counterpart uses exactly 40%. Figure 2 averages the
  underlying rates before rounding its shared annotation for each bar pair.
- The 2025 baseline rates are 17.90 and 20.71 per 100,000, rounded to 18 and 21.
  Some results-section sentences call these 2024 rates; the 2024 inputs give
  approximately 20.9 and 27.8.
- Improved treatment fixes UDLS treatment at 95%; early treatment follows its
  fitted posterior centered near 95%.
- The relaxed target means two **or fewer** cases, rather than exactly two.
- Under the fixed 3.5% risk sensitivity, the improved-treatment zero-case
  threshold is 36%, compared with 35% in the manuscript. At 35%, P(CS = 0) is
  49.4% and the median is one; at 36%, it is 51.85% and the median is zero.
- The parameter table uses analytic posterior quantiles; manuscript summaries
  use rounded posterior-draw medians and intervals.

| Treated-pregnancy CS risk | Treatment | Zero cases | At most two cases |
|---|---|---:|---:|
| Fitted posterior | Historical | 55% | 39% |
| Fitted posterior | UDLS treatment at 95% | 40% | 20% |
| Fixed at 3.5% | Historical | 54% | 38% |
| Fixed at 3.5% | UDLS treatment at 95% | 36% | 14% |

Rounded posterior summaries are pregnancy 14% (95% interval 13%–16%), adequate
early treatment 95% (90%–98%), adequate UDLS treatment 39% (33%–45%), and CS after
adequate treatment 7% (2%–16%); the analytic median of the last is 6.56%.
Seven of eight observed annual CS counts fall inside the model's 95% intervals.
The exception is 2019: 21 observed cases versus an interval of 5–18. Under
historical treatment, UDLS accounts for a median of about 87% of CS cases in
the flat-rate scenario, among simulations with CS.

## National rate changes, 2018–2023

State rates use public counts and populations for females ages 15–44, summed
across six nonoverlapping age bands. Each state's percentage change is
100 × (2023 rate / 2018 rate − 1), using unrounded rates. States receive equal
weight; DC is excluded. Overall combines early and UDLS before calculating
changes. Quartiles use inclusive linear interpolation (R type 7).

| Category and convention | States | Median increase | 25th–75th percentile |
|---|---:|---:|---:|
| Overall acquired syphilis | 50 | 249.24% | 170.40%–371.65% |
| Early syphilis | 50 | 170.43% | 111.99%–323.50% |
| UDLS, artificial zero-baseline assignment | 50 | 385.38% | 252.34%–669.61% |
| UDLS, excluding undefined changes | 48 | 368.75% | 250.39%–639.63% |

Vermont and Wyoming have zero 2018 UDLS rates and positive 2023 rates, so their
percentage changes are undefined. The primary summary assigns each an artificial
100,000%, above every observed increase. This is a ranking convention, not an
observed or estimated percentage; source counts and rates remain as reported.
Any assignment above the largest observed increase gives the same median and
quartiles. The middle UDLS changes are 382.376785620032% (West Virginia) and
388.391791048102% (Pennsylvania).

The overall median rounds to approximately 250%. The 50-state UDLS median rounds
to approximately 390%; the comparison excluding zero baselines rounds to 370%,
as reported in the manuscript. Pooling state counts and populations instead gives
increases of 188.96% overall, 133.09% early, and 250.28% UDLS, a different statistic.

## Public surveillance context

CDC's provisional 2024 report gives national total-syphilis rates of 40.4 in 2020
and 55.9 in 2024 per 100,000 population, and CS rates of 60.0 and 109.6 per 100,000
live births. These support the rounded manuscript figures of 40 to 56 and 60 to
110. CDC's total-syphilis category includes CS and has a different population
scope from the female 15–44 analysis. [CDC source](https://www.cdc.gov/sti-statistics/annual/).

Minnesota reported 30 CS cases in 2025.
[MDH source](https://www.health.state.mn.us/diseases/stds/stats/2025/index.html).
The preliminary MDH dashboard checked on October 5, 2026 lists 14 CS diagnoses
for 2021, while the analysis input contains 15. The reason for this one-case
difference has not been established; both counts fall inside the 2021 model
interval of 8–24. Inputs use the fixed counts recorded in the CSV.
[MDH dashboard](https://www.health.state.mn.us/diseases/stds/stats/index.html).

## Checks and data handling

The workflow checks nonnegative integer cases, stage totals, consistent historical
simulations, and explicit labeling of artificial national values. The summary is
in `results/checks.txt`.

`analysis_code/check_repository.R` audits shareable files for credentials, private
paths, identifying data columns, and unexpected data files. Inputs contain fitted
distributions and public aggregates; individual records and confidential fitting
data are excluded. Diagnosis timing is a fitted density grid. Raw downloads,
source workbooks, workspace histories, and simulation caches are excluded from
Git. The installed analysis runs without
internet access or API credentials.

## Attribution and license

The model was developed by the Midwest Analytics and Disease Modeling Center
([MADMC](https://www.sph.umn.edu/research/centers/midwest-analytics-and-disease-modeling/))
and collaborators. The code is distributed under the [MIT license](LICENSE).
