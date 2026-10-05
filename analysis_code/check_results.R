# Check model consistency and explicit labeling of artificial national values.
check_results <- function(results, settings) {
  for (simulation in results$simulations) {
    stopifnot(all(is.finite(simulation$cs_cases)), all(simulation$cs_cases >= 0),
              all(simulation$cs_cases == round(simulation$cs_cases)),
              identical(simulation$cs_cases,
                        simulation$early_cs_cases + simulation$udls_cs_cases))
    history_columns <- seq_along(settings$historical_years)
    stopifnot(identical(simulation$cs_cases[, history_columns], results$history$cs_cases))
  }
  checks <- "PASS: nonnegative integer cases; stage totals; consistent historical simulations"
  national <- read.csv("results/tables/national_trends.csv",
    colClasses = c(artificial_states = "character", excluded_states = "character"))
  assigned <- national[national$stage == "udls" & national$zero_baseline_policy == "assigned", ]
  stopifnot(nrow(assigned) == 1L, assigned$states_included == 50L,
    identical(assigned$artificial_states, "Vermont; Wyoming"),
    is.finite(assigned$artificial_percent_change), assigned$excluded_states == "")
  checks <- c(checks, "PASS: national zero-baseline assignments are explicitly labeled")
  writeLines(checks, "results/checks.txt")
  message(paste(checks, collapse = "\n"))
  invisible(TRUE)
}
