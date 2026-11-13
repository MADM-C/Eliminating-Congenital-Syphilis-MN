summarize_simulation <- function(simulation) {
  data.frame(
    year = simulation$years,
    median_cases = apply(simulation$cs_cases, 2, median),
    lower_95 = apply(simulation$cs_cases, 2, quantile, probs = 0.025),
    upper_95 = apply(simulation$cs_cases, 2, quantile, probs = 0.975),
    probability_zero = colMeans(simulation$cs_cases == 0),
    probability_at_most_two = colMeans(simulation$cs_cases <= 2),
    median_early_cases = apply(simulation$early_cs_cases, 2, median),
    median_udls_cases = apply(simulation$udls_cs_cases, 2, median),
    early_rate = simulation$maternal_rates$early,
    udls_rate = simulation$maternal_rates$udls
  )
}

summarize_parameters <- function(parameters) {
  rows <- list()
  for (parameter in names(parameters$beta)) {
    for (stage in names(parameters$beta[[parameter]])) {
      shape <- parameters$beta[[parameter]][[stage]]
      interval <- qbeta(c(0.025, 0.5, 0.975), shape["yes"], shape["no"])
      rows[[length(rows) + 1L]] <- data.frame(parameter = parameter, stage = stage,
        lower_95 = interval[1], median_probability = interval[2], upper_95 = interval[3])
    }
  }
  do.call(rbind, rows)
}

summarize_udls_share <- function(simulation, final_year = max(simulation$years)) {
  column <- match(final_year, simulation$years)
  stopifnot(!is.na(column))
  total <- simulation$cs_cases[, column]
  share <- 100 * simulation$udls_cs_cases[total > 0, column] / total[total > 0]
  interval <- if (length(share)) quantile(share, c(0.025, 0.5, 0.975)) else rep(NA_real_, 3)
  data.frame(year = final_year, nonzero_simulations = length(share),
             lower_95 = interval[1], median_percent_from_udls = interval[2],
             upper_95 = interval[3])
}

summarize_national_trends <- function(national, zero_baseline_percent_change = NULL) {
  if (!is.null(zero_baseline_percent_change)) {
    stopifnot(length(zero_baseline_percent_change) == 1L,
              is.finite(zero_baseline_percent_change), zero_baseline_percent_change > 0)
  }
  states <- sort(unique(national$state))
  rows <- list()
  for (stage in c("early", "udls", "overall")) {
    endpoint_rates <- vapply(states, function(state) {
      data <- national[national$state == state, ]
      data <- data[match(c(2018, 2023), data$year), ]
      cases <- switch(stage, early = data$early_cases, udls = data$late_cases,
                      overall = data$early_cases + data$late_cases)
      cases / data$population * 100000
    }, numeric(2))
    start <- endpoint_rates[1, ]
    end <- endpoint_rates[2, ]
    state_changes <- rep(NA_real_, length(states))
    measured <- is.finite(start) & is.finite(end) & start > 0
    state_changes[measured] <- 100 * (end[measured] / start[measured] - 1)
    artificial <- rep(FALSE, length(states))
    if (!is.null(zero_baseline_percent_change)) {
      artificial <- is.finite(start) & is.finite(end) & start == 0 & end > 0
      if (any(artificial)) {
        if (any(state_changes[measured] >= zero_baseline_percent_change)) {
          stop("The artificial percentage must exceed every observed state increase")
        }
        state_changes[artificial] <- zero_baseline_percent_change
      }
    }
    available <- state_changes[is.finite(state_changes)]
    interval <- quantile(available, c(0.25, 0.5, 0.75))
    rows[[stage]] <- data.frame(stage = stage, states_included = length(available),
      q1_percent_change = interval[1], median_percent_change = interval[2],
      q3_percent_change = interval[3],
      zero_baseline_policy = if (is.null(zero_baseline_percent_change)) "excluded" else "assigned",
      artificial_states = paste(states[artificial], collapse = "; "),
      artificial_percent_change = if (any(artificial)) zero_baseline_percent_change else NA_real_,
      excluded_states = paste(states[!is.finite(state_changes)], collapse = "; "))
  }
  do.call(rbind, rows)
}
