# Run from any directory: Rscript /path/to/cs_minnesota/run_all.R
# Optional: --figures-only (reuse cached draws) or --skip-thresholds.
script_argument <- grep("^--file=", commandArgs(), value = TRUE)
if (length(script_argument)) {
  project_root <- dirname(normalizePath(sub("^--file=", "", script_argument[1])))
  setwd(project_root)
}
# After renv::restore(), explicitly use its project library. Otherwise the
# project can run with the three plotting packages already installed in R.
if (dir.exists("renv/library")) {
  if (!requireNamespace("renv", quietly = TRUE)) stop("Install renv to load the restored project library")
  renv::load(project = getwd(), quiet = TRUE)
}
options(stringsAsFactors = FALSE)
source("analysis_settings.R")
for (file in sort(list.files("analysis_code", pattern = "\\.R$", full.names = TRUE))) source(file)
do.call(RNGkind, as.list(settings$rng_kind))
for (directory in c("results/figures", "results/tables")) dir.create(directory, recursive = TRUE, showWarnings = FALSE)

arguments <- commandArgs(trailingOnly = TRUE)
if (any(!arguments %in% c("--figures-only", "--skip-thresholds"))) {
  stop("Supported options: --figures-only, --skip-thresholds")
}
packages <- c("ggplot2", "ggrepel", "viridisLite")
missing <- packages[!vapply(packages, requireNamespace, logical(1), quietly = TRUE)]
if (length(missing)) stop("Install the plotting packages listed in README.md: ", paste(missing, collapse = ", "))
check_repository()
inputs <- load_inputs()

if ("--figures-only" %in% arguments) {
  results <- readRDS("results/simulation_draws.rds")
  if (!identical(results$settings, settings) || !identical(results$scenarios, scenarios) ||
      !identical(results$history$parameters, inputs$parameters)) {
    stop("Settings or fitted inputs changed; rerun without --figures-only")
  }
  current_projection <- project_syphilis_cases(inputs$surveillance, inputs$population,
    settings$historical_years, settings$projection_years, annual_change = 0)
  if (!identical(results$simulations$historic_flat$maternal_counts, current_projection$counts) ||
      !isTRUE(all.equal(results$simulations$historic_flat$maternal_rates, current_projection$rates))) {
    stop("Surveillance or population inputs changed; rerun without --figures-only")
  }
} else {
  # Clear threshold outputs before starting so the report includes only results
  # from a completed search for this run.
  for (file in c("results/tables/elimination_thresholds.csv", "results/tables/threshold_sweep.csv")) {
    if (file.exists(file)) unlink(file)
  }
  results <- run_scenarios(inputs, settings, scenarios)
  if (!"--skip-thresholds" %in% arguments) find_elimination_thresholds(inputs, settings, results$history)
}
create_manuscript_figures(results, inputs, settings)
report_manuscript_results(results, inputs, settings, national_trend_settings)
check_results(results, settings)
write.csv(data.frame(package = packages, version = vapply(packages,
  function(package) as.character(packageVersion(package)), character(1))),
  "results/tables/package_versions.csv", row.names = FALSE)
writeLines(c(R.version.string, capture.output(sessionInfo())), "results/session_info.txt")
message("Finished. Open results/manuscript_results.html to inspect the analysis results.")
