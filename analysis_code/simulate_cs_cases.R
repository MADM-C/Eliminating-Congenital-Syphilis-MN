# Fixed seeds make simulation draws reproducible. Repeated stage seeds
# intentionally introduce dependence between stage-specific parameters.
sample_dirichlet <- function(n, shapes) {
  draws <- matrix(rgamma(length(shapes) * n, shapes),
                  ncol = length(shapes), byrow = TRUE)
  draws / as.vector(draws %*% rep(1, length(shapes)))
}

draw_parameters <- function(parameters, n, seeds, fixed_treated_cs_risk) {
  draw_beta <- function(name, stage) {
    shape <- parameters$beta[[name]][[stage]]
    rbeta(n, shape1 = shape["yes"], shape2 = shape["no"])
  }
  pregnancy <- treatment <- treated_cs_risk <- matrix(0, n, 2)
  untreated_outcomes <- list()
  for (stage_index in 1:2) {
    stage <- c("early", "udls")[stage_index]
    set.seed(seeds["pregnancy"])
    pregnancy[, stage_index] <- draw_beta("pregnancy", stage)
    set.seed(seeds["treatment"])
    treatment[, stage_index] <- draw_beta("adequate_treatment", stage)
    set.seed(seeds["untreated_outcomes"])
    untreated_outcomes[[stage_index]] <- sample_dirichlet(n, parameters$outcomes[[stage]])
    set.seed(seeds["treated_outcomes"])
    treated_cs_risk[, stage_index] <- draw_beta("cs_after_adequate_treatment", stage)
    # Draw first even for a fixed risk, preserving the subsequent RNG sequence.
    if (!is.null(fixed_treated_cs_risk)) {
      treated_cs_risk[, stage_index] <- fixed_treated_cs_risk
    }
  }
  timely_testing <- draw_beta("timely_testing", "all")
  list(pregnancy = pregnancy, treatment = treatment,
       untreated_outcomes = untreated_outcomes,
       treated_cs_risk = treated_cs_risk, timely_testing = timely_testing)
}

# Only timely diagnoses are shifted between calendar years for inadequately
# treated pregnancies. Adequately treated CS outcomes also receive this shift.
# The model assumes delivery at pregnancy day 300.
count_next_year_births <- function(cases_by_stage, diagnosis_timing) {
  next_year <- numeric(2)
  for (stage_index in 1:2) {
    stage <- c("early", "udls")[stage_index]
    n <- cases_by_stage[stage_index]
    density <- diagnosis_timing[[stage]]
    days_pregnant <- round(sample(density$days_pregnant_at_diagnosis,
                                  size = n, prob = density$weight, replace = TRUE))
    diagnosis_day <- sample(1:365, size = n, replace = TRUE)
    next_year[stage_index] <- sum(diagnosis_day + 300 - days_pregnant > 365)
  }
  next_year
}

simulate_cs_cases <- function(projection, parameters, n_simulations,
                              parameter_seeds, case_seed_multiplier = 100L,
                              udls_treatment = NULL,
                              fixed_treated_cs_risk = NULL, history = NULL) {
  stopifnot(length(n_simulations) == 1L, n_simulations > 0,
            n_simulations == as.integer(n_simulations))
  for (probability in list(udls_treatment, fixed_treated_cs_risk)) {
    if (!is.null(probability)) {
      stopifnot(length(probability) == 1L, is.finite(probability),
                probability >= 0, probability <= 1)
    }
  }
  n_years <- length(projection$years)
  draws <- draw_parameters(parameters, n_simulations, parameter_seeds,
                            fixed_treated_cs_risk)
  early_cs <- udls_cs <- matrix(0, n_simulations, n_years)
  carryover_inadequate <- array(0, c(n_simulations, 3, 2))
  carryover_treated <- matrix(0, n_simulations, 2)
  first_year <- 1L

  # Historical treatment is identical across future scenarios. Reusing the
  # completed historical state saves time without changing any future draws.
  if (!is.null(history)) {
    stopifnot(identical(history$years, head(projection$years, projection$n_history)),
              identical(history$parameters, parameters),
              identical(history$fixed_treated_cs_risk, fixed_treated_cs_risk),
              identical(history$parameter_seeds, parameter_seeds),
              identical(history$case_seed_multiplier, case_seed_multiplier),
              identical(history$maternal_counts$early,
                        head(projection$counts$early, projection$n_history)),
              identical(history$maternal_counts$udls,
                        head(projection$counts$udls, projection$n_history)),
              nrow(history$cs_cases) == n_simulations)
    columns <- seq_len(projection$n_history)
    early_cs[, columns] <- history$early_cs_cases
    udls_cs[, columns] <- history$udls_cs_cases
    carryover_inadequate <- history$carryover_inadequate
    carryover_treated <- history$carryover_treated
    first_year <- projection$n_history + 1L
  }

  if (first_year <= n_years) for (simulation in seq_len(n_simulations)) {
    previous_inadequate <- carryover_inadequate[simulation, , ]
    previous_treated <- carryover_treated[simulation, ]
    for (year_index in seq.int(first_year, n_years)) {
      set.seed(case_seed_multiplier * simulation + year_index)
      adequate_probability <- draws$treatment[simulation, ]
      if (year_index > projection$n_history && !is.null(udls_treatment)) {
        adequate_probability[2] <- udls_treatment
      }
      maternal_cases <- c(projection$counts$early[year_index],
                           projection$counts$udls[year_index])
      pregnant <- rbinom(2, maternal_cases, draws$pregnancy[simulation, ])
      adequately_treated <- rbinom(2, pregnant, adequate_probability)
      inadequately_treated <- pregnant - adequately_treated
      timely <- rbinom(2, inadequately_treated, draws$timely_testing[simulation])

      timely_outcomes <- untimely_outcomes <- matrix(0, 3, 2)
      # Draw timely early, timely UDLS, untimely early, then untimely UDLS.
      for (stage_index in 1:2) if (timely[stage_index] > 0) {
        timely_outcomes[, stage_index] <- as.vector(rmultinom(
          1, timely[stage_index], draws$untreated_outcomes[[stage_index]][simulation, ]))
      }
      for (stage_index in 1:2) {
        untimely <- inadequately_treated[stage_index] - timely[stage_index]
        if (untimely > 0) untimely_outcomes[, stage_index] <- as.vector(rmultinom(
          1, untimely, draws$untreated_outcomes[[stage_index]][simulation, ]))
      }
      next_year_inadequate <- matrix(0, 3, 2)
      for (outcome in 1:3) {
        next_year_inadequate[outcome, ] <- count_next_year_births(
          timely_outcomes[outcome, ], parameters$diagnosis_timing)
      }
      treated_cases <- rbinom(2, adequately_treated, draws$treated_cs_risk[simulation, ])
      next_year_treated <- count_next_year_births(treated_cases,
                                                 parameters$diagnosis_timing)

      # Every inadequately treated pregnancy counts as CS, including births
      # without clinical signs. Cases carried from last year enter this year.
      cases <- colSums(timely_outcomes + untimely_outcomes - next_year_inadequate +
                         previous_inadequate) +
        treated_cases - next_year_treated + previous_treated
      early_cs[simulation, year_index] <- cases[1]
      udls_cs[simulation, year_index] <- cases[2]
      previous_inadequate <- next_year_inadequate
      previous_treated <- next_year_treated
    }
    carryover_inadequate[simulation, , ] <- previous_inadequate
    carryover_treated[simulation, ] <- previous_treated
  }

  list(years = projection$years, cs_cases = early_cs + udls_cs,
       early_cs_cases = early_cs, udls_cs_cases = udls_cs,
       maternal_counts = projection$counts, maternal_rates = projection$rates,
       carryover_inadequate = carryover_inadequate,
       carryover_treated = carryover_treated, parameters = parameters,
       fixed_treated_cs_risk = fixed_treated_cs_risk,
       parameter_seeds = parameter_seeds, case_seed_multiplier = case_seed_multiplier)
}
