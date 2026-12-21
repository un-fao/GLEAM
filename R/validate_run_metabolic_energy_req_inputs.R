#' Validate inputs for run_metabolic_energy_req_module
#'
#' Validates that cohort_level_data and herd_level_data have the correct structure,
#' required columns, valid cohort and species_short values, and consistent herd_id linkage.
#'
#' @param cohort_level_data data.table. Cohort-level inputs (one row per herd-cohort).
#' @param herd_level_data data.table. Herd-level inputs (one row per herd).
#'
#' @noRd
validate_run_metabolic_energy_req_module_inputs <- function(
    cohort_level_data,
    herd_level_data
) {
  if (!validation_enabled()) {
    normalize_optional_is_egg_producing_column(cohort_level_data)
    return(invisible(NULL))
  }
  # --- Basic type and structure checks ----------------------------------------
  # Ensure inputs are data.tables with at least one row
  check_data_table(cohort_level_data, "cohort_level_data", herd_level_data)
  check_data_table(herd_level_data, "herd_level_data", cohort_level_data)

  # --- Required columns -------------------------------------------------------
  # Verify all module-specific columns are present
  required_cohort_cols <- c(
    "herd_id", "cohort_short",
    "live_weight_cohort_average", "offtake_rate",
    "low_activity_fraction", "high_activity_fraction",
    "live_weight_cohort_initial", "live_weight_cohort_final", "live_weight_mature_stage",
    "daily_weight_gain", "cohort_duration_days",
    "ration_digestibility_fraction", "ration_gross_energy", "ration_metabolizable_energy"
  )
  required_herd_cols <- c("herd_id", "species_short")
  if (any(cohort_level_data$cohort_short %in% gleam_cohorts_demographic)) {
    required_herd_cols <- c(
      required_herd_cols,
      "age_first_parturition", "lactating_females_fraction", "milk_yield_day", "milk_fat_fraction",
      "non_productive_duration", "pregnancy_duration", "offspring_per_reproductive_event", "death_rate_juvenile",
      "live_weight_at_birth", "live_weight_at_weaning",
      "lactation_duration", "reproductive_rate",
      "draught_work_hours_female", "draught_work_hours_male",
      "draught_fraction_female", "draught_fraction_male", "fibre_yield_year"
    )
  }

  check_module_input_columns(
    cohort_level_data, required_cohort_cols, "cohort_level_data",
    "metabolic_energy", cohort_level_data, herd_level_data
  )
  normalize_optional_is_egg_producing_column(cohort_level_data)
  check_module_input_columns(
    herd_level_data, required_herd_cols, "herd_level_data",
    "metabolic_energy", cohort_level_data, herd_level_data
  )

  # --- Cohort: valid, unique requested cohorts -----------------
  # Must use valid GLEAM cohort codes; each requested herd/cohort must be unique
  validate_cohort_short_values(cohort_level_data$cohort_short, data_arg = "cohort_level_data", herd_ids = cohort_level_data$herd_id)
  check_cohort_uniqueness(cohort_level_data, "cohort_level_data")

  # --- Herd: one row per herd_id, valid species_short -------------------------
  check_herd_id_unique(herd_level_data, "herd_level_data")
  validate_species_short_values(herd_level_data$species_short, data_arg = "herd_level_data", herd_ids = herd_level_data$herd_id)

  # --- Cross-table: same herd_id set ------------------------------------------
  check_herd_id_consistency(
    cohort_level_data, herd_level_data,
    "cohort_level_data", "herd_level_data"
  )

  # A zero-energy ingredient is allowed. Check the complete ration before
  # dividing by digestibility or energy density in the energy calculations.
  species <- herd_level_data$species_short[match(cohort_level_data$herd_id, herd_level_data$herd_id)]
  ruminant <- species %in% gleam_species_ruminants
  zero_input <- data.table::fcase(
    ruminant & cohort_level_data$ration_gross_energy == 0, "ration_gross_energy",
    ruminant & cohort_level_data$ration_digestibility_fraction == 0, "ration_digestibility_fraction",
    !ruminant & cohort_level_data$ration_metabolizable_energy == 0, "ration_metabolizable_energy"
  )
  row <- match(TRUE, !is.na(zero_input))
  if (!is.na(row)) {
    label <- validation_rows(cohort_level_data, row)
    cli::cli_abort(c(
      "Cannot calculate ration intake because {.arg {zero_input[row]}} is zero for {species[row]}.{label}",
      "i" = "Check the feed energy values and ration shares for this cohort."
    ))
  }

  # --- Module-specific: numeric consistency (cohort-level) --------------------
  # low_activity_fraction + high_activity_fraction >= 0 and <= 1 per row
  check_numeric_column(cohort_level_data, "low_activity_fraction")
  check_numeric_column(cohort_level_data, "high_activity_fraction")
  activity_sum <- cohort_level_data$low_activity_fraction + cohort_level_data$high_activity_fraction
  bad_activity_high <- which(activity_sum > 1)
  bad_activity_low <- which(activity_sum < 0)
  if (length(bad_activity_high)) {
    cli::cli_abort(
      "{.field low_activity_fraction} + {.field high_activity_fraction} must be <= 1.{validation_rows(cohort_level_data, bad_activity_high)}"
    )
  }
  if (length(bad_activity_low)) {
    cli::cli_abort(
      "{.field low_activity_fraction} + {.field high_activity_fraction} must be >= 0.{validation_rows(cohort_level_data, bad_activity_low)}"
    )
  }

  # Preserve the existing complete-case condition for the three weight inputs.
  context <- get_parameter_context(cohort_level_data, herd_level_data)
  complete_weights <- cohort_level_data[
    !is.na(live_weight_cohort_initial) & !is.na(live_weight_cohort_average) & !is.na(live_weight_cohort_final)
  ]
  check_contextual_parameter_ranges(complete_weights, context, "run_metabolic_energy_req_module")
  check_contextual_parameter_ranges(herd_level_data, context, "run_metabolic_energy_req_module")
}
