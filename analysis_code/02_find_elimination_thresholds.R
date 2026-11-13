# Evaluate each integer annual decline, starting at zero. A threshold is the
# first tested decline with probability STRICTLY greater than 50%, as specified
# in the manuscript. The relaxed target is at most two CS cases, including zero.
find_elimination_thresholds <- function(inputs, settings, main_history) {
  historical_projection <- project_syphilis_cases(inputs$surveillance,
    inputs$population, settings$historical_years, integer(), annual_change = 0)
  histories <- list(main = main_history)
  histories$fixed_3_5_percent <- simulate_cs_cases(historical_projection,
    inputs$parameters, settings$n_simulations, settings$parameter_seeds,
    settings$case_seed_multiplier,
    fixed_treated_cs_risk = settings$sensitivity_treated_cs_risk)

  sweep <- thresholds <- list()
  row_number <- threshold_number <- 0L
  labels <- treatment_labels(settings)
  for (risk in names(histories)) {
    fixed_risk <- if (risk == "main") NULL else settings$sensitivity_treated_cs_risk
    for (treatment in labels) {
      udls_treatment <- if (treatment == labels[["improved"]]) settings$improved_udls_treatment else NULL
      found <- c(zero_cases = FALSE, at_most_two_cases = FALSE)
      message("Searching thresholds: ", risk, "; ", treatment)
      for (decline in settings$threshold_declines_percent) {
        projection <- project_syphilis_cases(inputs$surveillance, inputs$population,
          settings$historical_years, settings$projection_years, -decline / 100)
        simulation <- simulate_cs_cases(projection, inputs$parameters,
          settings$n_simulations, settings$parameter_seeds, settings$case_seed_multiplier,
          udls_treatment = udls_treatment, fixed_treated_cs_risk = fixed_risk,
          history = histories[[risk]])
        final <- tail(summarize_simulation(simulation), 1)
        row_number <- row_number + 1L
        sweep[[row_number]] <- cbind(risk = risk, treatment = treatment,
                                     annual_decline_percent = decline, final)
        probabilities <- c(zero_cases = final$probability_zero,
                            at_most_two_cases = final$probability_at_most_two)
        for (target in names(found)) {
          if (!found[target] && probabilities[target] > settings$elimination_probability) {
            found[target] <- TRUE
            threshold_number <- threshold_number + 1L
            thresholds[[threshold_number]] <- cbind(
              risk = risk, treatment = treatment, target = target,
              annual_decline_percent = decline, final)
            message("  ", target, ": ", decline, "% annual decline")
          }
        }
        # Save progress so an interrupted run can be inspected. A new run starts
        # from zero, keeping the workflow simple and reproducible.
        write.csv(do.call(rbind, sweep), "results/tables/threshold_sweep.csv", row.names = FALSE)
        if (all(found)) break
      }
      if (!all(found)) stop("No threshold found in the configured decline range for ", risk, "; ", treatment)
    }
  }
  result <- do.call(rbind, thresholds)
  rownames(result) <- NULL
  write.csv(result, "results/tables/elimination_thresholds.csv", row.names = FALSE)
  result
}
