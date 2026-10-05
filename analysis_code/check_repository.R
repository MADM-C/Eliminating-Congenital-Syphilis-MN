# Check files eligible for Git, including untracked files. Raw research material
# and local simulation caches are excluded from the shareable project.
check_repository <- function() {
  if (dir.exists(".git")) {
    paths <- system2("git", c("ls-files", "--cached", "--others", "--exclude-standard"), stdout = TRUE)
    paths <- unique(paths)
  } else {
    paths <- list.files(all.files = TRUE, recursive = TRUE)
    paths <- paths[!grepl("^(\\.git/|\\.Rproj.user/|data/private/)", paths)]
    paths <- paths[!basename(paths) %in% c(".DS_Store", ".Rhistory", ".RData", ".Renviron")]
    paths <- setdiff(paths, c("results/simulation_draws.rds", "results/session_info.txt"))
  }
  paths <- paths[file.exists(paths) & !dir.exists(paths)]
  forbidden <- grepl("((^|/)(raw|private|credentials)/|\\.(docx|xlsx|xls|pem|key)$)", paths,
                     ignore.case = TRUE)
  if (any(forbidden)) stop("Unexpected files eligible for Git: ", paste(paths[forbidden], collapse = ", "))
  permitted_data <- c("fitted_parameters.csv", "diagnosis_timing.csv",
                       "minnesota_surveillance.csv", "population_denominators.csv",
                       "national_syphilis_trends.csv")
  data_paths <- paths[grepl("^data/", paths)]
  if (any(!basename(data_paths) %in% permitted_data)) stop("Unexpected data file eligible for Git")
  text_paths <- paths[grepl("\\.(R|csv|md|json|lock|Rproj|html|txt)$", paths)]
  for (path in text_paths) {
    text <- readLines(path, warn = FALSE)
    # Match literal secrets, rather than mentions of credentials in this audit.
    secret <- grepl("['\"][a-fA-F0-9]{40}['\"]", text, perl = TRUE) |
      grepl("(api[_-]?key|access[_-]?token|client[_-]?secret|password)[[:space:]]*[:=][[:space:]]*['\"][^'\"]+['\"]", text, ignore.case = TRUE, perl = TRUE)
    private_path_pattern <- paste0("/", "Users", "/[^/]+/|", "Cloud", "Storage/|", "Box", "-Box/")
    local_path <- grepl(private_path_pattern, text, perl = TRUE)
    if (any(secret | local_path)) stop("Potential credential or private local path in: ", path)
    if (grepl("^data/.*\\.csv$", path)) {
      columns <- names(read.csv(path, nrows = 1))
      if (any(grepl("patient|person_id|first_name|last_name|birth_date|ssn|address|email", columns, ignore.case = TRUE))) {
        stop("Potential identifying data columns in: ", path)
      }
    }
  }
  if (file.exists("data/diagnosis_timing.csv")) {
    timing <- read.csv("data/diagnosis_timing.csv")
    stopifnot(nrow(timing) == 1024L,
              all(table(timing$stage) == 512L))
  }
  message("Repository audit passed for ", length(paths), " eligible files. No literal credentials, private local paths, or identifying data columns found.")
  invisible(TRUE)
}
