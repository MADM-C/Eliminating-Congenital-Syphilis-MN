# Observed maternal counts are fixed. Future rates change by the scenario's
# constant annual factor, and future maternal counts are rounded to integers.
project_syphilis_cases <- function(surveillance, population, historical_years,
                                   projection_years, annual_change) {
  stopifnot(length(annual_change) == 1L, is.finite(annual_change),
            annual_change > -1, length(historical_years) > 0)
  years <- c(historical_years, projection_years)
  stopifnot(!anyDuplicated(years), all(diff(years) == 1))
  denominators <- population$population[match(years, population$year)]
  observed <- surveillance[match(historical_years, surveillance$year), ]
  stopifnot(all(is.finite(denominators)), all(denominators > 0),
            identical(observed$year, historical_years))

  rates <- counts <- list()
  n_history <- length(historical_years)
  for (stage in c("early", "udls")) {
    historical_counts <- observed[[paste0(stage, "_cases")]]
    stopifnot(all(is.finite(historical_counts)), all(historical_counts >= 0))
    log_rates <- numeric(length(years))
    log_rates[seq_len(n_history)] <- log(historical_counts /
                                         denominators[seq_len(n_history)] * 100000)
    for (future_year in seq_along(projection_years)) {
      column <- n_history + future_year
      log_rates[column] <- log_rates[column - 1L] + log(1 + annual_change)
    }
    rates[[stage]] <- exp(log_rates)
    counts[[stage]] <- c(historical_counts,
      round(rates[[stage]][n_history + seq_along(projection_years)] *
              denominators[n_history + seq_along(projection_years)] / 100000))
  }
  list(years = years, n_history = n_history, rates = rates, counts = counts,
       population = denominators, annual_change = annual_change)
}
