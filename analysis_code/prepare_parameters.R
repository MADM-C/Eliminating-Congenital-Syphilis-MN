# Load fitted distributions and public aggregate inputs. No parameter fitting
# from MDH records, internet requests, or individual records are required.
load_inputs <- function(data_directory = "data") {
  read_input <- function(filename) {
    read.csv(file.path(data_directory, filename), stringsAsFactors = FALSE)
  }
  fitted <- read_input("fitted_parameters.csv")
  timing <- read_input("diagnosis_timing.csv")
  surveillance <- read_input("minnesota_surveillance.csv")
  population <- read_input("population_denominators.csv")
  national <- read_input("national_syphilis_trends.csv")

  stopifnot(all(is.finite(fitted$shape)), all(fitted$shape > 0),
            !anyDuplicated(fitted[c("parameter", "stage", "category")]),
            !anyDuplicated(surveillance$year),
            !anyDuplicated(population$year),
            all(is.finite(population$population)),
            all(population$population > 0))

  beta_parameters <- list()
  for (name in unique(fitted$parameter[fitted$distribution == "beta"])) {
    table <- fitted[fitted$parameter == name, ]
    beta_parameters[[name]] <- list()
    for (stage in unique(table$stage)) {
      rows <- table[table$stage == stage, ]
      stopifnot(setequal(rows$category, c("no", "yes")))
      beta_parameters[[name]][[stage]] <- setNames(
        rows$shape[match(c("no", "yes"), rows$category)], c("no", "yes")
      )
    }
  }

  outcomes <- diagnosis_timing <- list()
  for (stage in c("early", "udls")) {
    rows <- fitted[fitted$distribution == "dirichlet" & fitted$stage == stage, ]
    categories <- c("no_signs", "signs", "stillbirth")
    stopifnot(setequal(rows$category, categories))
    outcomes[[stage]] <- setNames(rows$shape[match(categories, rows$category)],
                                 categories)
    rows <- timing[timing$stage == stage, ]
    stopifnot(nrow(rows) > 0, all(is.finite(rows$weight)),
              all(rows$weight >= 0), sum(rows$weight) > 0,
              all(is.finite(rows$days_pregnant_at_diagnosis)),
              all(rows$days_pregnant_at_diagnosis >= 0),
              all(rows$days_pregnant_at_diagnosis <= 300))
    diagnosis_timing[[stage]] <- rows[c("days_pregnant_at_diagnosis", "weight")]
  }

  list(surveillance = surveillance, population = population, national = national,
       parameters = list(beta = beta_parameters, outcomes = outcomes,
                         diagnosis_timing = diagnosis_timing))
}
