#' Validate inputs for run_ration_quality_module
#'
#' Validates that rations_share and feed_params have the expected structure,
#' required columns, and consistent identifiers.
#'
#' @param rations_share data.table. Feed shares per cohort.
#' @param feed_params data.table. Nutrient parameters for feed items.
#'
#' @noRd
validate_run_ration_quality_module_inputs <- function(
    rations_share,
    feed_params
) {
  if (!validation_enabled()) return(invisible(NULL))
  # --- Basic type and structure checks ----------------------------------------
  if (!data.table::is.data.table(rations_share)) {
    cli::cli_abort("{.arg rations_share} must be a data.table.")
  }
  if (!data.table::is.data.table(feed_params)) {
    cli::cli_abort("{.arg feed_params} must be a data.table.")
  }

  if (nrow(rations_share) == 0) {
    cli::cli_abort("{.arg rations_share} must contain at least one row.")
  }
  if (nrow(feed_params) == 0) {
    cli::cli_abort("{.arg feed_params} must contain at least one row.")
  }

  # --- Required columns validation --------------------------------------------
  required_rations_cols <- c(
    "herd_id", "species_short", "feed_id", "cohort_short",
    "feed_ration_fraction"
  )
  required_feed_cols <- c(
    "feed_id", "feed_gross_energy",
    "feed_digestible_energy_ruminant", "feed_digestible_energy_pigs",
    "feed_metabolizable_energy_ruminant", "feed_metabolizable_energy_pigs",
    "feed_metabolizable_energy_chicken", "feed_nitrogen_content",
    "feed_urinary_energy_ruminant", "feed_urinary_energy_pigs",
    "feed_ash"
  )

  check_module_input_columns(
    rations_share, required_rations_cols, "rations_share", "ration_quality",
    rations_share, input_table_filter = "feed_rations"
  )
  check_module_input_columns(
    feed_params, required_feed_cols, "feed_params", "ration_quality", rations_share
  )
  used_feed_params <- feed_params[feed_id %in% rations_share$feed_id]
  validate_param_range(
    stats::setNames(used_feed_params$feed_gross_energy, used_feed_params$feed_id),
    "feed_gross_energy"
  )
  validate_parameter_relations(as.list(used_feed_params), "calc_feed_digestibility_fraction")

  # --- Ration share consistency ------------------------------------------------
  ration_group_cols <- c("herd_id", "species_short", "cohort_short")
  if ("nondemo_productive_phase_id" %in% names(rations_share)) {
    ration_group_cols <- c(ration_group_cols, "nondemo_productive_phase_id")
  }

  ration_sums <- rations_share[
    ,
    .(feed_ration_sum = sum(feed_ration_fraction)),
    by = ration_group_cols
  ]
  invalid_ration_sums <- ration_sums[abs(feed_ration_sum - 1) > 1e-6]
  if (nrow(invalid_ration_sums) > 0) {
    cli::cli_abort(
      "Feed rations must sum to 1 within each herd_id, species_short, cohort_short, and nondemo_productive_phase_id when provided."
    )
  }

  # --- Feed parameter integrity checks ----------------------------------------
  if (anyDuplicated(feed_params$feed_id) > 0) {
    cli::cli_abort("{.arg feed_params$feed_id} must be unique.")
  }
  # nor for the rations_share table (by herd_id, species_short, cohort_short)
  ration_unique_cols <- c(ration_group_cols, "feed_id")
  if (anyDuplicated(rations_share[, ..ration_unique_cols]) > 0) {
    cli::cli_abort(
      "{.arg rations_share$feed_id} must be unique within each herd_id, species_short, cohort_short, and nondemo_productive_phase_id combination when nondemo_productive_phase_id is provided."
    )
  }
}
