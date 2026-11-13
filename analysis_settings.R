# Analysis years, simulation settings, and manuscript scenarios.
settings <- list(
  n_simulations = 2000L,
  historical_years = 2018:2025,
  projection_years = 2026:2030,
  improved_udls_treatment = 0.95,
  sensitivity_treated_cs_risk = 0.035,
  threshold_declines_percent = 0:60,
  elimination_probability = 0.50,
  rng_kind = c("Mersenne-Twister", "Inversion", "Rejection"),
  parameter_seeds = c(pregnancy = 12L, treatment = 13L,
                      untreated_outcomes = 14L, treated_outcomes = 15L),
  case_seed_multiplier = 100L,
  figure_seed = 2025L
)

# Public trend summaries are separate from the simulation settings. The two
# positive UDLS endpoints with a zero 2018 baseline receive an artificial value
# above every observed increase, so they occupy the top two ranks.
national_trend_settings <- list(zero_baseline_percent_change = 100000)

format_percent <- function(probability) {
  paste0(format(100 * probability, trim = TRUE, scientific = FALSE), "%")
}

treatment_labels <- function(settings) {
  c(historical = "Historic Treatment",
    improved = paste(format_percent(settings$improved_udls_treatment), "UDLS Treatment"))
}

# Presentation labels intentionally match the manuscript figures. The actual
# historic decline in the '-40%' group is 39%; the improved decline is 40%.
scenarios <- data.frame(
  id = c("historic_increase_20", "historic_flat", "historic_decrease_20",
         "historic_decrease_39", "historic_decrease_55",
         "improved_increase_20", "improved_flat", "improved_decrease_20",
         "improved_decrease_40", "improved_decrease_55"),
  treatment = rep(unname(treatment_labels(settings)), each = 5),
  annual_change = c(0.20, 0, -0.20, -0.39, -0.55,
                    0.20, 0, -0.20, -0.40, -0.55),
  display_label = rep(c("+20% Annual", "0% Annual", "-20% Annual",
                        "-40% Annual", "-55% Annual"), 2),
  stringsAsFactors = FALSE
)
