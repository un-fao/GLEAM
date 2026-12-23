#' Validate inputs for run_all_herd_module
#'
#' @param cohort_level_data Optional cohort-level data.
#' @param herd_level_data Herd-level data.
#' @param run_demographic Logical switch for the demographic module.
#' @param run_nondemographic Logical switch for the non-demographic module.
#'
#' @noRd
validate_run_all_herd_module_inputs <- function(
    cohort_level_data,
    herd_level_data,
    run_demographic,
    run_nondemographic
) {
  if (!validation_enabled()) return(invisible(NULL))
  if (!is.logical(run_demographic) || length(run_demographic) != 1L || is.na(run_demographic)) {
    cli::cli_abort("{.arg run_demographic} must be a single logical value (TRUE or FALSE).")
  }
  if (!is.logical(run_nondemographic) || length(run_nondemographic) != 1L || is.na(run_nondemographic)) {
    cli::cli_abort("{.arg run_nondemographic} must be a single logical value (TRUE or FALSE).")
  }

  if (!isTRUE(run_demographic) && !isTRUE(run_nondemographic)) {
    cli::cli_abort(
      "At least one of {.arg run_demographic} or {.arg run_nondemographic} must be {.val TRUE}."
    )
  }

  check_data_table(herd_level_data, "herd_level_data", cohort_level_data)
  if (!isTRUE(run_demographic) && isTRUE(run_nondemographic) &&
      "herd_size_total" %in% names(herd_level_data)) {
    validate_param_range(
      stats::setNames(herd_level_data$herd_size_total, parameter_row_labels(herd_level_data)),
      "herd_size_total"
    )
  }

  if (is.null(cohort_level_data)) {
    cli::cli_abort("{.arg cohort_level_data} must be provided.{herd_suffix(herd_level_data$herd_id)}")
  }
  check_data_table(cohort_level_data, "cohort_level_data", herd_level_data)

  if (!"cohort_short" %in% names(cohort_level_data)) {
    ids <- cohort_level_data$herd_id %||% herd_level_data$herd_id
    cli::cli_abort("{.arg cohort_level_data} must contain {.var cohort_short}.{herd_suffix(ids)}")
  }

  cohort_level_data_demographic <- cohort_level_data[
    !is.na(cohort_short) & cohort_short %in% gleam_cohorts_demographic
  ]
  cohort_level_data_nondemographic <- cohort_level_data[
    !is.na(cohort_short) & cohort_short %in% c("FN", "MN")
  ]

  if (isTRUE(run_demographic) && nrow(cohort_level_data_demographic) == 0L) {
    cli::cli_abort(
      "{.arg run_demographic = TRUE} requires demographic rows in {.arg cohort_level_data}.{herd_suffix(herd_level_data$herd_id)}"
    )
  }

  if (!isTRUE(run_nondemographic) && nrow(cohort_level_data_nondemographic) > 0L) {
    cli::cli_warn(
      "Non-demographic rows ({.val FN}/{.val MN}) in {.arg cohort_level_data}
      are ignored because {.arg run_nondemographic = FALSE}."
    )
  }

  if (isTRUE(run_nondemographic) && nrow(cohort_level_data_nondemographic) == 0L) {
    cli::cli_warn(
      "run_nondemographic=TRUE but no non-demographic rows were found in cohort_level_data."
    )
  }
}
