create_manuscript_figures <- function(results, inputs, settings) {
  library(ggplot2)
  first_year <- min(settings$historical_years)
  final_year <- max(settings$projection_years)
  rate_levels <- unique(results$scenarios$display_label)
  treatment_levels <- unique(results$scenarios$treatment)
  rate_colors <- c("+20% Annual" = "#D55E00",
                    setNames(viridisLite::viridis(4), rate_levels[-1]))
  historical <- inputs$surveillance[c("year", "congenital_cases")]
  names(historical)[2] <- "cases"
  fitted <- results$summary[results$summary$scenario == "historic_flat" &
                             results$summary$year %in% settings$historical_years, ]
  projected <- results$summary[results$summary$year >= max(settings$historical_years), ]
  projected$cases <- projected$median_cases
  projected$rate_scenario <- factor(projected$display_label, levels = rate_levels)
  projected$treatment_scenario <- factor(projected$treatment, levels = treatment_levels)
  line_projection <- projected[projected$treatment == "Historic Treatment", ]
  labels <- line_projection[line_projection$year == final_year, ]
  labels <- labels[!duplicated(labels$cases), ]
  interval_key <- function(data, params, size) {
    grid::segmentsGrob(x0 = c(0.5, 0.3, 0.3), x1 = c(0.5, 0.7, 0.7),
      y0 = c(0.15, 0.15, 0.85), y1 = c(0.85, 0.15, 0.85),
      gp = grid::gpar(col = grDevices::adjustcolor("gray50", alpha.f = 0.8), lwd = 1))
  }

  figure_1 <- ggplot() +
    geom_line(data = line_projection, aes(year, cases, color = rate_scenario), linewidth = 1, linetype = "dashed") +
    geom_point(data = line_projection, aes(year, cases, color = rate_scenario), shape = 16, size = 2.5) +
    ggrepel::geom_text_repel(data = labels, aes(year, cases, label = round(cases, 1)),
      color = "black", hjust = 0, nudge_x = 0.4, direction = "y", box.padding = 0.2,
      min.segment.length = 0, segment.color = "gray50", max.overlaps = Inf,
      seed = settings$figure_seed, size = 3.5, show.legend = FALSE, fontface = "bold") +
    geom_errorbar(data = fitted, aes(year, ymin = lower_95, ymax = upper_95,
      alpha = "95% interval for model predictions"), width = 0.12, color = "gray50", key_glyph = interval_key) +
    geom_line(data = fitted, aes(year, median_cases, linetype = "Model predicted CS cases"), color = "black", linewidth = 1) +
    geom_point(data = fitted, aes(year, median_cases, shape = "Model predicted CS cases"),
      color = "black", fill = "white", size = 2.8, stroke = 1) +
    geom_point(data = historical, aes(year, cases, shape = "Observed CS cases"),
      color = "black", fill = "white", size = 3.2, stroke = 1) +
    geom_text(data = historical, aes(year, cases, label = cases), color = "black",
      nudge_x = 0.16, hjust = 0, size = 3.5, show.legend = FALSE) +
    labs(x = "Year", y = "Median Congenital Syphilis Cases",
         color = "Annual Change in\nSyphilis Rates", linetype = NULL, shape = NULL, alpha = NULL) +
    scale_color_manual(values = rate_colors) +
    scale_linetype_manual(values = c("Model predicted CS cases" = "solid", "Observed CS cases" = "blank"),
                         limits = c("Model predicted CS cases", "Observed CS cases")) +
    scale_shape_manual(values = c("Model predicted CS cases" = 21, "Observed CS cases" = 23),
                        limits = c("Model predicted CS cases", "Observed CS cases")) +
    scale_alpha_manual(values = c("95% interval for model predictions" = 0.8)) +
    guides(linetype = guide_legend(order = 1), shape = guide_legend(order = 1),
           alpha = guide_legend(order = 2), color = guide_legend(order = 3)) +
    scale_x_continuous(breaks = unique(c(seq(first_year, final_year, by = 2), final_year))) +
    coord_cartesian(xlim = c(first_year, final_year + 1.5)) +
    scale_y_continuous(breaks = seq(0, max(c(projected$cases, fitted$upper_95)) + 5, by = 10)) +
    theme_classic(base_size = 14) +
    theme(legend.position = "right", legend.box.just = "left",
          legend.spacing.y = grid::unit(0.1, "cm"))

  bars <- projected[projected$year == final_year, ]
  # The manuscript displays one rounded rate annotation per pair of bars.
  # Average the underlying rates when actual declines differ by treatment.
  format_rate <- function(rate) ifelse(rate < 1, sprintf("%.1f", rate), sprintf("%.0f", rate))
  bar_labels <- setNames(vapply(rate_levels, function(label) {
    rows <- bars[bars$display_label == label, ]
    paste0(label, "\nEarly: ", format_rate(mean(rows$early_rate)),
           "\nUDLS: ", format_rate(mean(rows$udls_rate)))
  }, character(1)), rate_levels)
  figure_2 <- ggplot(bars, aes(rate_scenario, cases, fill = treatment_scenario)) +
    geom_col(position = position_dodge(width = 0.8), width = 0.7, color = "black") +
    geom_errorbar(aes(ymin = lower_95, ymax = upper_95),
      position = position_dodge(width = 0.8), width = 0.2, color = "black") +
    geom_text(aes(y = upper_95, label = round(cases, 1)), position = position_dodge(width = 0.8),
      vjust = -0.5, size = 4.5, fontface = "bold") +
    labs(x = NULL, y = sprintf("Median CS Cases (%d)", final_year), fill = NULL) +
    scale_x_discrete(labels = bar_labels) +
    scale_fill_manual(values = setNames(viridisLite::viridis(2, begin = 0.3, end = 0.8), treatment_levels)) +
    scale_y_continuous(limits = c(0, max(bars$upper_95) * 1.15)) +
    theme_classic(base_size = 14) + theme(legend.position = "top")

  ggsave("results/figures/figure_1.png", figure_1, width = 11, height = 6, dpi = 300, bg = "white")
  ggsave("results/figures/figure_2.png", figure_2, width = 10, height = 6, dpi = 300, bg = "white")

  stage_labels <- c(early = "Early syphilis", udls = "Late latent/unknown duration syphilis")
  timing <- do.call(rbind, lapply(names(stage_labels), function(stage) {
    data <- inputs$parameters$diagnosis_timing[[stage]]
    # Convert the sampling probabilities on the equally spaced grid to density per day.
    step <- diff(range(data$days_pregnant_at_diagnosis)) / (nrow(data) - 1)
    data$density <- data$weight / (sum(data$weight) * step)
    data$stage <- factor(stage_labels[[stage]], levels = unname(stage_labels))
    data
  }))
  diagnosis_timing <- ggplot(timing, aes(days_pregnant_at_diagnosis, density,
                                        color = stage, linetype = stage)) +
    geom_line(linewidth = 1.1) +
    scale_color_manual(values = c("#0072B2", "#B84C00")) +
    scale_linetype_manual(values = c("solid", "longdash")) +
    scale_x_continuous(breaks = seq(0, 300, by = 50)) +
    scale_y_continuous(limits = c(0, NA), labels = function(x) sprintf("%.1f%%", 100 * x)) +
    labs(title = "Pregnancy day at syphilis diagnosis",
         x = "Days pregnant at diagnosis", y = "Probability density per day",
         color = NULL, linetype = NULL) +
    theme_minimal(base_size = 13) +
    theme(legend.position = "top", legend.justification = "left",
          panel.grid.minor = element_blank(), plot.title = element_text(face = "bold"))
  ggsave("results/figures/diagnosis_timing.png", diagnosis_timing,
         width = 8, height = 4, dpi = 180, bg = "white")
  invisible(list(figure_1 = figure_1, figure_2 = figure_2, diagnosis_timing = diagnosis_timing))
}
