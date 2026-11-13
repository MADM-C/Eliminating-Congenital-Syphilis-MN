# Minnesota congenital syphilis model

This is the code repository for the Minnesota congenital syphilis
manuscript. It contains the model, analysis settings, fitted parameters, public
aggregate inputs, and code to generate the figures and supporting results.
The analysis uses 2,000 simulations, historical years 2018–2025, and projections
for 2026–2030.

Numerical values in the manuscript are rounded where appropriate for ease of
reporting and simpler presentation. This README uses whole numbers where
appropriate and one decimal place where needed. The code and CSV tables retain
the underlying values used or produced by the analysis. Reporting conventions
are documented [below](#manuscript-reporting-notes).

## Run the analysis

We used R 4.3.1 for this analysis. See [`run_all.R`](run_all.R).

## Files and folders

| Location | Purpose |
|---|---|
| `run_all.R` | Run the analysis |
| `analysis_settings.R` | Years, simulation counts, seeds, scenarios, and national trend convention |
| `renv.lock` | Package versions, including `ggplot2`, `ggrepel`, and `viridisLite` for figures |
| `analysis_code/` | All model functions and scripts that run the analysis |
| `data/` | Fitted distributions and public aggregate inputs |
| `results/` | Generated figures, tables, and HTML report |

The four numbered scripts in `analysis_code/` run scenarios, find elimination
thresholds, create figures, and write the report. The other scripts load inputs,
project maternal syphilis, simulate CS, and summarize results.

Adjust settings in `analysis_settings.R`. Cached draws are checked against the
simulation settings and inputs before reuse. The national trend setting is
separate from simulation settings.

## Data inputs

| File in `data/` | Contents and source |
|---|---|
| `fitted_parameters.csv` | Parameters of fitted beta distributions for pregnancy, adequate treatment, treated-CS risk, and timely testing from Minnesota; parameters of fitted Dirichlet distributions for incomplete-treatment outcomes from California. |
| `diagnosis_timing.csv` | Two fitted California diagnosis-timing densities, each with 512 grid points from pregnancy day 0 to 300 and sampling weights. These are density grids, not observed records. |
| `minnesota_surveillance.csv` | Annual totals for early syphilis, late latent/unknown duration syphilis, and CS for 2018–2025: CDC AtlasPlus aggregates through 2023 and Minnesota surveillance totals for 2024–2025. |
| `population_denominators.csv` | Minnesota population estimates for females ages 15–44: ACS five-year estimates for 2018–2023, Census Bureau Vintage 2025 estimates for 2024–2025, and adjusted state projections for 2026–2030. |
| `national_syphilis_trends.csv` | Public 2018 and 2023 state totals and populations for females ages 15–44 from CDC AtlasPlus, retrieved September 18, 2026. Six nonoverlapping age bands are summed; CDC suppression flags are honored. |

Case counts are annual aggregates; rates are per 100,000 females ages 15–44.
Late latent/unknown duration syphilis corresponds to CDC's unknown duration or
late syphilis category. Early syphilis combines primary/secondary and early
non-primary/non-secondary syphilis.

We used American Community Survey (ACS) five-year estimates (table B01001,
Sex by Age) for 2018–2023 and U.S. Census Bureau Vintage 2025 population
estimates for 2024 and 2025.

For 2026–2030, we applied the Minnesota State Demographic Center's projected
growth to the Census Bureau's 2025 estimate of 1,139,427 Minnesota females ages
15–44. For each year, we multiplied that baseline by the ratio of the state's
projection for that year to its projection for 2025, then rounded to the nearest
whole person.

In `fitted_parameters.csv`, beta distributions use `yes` and `no` as the event
and complementary shape parameters. Dirichlet distributions use the categories
`no_signs`, `signs`, and `stillbirth`. R normalizes the diagnosis-timing weights
during sampling, so they need not sum to one. The model loads fitted
distributions directly; fitting records are not needed.

Public source portals: [CDC AtlasPlus](https://www.cdc.gov/nchhstp/about/atlasplus.html),
[ACS data](https://www.census.gov/programs-surveys/acs/data.html),
[Census Bureau Vintage 2025 population estimates](https://www.census.gov/data/tables/time-series/demo/popest/2020s-state-detail.html),
and [Minnesota population projections](https://mn.gov/admin/demography/data-by-topic/population-data/our-projections/).

## How the model works

1. Use observed maternal case counts for early and late latent/unknown duration
   syphilis through 2025.
2. Apply a constant annual rate change during 2026–2030, multiply by projected
   female populations, and round maternal case counts to integers.
3. For each simulation, randomly draw uncertain pregnancy, treatment, testing,
   and outcome probabilities from fitted beta and Dirichlet distributions.
   Hold that simulation's probabilities fixed across years.

   The table shows posterior medians and 95% credible intervals for each
   probability. For the Dirichlet distributions, the intervals describe each
   outcome separately. The outcomes are drawn together, so their probabilities
   sum to 100% in each simulation.

   | Model input | Distribution | Early syphilis | Late latent/unknown duration syphilis |
   |---|---|---:|---:|
   | Pregnancy among females with syphilis | Beta | 14% (13%–16%) | 14% (13%–16%) |
   | Adequate treatment during pregnancy | Beta | 95% (90%–98%) | 39% (33%–45%) |
   | CS after adequate treatment | Beta | 7% (2%–16%) | 7% (2%–16%) |
   | Timely testing among inadequately treated pregnancies | Beta | 51% (38%–64%) | 51% (38%–64%) |
   | After inadequate treatment: live birth without CS signs | Dirichlet | 85% (66%–96%) | 87% (74%–96%) |
   | After inadequate treatment: live birth with CS signs | Dirichlet | 8% (1%–24%) | 4% (0.5%–14%) |
   | After inadequate treatment: stillbirth category | Dirichlet | 6% (0.5%–21%) | 8% (2%–20%) |

   The California data group stillbirths and neonatal deaths in the stillbirth
   category. The model uses a single timely-testing probability for both stages
   in each simulation.

4. In each year, randomly draw event counts using those probabilities: pregnancies,
   adequate treatment, timely testing among inadequately treated pregnancies,
   and CS outcomes. Binomial and multinomial draws represent variation in the
   realized counts. All births after inadequate treatment count as CS, including
   births without signs and stillbirths.
5. Assign each CS case to a calendar year. For this step, the model treats CS
   cases after adequate treatment as if testing had been timely, without a
   separate timely-testing draw. Among inadequately treated pregnancies, only
   those drawn as timely can carry over to the next year. Those drawn as
   untimely count in the diagnosis year. The model draws timely status before
   assigning dates and uses no pregnancy day cutoff for that status.

   For cases that can carry over, the model draws a calendar day of diagnosis
   uniformly from days 1–365 and a pregnancy day at diagnosis from the fitted
   California distribution for the stage. The median pregnancy day at diagnosis
   is 179 for early syphilis (central 95% range, 16–290 days) and 132 for late
   latent/unknown duration syphilis (24–286 days). These ranges describe variation
   in diagnosis timing across cases.

   The model assumes delivery at pregnancy day 300. It adds the days remaining
   until day 300 to the calendar day of diagnosis. If the result exceeds 365,
   the case counts in the following year; otherwise it counts in the diagnosis
   year.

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
seed before drawing the corresponding parameter for early syphilis and late
latent/unknown duration syphilis.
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

Historical treatment samples probabilities from fitted beta distributions.
Improved treatment sets adequate treatment for late latent/unknown duration
syphilis at 95% in projection years; early treatment uses its fitted beta
distribution. Both scenarios use the fitted beta distributions in historical
years. The sensitivity analysis fixes CS risk after adequate treatment at 3.5%.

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
- The 2025 baseline rates round to 18 and 21 per 100,000.
  Some results-section sentences call these 2024 rates; the 2024 inputs give
  approximately 21 and 28.
- Improved treatment sets adequate treatment for late latent/unknown duration
  syphilis at 95%; early treatment follows its fitted beta distribution centered
  near 95%.
- The relaxed target means two **or fewer** cases, rather than exactly two.
- Under the fixed 3.5% risk sensitivity, the improved-treatment zero-case
  threshold is 36%, compared with 35% in the manuscript. At 35%, P(CS = 0) is
  49.4% and the median is one; at 36%, it is 51.9% and the median is zero.
- The input summaries above use quantiles of the fitted distributions; the
  manuscript uses rounded medians and intervals from parameter draws.

| Treated-pregnancy CS risk | Treatment | Zero cases | At most two cases |
|---|---|---:|---:|
| Fitted beta distribution | Historical | 55% | 39% |
| Fitted beta distribution | Late latent/unknown duration treatment at 95% | 40% | 20% |
| Fixed at 3.5% | Historical | 54% | 38% |
| Fixed at 3.5% | Late latent/unknown duration treatment at 95% | 36% | 14% |

Seven of eight observed annual CS counts fall inside the model's 95% intervals.
The exception is 2019: 21 observed cases versus an interval of 5–18. Under
historical treatment, late latent/unknown duration syphilis accounts for a
median of about 87% of CS cases in the flat-rate scenario, among simulations
with CS.

## National rate changes, 2018–2023

State rates use public counts and populations for females ages 15–44, summed
across six nonoverlapping age bands. Each state's percentage change is
100 × (2023 rate / 2018 rate − 1), using unrounded rates. States receive equal
weight; DC is excluded. Overall combines early and late latent/unknown duration
syphilis before calculating changes. Quartiles use inclusive linear
interpolation (R type 7).

| Category and convention | States | Median increase | 25th–75th percentile |
|---|---:|---:|---:|
| Overall acquired syphilis | 50 | 249% | 170%–372% |
| Early syphilis | 50 | 170% | 112%–324% |
| Late latent/unknown duration syphilis, artificial zero-baseline assignment | 50 | 385% | 252%–670% |
| Late latent/unknown duration syphilis, excluding undefined changes | 48 | 369% | 250%–640% |

Vermont and Wyoming have zero late latent/unknown duration syphilis rates in
2018 and positive rates in 2023, so their percentage changes are undefined. The
primary summary assigns each an artificial 100,000%, above every observed
increase. This is a ranking convention, not an observed or estimated percentage;
source counts and rates remain as reported. Any assignment above the largest
observed increase gives the same median and quartiles. The middle changes for
this category round to 382% (West Virginia) and 388% (Pennsylvania).

The overall median rounds to approximately 250%. For late latent/unknown
duration syphilis, the 50-state median rounds to approximately 390%; the
comparison excluding zero baselines rounds to 370%, as reported in the
manuscript. Pooling state counts and populations instead gives increases of
approximately 189% overall, 133% for early syphilis, and 250% for late
latent/unknown duration syphilis.

## Public surveillance context

CDC's provisional 2024 report gives national total-syphilis rates that round to
40 in 2020 and 56 in 2024 per 100,000 population, and CS rates that round to
60 and 110 per 100,000 live births. These are the rounded figures reported in
the manuscript. CDC's total-syphilis category includes CS and has a different
population scope from the female 15–44 analysis. [CDC source](https://www.cdc.gov/sti-statistics/annual/).

Minnesota reported 30 CS cases in 2025.
[MDH source](https://www.health.state.mn.us/diseases/stds/stats/2025/index.html).

## Attribution and license

The model was developed by the Midwest Analytics and Disease Modeling Center
([MADMC](https://www.sph.umn.edu/research/centers/midwest-analytics-and-disease-modeling/))
and collaborators. The code is distributed under the [MIT license](LICENSE).
