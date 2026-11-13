# A plain HTML report avoids additional rendering packages. All numeric tables
# are also exported as CSV so readers can inspect them without running R.
report_manuscript_results <- function(results, inputs, settings, national_trend_settings) {
  final_year <- max(settings$projection_years)
  treatment_percent <- format_percent(settings$improved_udls_treatment)
  parameter_estimates <- summarize_parameters(inputs$parameters)
  history <- results$summary[results$summary$scenario == "historic_flat" &
                               results$summary$year %in% settings$historical_years, ]
  history$observed_cases <- inputs$surveillance$congenital_cases[
    match(history$year, inputs$surveillance$year)]
  history$observed_in_interval <- history$observed_cases >= history$lower_95 &
    history$observed_cases <= history$upper_95
  history <- history[c("year", "observed_cases", "median_cases", "lower_95",
                        "upper_95", "observed_in_interval")]
  attribution <- do.call(rbind, lapply(names(results$simulations), function(name) {
    cbind(scenario = name, summarize_udls_share(results$simulations[[name]], final_year))
  }))
  national <- summarize_national_trends(inputs$national,
    national_trend_settings$zero_baseline_percent_change)
  national_excluding_zeros <- summarize_national_trends(inputs$national)
  write.csv(parameter_estimates, "results/tables/parameter_estimates.csv", row.names = FALSE)
  write.csv(history, "results/tables/historical_model_check.csv", row.names = FALSE)
  write.csv(attribution, sprintf("results/tables/udls_attribution_%d.csv", final_year), row.names = FALSE)
  write.csv(national, "results/tables/national_trends.csv", row.names = FALSE)
  write.csv(national_excluding_zeros,
    "results/tables/national_trends_excluding_zero_baselines.csv", row.names = FALSE)

  escape <- function(text) {
    text <- gsub("&", "&amp;", as.character(text), fixed = TRUE)
    text <- gsub("<", "&lt;", text, fixed = TRUE)
    gsub(">", "&gt;", text, fixed = TRUE)
  }
  html_table <- function(data) {
    for (column in names(data)) if (is.numeric(data[[column]])) {
      data[[column]] <- format(round(data[[column]], 4), trim = TRUE, scientific = FALSE)
    }
    header <- paste0("<th>", escape(names(data)), "</th>", collapse = "")
    rows <- vapply(seq_len(nrow(data)), function(row) {
      paste0("<tr>", paste0("<td>", escape(unlist(data[row, ], use.names = FALSE)),
                            "</td>", collapse = ""), "</tr>")
    }, character(1))
    paste0("<div class='table-wrap'><table><thead><tr>", header,
           "</tr></thead><tbody>", paste(rows, collapse = ""), "</tbody></table></div>")
  }
  final <- results$summary[results$summary$year == final_year,
    c("display_label", "treatment", "annual_change", "median_cases", "lower_95",
      "upper_95", "probability_zero", "probability_at_most_two", "early_rate", "udls_rate")]
  thresholds <- if (file.exists("results/tables/elimination_thresholds.csv")) {
    read.csv("results/tables/elimination_thresholds.csv", stringsAsFactors = FALSE)
  } else NULL
  probability_columns <- c("lower_95", "median_probability", "upper_95")
  display_parameters <- parameter_estimates
  display_parameters[probability_columns] <- display_parameters[probability_columns] * 100
  threshold_section <- if (is.null(thresholds)) "<p>Threshold search has not been completed.</p>" else {
    html_table(thresholds[c("risk", "treatment", "target", "annual_decline_percent",
                            "median_cases", "probability_zero", "probability_at_most_two")])
  }
  report <- c(
    "<!doctype html><html lang='en'><head><meta charset='utf-8'>",
    "<meta name='viewport' content='width=device-width, initial-scale=1'>",
    "<title>Minnesota congenital syphilis manuscript results</title>",
    "<style>body{font:16px/1.55 system-ui,sans-serif;color:#202020;max-width:1200px;margin:36px auto;padding:0 24px}h1,h2{line-height:1.25}img{width:100%;height:auto}.table-wrap{overflow-x:auto}table{border-collapse:collapse;font-size:13px;margin:20px 0}th,td{padding:8px 10px;border:1px solid #d9d9d9;white-space:nowrap}th{background:#edf1f4;text-align:left}tr:nth-child(even){background:#fafafa}pre{white-space:pre-wrap;font:inherit}a{color:#245578}</style></head><body>",
    "<h1>Minnesota congenital syphilis manuscript results</h1>",
    sprintf("<p>Results use %s simulations, observed maternal cases through %d, and deterministic syphilis-rate scenarios for %d–%d. Intervals are the empirical 2.5th and 97.5th percentiles.</p>",
      format(settings$n_simulations, big.mark = ","), max(settings$historical_years),
      min(settings$projection_years), final_year),
    "<h2>Figure 1</h2><img src='figures/figure_1.png' alt='Historical and projected congenital syphilis cases'>",
    sprintf("<h2>Figure 2</h2><img src='figures/figure_2.png' alt='Congenital syphilis cases in %d under historical and improved treatment'>", final_year),
    sprintf("<h2>%d scenario results</h2>", final_year), html_table(final),
    "<h2>Elimination and sensitivity thresholds</h2>",
    sprintf("<p>Thresholds are the first integer annual decline with P(CS = 0) &gt; 0.50, or P(CS ≤ 2) &gt; 0.50. Improved treatment fixes UDLS treatment at %s while retaining the early-stage posterior. The sensitivity analysis fixes treated-pregnancy CS risk at 3.5%%.</p>", treatment_percent), threshold_section,
    "<h2>Parameter estimates</h2><p>Probabilities are shown as percentages. These are analytic posterior quantiles; the manuscript reports rounded summaries of posterior draws.</p>", html_table(display_parameters),
    sprintf("<h2>Historical model check</h2><p>%s of %s observed annual counts fall within the 95%% simulation intervals.</p>", sum(history$observed_in_interval), nrow(history)), html_table(history),
    "<h2>UDLS attribution</h2><p>Shares are calculated only for simulations with at least one CS case. The CSV retains conditional shares even for scenarios with a zero median total.</p>", html_table(attribution),
    "<h2>National trends</h2><p>State percentage changes use public AtlasPlus counts and populations for 2018 and 2023. States receive equal weight; DC is excluded. All 50 states are included in the primary summary.</p>",
    sprintf("<p>Vermont and Wyoming have zero 2018 UDLS rates and positive 2023 rates, so their percentage increases are undefined. They are assigned an artificial value of %s%% to put them above every observed increase. This is a ranking convention, not an observed or estimated percentage. Source counts and rates are retained as reported.</p>",
      format(national_trend_settings$zero_baseline_percent_change, big.mark = ",", scientific = FALSE, trim = TRUE)),
    html_table(national),
    "<h3>Comparison excluding undefined percentage changes</h3>",
    "<p>The conventional UDLS calculation uses 48 states after excluding Vermont and Wyoming. Early and overall results use all 50 states under both conventions.</p>", html_table(national_excluding_zeros),
    "<h2>Manuscript reporting notes</h2><p>Numerical values in the manuscript are rounded where appropriate for ease of reporting and simpler presentation. The code and exported CSV tables retain the underlying values used or produced by the analysis.</p>",
    "<p>See the <a href='../README.md#manuscript-reporting-notes'>README</a> for reporting conventions and model assumptions. Exact values are available in the <a href='tables/scenario_projections.csv'>scenario CSV</a>.</p></body></html>"
  )
  writeLines(report, "results/manuscript_results.html")
  invisible(list(parameters = parameter_estimates, history = history,
                 attribution = attribution, national = national))
}
