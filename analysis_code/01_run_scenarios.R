run_scenarios <- function(inputs, settings, scenarios) {
  historical_projection <- project_syphilis_cases(
    inputs$surveillance, inputs$population, settings$historical_years,
    projection_years = integer(), annual_change = 0)
  history <- simulate_cs_cases(historical_projection, inputs$parameters,
    settings$n_simulations, settings$parameter_seeds, settings$case_seed_multiplier)

  simulations <- summaries <- list()
  improved_label <- treatment_labels(settings)[["improved"]]
  for (row in seq_len(nrow(scenarios))) {
    scenario <- scenarios[row, ]
    message("Running ", scenario$id)
    projection <- project_syphilis_cases(inputs$surveillance, inputs$population,
      settings$historical_years, settings$projection_years, scenario$annual_change)
    treatment <- if (scenario$treatment == improved_label) {
      settings$improved_udls_treatment
    } else NULL
    simulation <- simulate_cs_cases(projection, inputs$parameters,
      settings$n_simulations, settings$parameter_seeds, settings$case_seed_multiplier,
      udls_treatment = treatment, history = history)
    simulations[[scenario$id]] <- simulation
    summaries[[scenario$id]] <- cbind(
      scenario = scenario$id, treatment = scenario$treatment,
      annual_change = scenario$annual_change, display_label = scenario$display_label,
      summarize_simulation(simulation))
  }
  summary <- do.call(rbind, summaries)
  rownames(summary) <- NULL
  write.csv(summary, "results/tables/scenario_projections.csv", row.names = FALSE)
  results <- list(settings = settings, scenarios = scenarios, simulations = simulations,
                  summary = summary, history = history)
  saveRDS(results, "results/simulation_draws.rds")
  results
}
