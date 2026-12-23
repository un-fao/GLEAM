#' Validate inputs for run_aggregation_module
#'
#' Validates that cohort_level_data and allocation_herd_long have the expected
#' structure, required columns, and consistent herd_id linkage.
#'
#' @param cohort_level_data data.table. Cohort-level data with calculated variables.
#' @param allocation_herd_long data.table. Herd-level allocation shares in long format.
#' @param simulation_duration Numeric. Length of the assessment period (days).
#' @param global_warming_potential_set Character. GWP-100 option for CO2eq conversion.
#'
#' @noRd
validate_run_aggregation_module_inputs <- function(
    cohort_level_data,
    allocation_herd_long,
    simulation_duration,
    global_warming_potential_set
) {
  if (!validation_enabled()) return(invisible(NULL))
  # --- Basic type and structure checks ----------------------------------------
  check_data_table(cohort_level_data, "cohort_level_data", allocation_herd_long)
  check_data_table(allocation_herd_long, "allocation_herd_long", cohort_level_data)

  # --- Required columns: cohort level -----------------------------------------
  required_cohort_cols <- c("herd_id", "species_short", "cohort_short", "cohort_stock_size")
  check_module_input_columns(
    cohort_level_data, required_cohort_cols, "cohort_level_data", "aggregation", cohort_level_data
  )

  # --- Required columns: allocation ------------------------------------------
  required_allocation_cols <- c(
    "herd_id", "species_short", "variable_name",
    "commodity_name", "allocation_share"
  )
  check_required_columns(allocation_herd_long, required_allocation_cols, "allocation_herd_long",
                         allocation_herd_long$herd_id %||% cohort_level_data$herd_id)

  # --- simulation_duration validation -----------------------------------------
  if (!is.numeric(simulation_duration) || length(simulation_duration) != 1L || is.na(simulation_duration)) {
    cli::cli_abort("{.arg simulation_duration} must be a single numeric value.")
  }
  if (simulation_duration <= 0) {
    cli::cli_abort("{.arg simulation_duration} must be positive (days).")
  }

  # --- global_warming_potential_set validation ------------------------------
  valid_gwp <- c(
    "AR6", "AR5_excluding_carbon_feedback", "AR5_including_carbon_feedback", "AR4"
  )
  if (!is.character(global_warming_potential_set) || length(global_warming_potential_set) != 1L) {
    cli::cli_abort("{.arg global_warming_potential_set} must be a single character value.")
  }
  if (!global_warming_potential_set %in% valid_gwp) {
    cli::cli_abort(
      "{.arg global_warming_potential_set} must be one of: {.val {valid_gwp}}"
    )
  }

  # --- allocation_share bounds ------------------------------------------------
  invalid <- which(allocation_herd_long$allocation_share < 0 | allocation_herd_long$allocation_share > 1)
  if (length(invalid)) {
    cli::cli_abort(
      "{.var allocation_share} in {.arg allocation_herd_long} must be between 0 and 1.{validation_rows(allocation_herd_long, invalid)}"
    )
  }

  # --- Build cohort (herd_id, species_short) set for cross-validation ----------
  cohort_herd_species <- unique(cohort_level_data[, .(herd_id, species_short)])
  allocation_herd_species <- unique(allocation_herd_long[, .(herd_id, species_short)])

  # --- Cross-table: cohort herd_ids in allocation ----------------------------
  cohort_herd_ids <- unique(cohort_level_data$herd_id)
  allocation_herd_ids <- unique(allocation_herd_long$herd_id)

  missing_in_allocation <- setdiff(cohort_herd_ids, allocation_herd_ids)
  if (length(missing_in_allocation) > 0) {
    cli::cli_abort(
      "Herd IDs in {.arg cohort_level_data} not found in {.arg allocation_herd_long}: {.val {missing_in_allocation}}"
    )
  }

  missing_in_cohort <- setdiff(allocation_herd_ids, cohort_herd_ids)
  if (length(missing_in_cohort) > 0) {
    cli::cli_abort(
      "Herd IDs in {.arg allocation_herd_long} not found in {.arg cohort_level_data}: {.val {missing_in_cohort}}"
    )
  }

  # --- Cross-table: (herd_id, species_short) coverage -----------------------
  # Every cohort herd × species must have allocation entries
  cohort_keys <- cohort_herd_species[, paste(herd_id, species_short, sep = "|")]
  allocation_keys <- allocation_herd_species[, paste(herd_id, species_short, sep = "|")]
  missing_keys <- setdiff(cohort_keys, allocation_keys)
  if (length(missing_keys) > 0) {
    cli::cli_abort(
      "Some (herd_id, species_short) combinations in {.arg cohort_level_data} have no
      entries in {.arg allocation_herd_long}: {.val {missing_keys}}"
    )
  }

  # --- Valid cohort_short values ----------------------------------------------
  validate_cohort_short_values(cohort_level_data$cohort_short, data_arg = "cohort_level_data", herd_ids = cohort_level_data$herd_id)

  # --- cohort_stock_size non-negative ----------------------------------------
  invalid <- which(cohort_level_data$cohort_stock_size < 0)
  if (length(invalid)) {
    cli::cli_abort(
      "{.var cohort_stock_size} in {.arg cohort_level_data} must be non-negative.{validation_rows(cohort_level_data, invalid)}"
    )
  }
  check_cohort_uniqueness(cohort_level_data, "cohort_level_data")

}
