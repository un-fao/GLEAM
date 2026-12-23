#' Validate inputs for run_nondemographic_herd_module
#'
#' Validates that cohort_level_data and herd_level_data have the correct structure,
#' required columns, and proper relationships between them. Checks active
#' phase durations supplied in either input table.
#'
#' @param cohort_level_data data.table. Non-demographic cohort-level data.
#' @param herd_level_data data.table. Herd-level data with one row per herd.
#'
#' @noRd
validate_run_nondemographic_herd_module_inputs <- function(
    cohort_level_data,
    herd_level_data
) {
  if (!validation_enabled()) return(invisible(NULL))
  check_data_table(cohort_level_data, "cohort_level_data", herd_level_data)
  check_data_table(herd_level_data, "herd_level_data", cohort_level_data)

  required_cohort_cols <- c(
    "herd_id", "cohort_short", "nondemo_productive_phase_id", "death_rate"
  )
  annual_entrant_cols <- c("cohort_stock_fem_annual_nondemo", "cohort_stock_mal_annual_nondemo")
  required_herd_cols <- c(
    "herd_id",
    annual_entrant_cols,
    "rest_between_nondemo_cycles_duration"
  )

  check_required_columns(cohort_level_data, required_cohort_cols, "cohort_level_data",
                         cohort_level_data$herd_id %||% herd_level_data$herd_id)
  check_required_columns(herd_level_data, required_herd_cols, "herd_level_data",
                         herd_level_data$herd_id %||% cohort_level_data$herd_id)

  numeric_herd_cols <- c(
    annual_entrant_cols,
    "rest_between_nondemo_cycles_duration"
  )

  if (!is.numeric(cohort_level_data$death_rate)) {
    cli::cli_abort("{.arg cohort_level_data$death_rate} must be numeric.{herd_suffix(cohort_level_data$herd_id)}")
  }

  for (col_name in numeric_herd_cols) {
    if (!is.numeric(herd_level_data[[col_name]])) {
      cli::cli_abort("{.arg herd_level_data${col_name}} must be numeric.{herd_suffix(herd_level_data$herd_id)}")
    }
  }

  validate_cohort_short_values(
    cohort_level_data$cohort_short,
    data_arg = "cohort_level_data", herd_ids = cohort_level_data$herd_id
  )
  invalid_nondemographic_cohorts <- setdiff(
    unique(cohort_level_data$cohort_short),
    c("FN", "MN")
  )
  if (length(invalid_nondemographic_cohorts) > 0) {
    cli::cli_abort(
      "Invalid {.var cohort_short} values in {.arg cohort_level_data}: {.val {invalid_nondemographic_cohorts}}.
      Non-demographic inputs must use only {.val {c('FN', 'MN')}}.{validation_rows(cohort_level_data[cohort_short %in% invalid_nondemographic_cohorts])}"
    )
  }
  check_nondemographic_phase_completeness(
    cohort_level_data,
    data_arg = "cohort_level_data"
  )

  check_herd_id_unique(herd_level_data, "herd_level_data")
  check_herd_id_consistency(
    cohort_level_data,
    herd_level_data,
    "cohort_level_data",
    "herd_level_data"
  )
  herd_labels <- parameter_row_labels(herd_level_data)
  for (col_name in numeric_herd_cols) {
    values <- stats::setNames(herd_level_data[[col_name]], herd_labels)
    validate_param_range(values[!is.na(values)], col_name)
  }

  supplied <- intersect(
    c(
      "phase1_nondemo_fem_duration_days", "phase2_nondemo_fem_duration_days",
      "phase1_nondemo_mal_duration_days", "phase2_nondemo_mal_duration_days"
    ),
    names(herd_level_data)
  )
  if (!length(supplied)) {
    check_required_columns(cohort_level_data, "cohort_duration_days", "cohort_level_data")
    validate_nondemographic_cohort_durations(cohort_level_data)
    return(invisible(NULL))
  }

  for (column in supplied) {
    values <- herd_level_data[[column]]
    if (!is.numeric(values) && any(!is.na(values))) {
      cli::cli_abort("{.arg herd_level_data${column}} must be numeric.{herd_suffix(herd_level_data$herd_id[!is.na(values)])}")
    }
  }
  durations <- cohort_level_data[["cohort_duration_days"]]
  if (!is.null(durations) && !is.numeric(durations) && any(!is.na(durations))) {
    cli::cli_abort("{.arg cohort_duration_days} must be numeric.{validation_rows(cohort_level_data, which(!is.na(durations)))}")
  }
  cohorts <- cohort_level_data[, .(herd_id, cohort_short, nondemo_productive_phase_id)]
  check_nondemographic_phase2_rows(cohorts, herd_level_data)

  herd_durations <- do.call(assign_nondemographic_phase_durations, c(
    list(
      cohort_short = cohorts$cohort_short,
      nondemo_productive_phase_id = cohorts$nondemo_productive_phase_id,
      cohort_duration_days = rep(NA_real_, nrow(cohorts))
    ),
    get_optional_parameters(herd_level_data, supplied, cohorts)
  ))
  durations <- as.numeric(durations %||% rep(NA_real_, nrow(cohorts)))
  data.table::set(cohorts, j = "cohort_duration_days",
                  value = data.table::fcoalesce(herd_durations, durations))
  zero_herd_phase2 <- cohorts$nondemo_productive_phase_id %in% 2 & herd_durations %in% 0
  validate_nondemographic_cohort_durations(cohorts[!zero_herd_phase2])

  mismatched <- which(herd_durations != durations)
  if (length(mismatched)) {
    keys <- cohorts[mismatched, .(herd_id, cohort_short, nondemo_productive_phase_id)]
    details <- sprintf(
      "%s (herd-level %s days, cohort-level %s days)",
      format_missing_row_keys(keys), herd_durations[mismatched], durations[mismatched]
    )
    cli::cli_warn(c(
      "Herd-level phase durations differ from {.var cohort_duration_days}.",
      "i" = "Using the herd-level values for {.val {details}}."
    ))
  }
}

#' Require a matching cohort row for a positive herd-level phase 2 duration
#' @noRd
check_nondemographic_phase2_rows <- function(cohorts, herd_level_data) {
  phase1 <- cohorts[nondemo_productive_phase_id %in% 1, .(herd_id, cohort_short)]
  phase2 <- cohorts[nondemo_productive_phase_id %in% 2, .(herd_id, cohort_short)]
  missing <- phase1[!phase2, on = .(herd_id, cohort_short)]
  if (!nrow(missing)) return(invisible(NULL))

  parameters <- get_optional_parameters(
    herd_level_data,
    c("phase2_nondemo_fem_duration_days", "phase2_nondemo_mal_duration_days"),
    missing
  )
  days <- ifelse(
    missing$cohort_short == "FN",
    parameters$phase2_nondemo_fem_duration_days,
    parameters$phase2_nondemo_mal_duration_days
  )
  missing <- missing[which(days > 0)]
  if (nrow(missing)) {
    missing[, nondemo_productive_phase_id := 2]
    labels <- format_missing_row_keys(missing)
    cli::cli_abort(c(
      "A positive herd-level phase 2 duration requires a phase 2 cohort row.",
      "x" = "Missing rows for {.val {labels}}.",
      "i" = "Add the phase 2 row or set its herd-level duration to {.val 0}."
    ))
  }
}

#' Validate durations supplied by the cohort table for non-demographic phases
#' @noRd
validate_nondemographic_cohort_durations <- function(cohort_level_data) {
  keys <- cohort_level_data[, .(herd_id, cohort_short, nondemo_productive_phase_id)]
  durations <- stats::setNames(cohort_level_data$cohort_duration_days, format_missing_row_keys(keys))
  cohorts <- cohort_level_data$cohort_short
  for (cohort in unique(cohorts)) {
    validate_param_range(
      durations[cohorts == cohort], "cohort_duration_days",
      cohort_filter = cohort, input_layout_filter = "nondemographic"
    )
  }
}
