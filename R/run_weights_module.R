#' Run Weights Module Pipeline
#'
#' Calculates cohort-level live weight metrics by combining cohort-level inputs with
#' herd-level biological parameters. The function appends cohort weights
#' (initial, potential final, slaughter), then derives average and final live
#' weights accounting for offtake, and finally computes average daily live weight
#' gain over each cohort stage.
#'
#' @param cohort_level_data A \code{data.table} in long format with one row per
#'   herd and cohort, with one row per productive phase for \code{FN} and
#'   \code{MN}. Must include:
#'   \describe{
#'     \item{herd_id}{Character. Unique identifier for the herd, repeated for each cohort belonging to the same herd.}
#'     \item{cohort_short}{Character. Sex-specific cohort code describing the age and/or
#'       the production stage of the animals. Supported values include:
#'       \itemize{
#'         \item \code{FA}: adult females (from age at first parturition)
#'         \item \code{FS}: sub-adult females (from weaning to age at first parturition)
#'         \item \code{FJ}: juvenile females (from birth to weaning)
#'         \item \code{MA}: adult males (from age at first breeding)
#'         \item \code{MS}: sub-adult males (from weaning to age at first breeding)
#'         \item \code{MJ}: juvenile males (from birth to weaning)
#'         \item \code{FN}: non-demographic females
#'         \item \code{MN}: non-demographic males
#'       }}
#'     \item{cohort_duration_days}{Numeric. Amount of time that each animal spends in a specific cohort (days). For \code{CHK}, suggested value for \code{FJ} and \code{MJ} cohorts: 3 days.
#'       For \code{FN} and \code{MN}, supply the duration on each productive
#'       phase row. Omit the phase 2 row for a one-phase cycle.}
#'     \item{offtake_rate}{Numeric. Annual proportion of animals removed from the herd for each sex-age cohort (fraction).}
#'     \item{nondemo_productive_phase_id}{Numeric. Productive phase identifier for
#'     non-demographic cohorts (\code{FN}, \code{MN}). Takes value \code{1} for phase 1
#'     and optionally \code{2} for phase 2. Required for \code{FN} and \code{MN}.
#'     Demographic cohorts use \code{NA}.}
#'   }
#' @param herd_level_data A \code{data.table} with one row per herd. Include
#'   \code{herd_id} and the weights required by the requested cohorts:
#'   \itemize{
#'     \item \code{herd_id} Character. Unique identifier for the herd.
#'     \item \code{species_short} Character. Code identifying the livestock species.
#'       Supported values include:
#'       \itemize{
#'         \item \code{PGS}: pigs
#'         \item \code{CML}: camels
#'         \item \code{CTL}: cattle
#'         \item \code{BFL}: buffalo
#'         \item \code{SHP}: sheep
#'         \item \code{GTS}: goats
#'         \item \code{CHK}: chickens
#'       }
#'     \item \code{live_weight_female_adult} Numeric. Live weight of adult females (kg), required when female demographic cohorts (\code{FJ}, \code{FS}, \code{FA}) are present.
#'     \item \code{live_weight_male_adult} Numeric. Live weight of adult males (kg), required when male demographic cohorts (\code{MJ}, \code{MS}, \code{MA}) are present.
#'     \item \code{live_weight_at_birth} Numeric. Live weight of the animal at birth (kg), required when juvenile demographic cohorts (\code{FJ}, \code{MJ}) are present.
#'     \item \code{live_weight_at_weaning} Numeric. Live weight of the animal at weaning (kg), required when juvenile demographic cohorts (\code{FJ}, \code{MJ}) are present. This input is unused for \code{CHK}.
#'     \item \code{live_weight_female_at_slaughter} Numeric. Slaughter weight of female sub-adult animals (kg), required when \code{FS} is present.
#'     \item \code{live_weight_male_at_slaughter} Numeric. Slaughter weight of male sub-adult animals (kg), required when \code{MS} is present.
#'     \item \code{live_weight_female_nondemographic_start} Numeric. Live weight at the beginning of the female non-demographic cycle (kg), when \code{FN} is present.
#'     \item \code{live_weight_female_nondemographic_end} Numeric. Live weight at the end of the female non-demographic cycle (kg), when \code{FN} is present.
#'     \item \code{live_weight_male_nondemographic_start} Numeric. Live weight at the beginning of the male non-demographic cycle (kg), when \code{MN} is present.
#'     \item \code{live_weight_male_nondemographic_end} Numeric. Live weight at the end of the male non-demographic cycle (kg), when \code{MN} is present.
#'   }
#' @param show_indicator Logical. Whether to display progress indicators during calculations.
#'   Defaults to \code{TRUE}.
#'
#' @param validate_inputs Controls input validation (default \code{TRUE}).
#'   Set to \code{FALSE} to skip input validation. This is not recommended,
#'   except for large datasets or repeated runs using inputs that have already
#'   been validated. A warning is issued when validation is disabled. Invalid
#'   inputs may lead to incorrect results or calculation errors.
#'
#' @return A named list with two \code{data.table}s:
#'   \describe{
#'     \item{cohort_level_results}{The input \code{cohort_level_data} with these
#'       additional columns:
#'       \describe{
#'         \item{live_weight_mature_stage}{Numeric. Mature (adult) live weight that the animal can attain under given biological and management conditions (kg).}
#'         \item{live_weight_cohort_initial}{Numeric. Live weight at the beginning of the cohort stage (kg).}
#'         \item{live_weight_cohort_potential_final}{Numeric. Potential final live weight attainable at the end of the cohort stage in the absence of offtake (kg). (For juveniles: equals weaning weight; For subadults: equals adult live weight; For adults: equals adult live weight)}
#'         \item{live_weight_cohort_at_slaughter}{Numeric. Live weight at slaughter for animals removed from the cohort (kg).}
#'         \item{live_weight_cohort_average}{Numeric. Average live weight over the cohort stage. Computed by accounting for the share of offtaken animals within the cohort, using their slaughter weight, and the potential final weight of animals that remain in the cohort (kg).}
#'         \item{live_weight_cohort_final}{Numeric. Live weight at the end of the cohort stage, accounting for both surviving and offtaken animals. Computed as a weighted average of the potential final weight of surviving animals and the slaughter weight of offtaken animals, based on the offtake rate (kg).}
#'         \item{daily_weight_gain}{Numeric. Average live weight gain of the cohort over the cohort stage (kg/head/day).}
#'       }}
#'     \item{herd_level_results}{A copy of the input \code{herd_level_data}.}
#'   }
#'
#'
#' @details
#' Supply \code{species_short} in either input table.
#'
#' This function represents the intermediate module of the Global Livestock Environmental
#' Assessment Model (GLEAM) computational pipeline [run_gleam()] to estimate animals' live
#' weight and is composed of the following steps:
#'
#' \enumerate{
#'   \item \strong{Cohort-stage weight assignment} using \code{\link{calc_cohort_weights}}.
#'     Herd-level biological parameters are matched to each cohort row by
#'     \code{herd_id} via \code{data.table} joins. For non-demographic cohorts
#'     (\code{FN}, \code{MN}), the function uses
#'     \code{nondemo_productive_phase_id} and \code{cohort_duration_days}
#'     with herd-level start and end live weights to interpolate the weights
#'     for each productive phase.
#'
#'   \item \strong{Calculation of average and final live weights (accounting for offtake)} using
#'     \code{\link{calc_avg_weights}}. For non-demographic cohorts,
#'     \code{offtake_rate} is ignored and the final weight equals the
#'     phase-specific potential final weight.
#'
#'   \item \strong{Calculation of average daily live weight gain} using
#'     \code{\link{calc_daily_weight_gain}} for demographic cohorts and the
#'     interpolation slope for non-demographic cohorts.
#' }
#'
#'
#' @seealso
#' \code{\link{check_required_parameter}},
#' \code{\link{run_gleam}},
#' \code{\link{calc_cohort_weights}},
#' \code{\link{calc_avg_weights}},
#' \code{\link{calc_daily_weight_gain}},
#'
#' @examples
#' \donttest{
#' # Load weights inputs (cohort and herd-level)
#' weights_chrt_dt <- data.table::fread(system.file(
#'   "extdata/run_modules_examples/weights_input_chrt_data.csv",
#'   package = "gleam"
#' ))
#' weights_hrd_dt <- data.table::fread(system.file(
#'   "extdata/run_modules_examples/weights_input_hrd_data.csv",
#'   package = "gleam"
#' ))
#'
#' # Run weight calculations
#' results <- run_weights_module(
#'   cohort_level_data = weights_chrt_dt,
#'   herd_level_data = weights_hrd_dt
#' )
#' }
#'
#' @export
#'
#' @importFrom data.table := .I
run_weights_module <- function(
    cohort_level_data,
    herd_level_data,
    show_indicator = TRUE,
    validate_inputs = TRUE
) {
  restore_validation <- setup_validation(validate_inputs)
  on.exit(restore_validation(), add = TRUE)

  # --- Step 1: Validate Inputs -----------------------------------------------
  validate_run_weights_module_inputs(cohort_level_data, herd_level_data)

  # Show progress indicator if requested
  if (show_indicator) {
    cli::cli_status("\U1F552 Calculating cohort weights, please wait\U2026")
  }

  # --- Step 2: Create working copies -----------------------------------------
  cohort_level_data <- data.table::copy(cohort_level_data)
  herd_level_data <- data.table::copy(herd_level_data)
  cohort_species <- if ("species_short" %in% names(cohort_level_data)) {
    cohort_level_data$species_short
  } else {
    get_optional_parameters(herd_level_data, "species_short", cohort_level_data)$species_short
  }

  # Validation requires the columns used by the cohorts present. Fill unused
  # weight columns so the shared scalar calculation can receive numeric NA.
  optional_herd_cols <- c(
    "live_weight_female_adult",
    "live_weight_male_adult",
    "live_weight_at_birth",
    "live_weight_at_weaning",
    "live_weight_female_at_slaughter",
    "live_weight_male_at_slaughter",
    "live_weight_female_nondemographic_start",
    "live_weight_male_nondemographic_start",
    "live_weight_female_nondemographic_end",
    "live_weight_male_nondemographic_end"
  )
  herd_parameters <- get_optional_parameters(herd_level_data, optional_herd_cols, cohort_level_data)

  if (!"nondemo_productive_phase_id" %in% names(cohort_level_data) &&
      "species_short" %in% names(herd_level_data)) {
    cohort_level_data[, nondemo_productive_phase_id := NA_real_]
  }
  cohort_phases <- get_optional_parameters(cohort_level_data, "nondemo_productive_phase_id")
  nondemographic <- cohort_level_data$cohort_short %in% c("FN", "MN")
  phase1_days <- phase2_days <- rep(NA_real_, nrow(cohort_level_data))
  if (any(nondemographic)) {
    # Both phases use the durations from their own herd and cohort.
    phase_days <- cohort_level_data[
      nondemographic,
      .(
        row = .I,
        phase1_days = sum(as.numeric(cohort_duration_days[nondemo_productive_phase_id %in% 1])),
        phase2_days = sum(as.numeric(cohort_duration_days[nondemo_productive_phase_id %in% 2]))
      ),
      by = .(herd_id, cohort_short)
    ]
    phase1_days[phase_days$row] <- phase_days$phase1_days
    phase2_days[phase_days$row] <- phase_days$phase2_days
  }

  # --- Step 3: Calculate Cohort Weights --------------------------------------
  weight_columns <- c(
    "live_weight_mature_stage",
    "live_weight_cohort_initial",
    "live_weight_cohort_potential_final",
    "live_weight_cohort_at_slaughter"
  )
  # Store fractional weights even when the first cohort returns integers.
  cohort_level_data[, (weight_columns) := rep(NA_real_, .N)]
  cohort_level_data[
    ,
    (weight_columns) := with_herd_context(cohort_level_data, .I, calc_cohort_weights(
      species_short = cohort_species[.I],
      cohort_short = cohort_short,
      nondemo_productive_phase_id = cohort_phases$nondemo_productive_phase_id[.I],
      live_weight_female_adult = herd_parameters$live_weight_female_adult[.I],
      live_weight_male_adult = herd_parameters$live_weight_male_adult[.I],
      live_weight_at_birth = herd_parameters$live_weight_at_birth[.I],
      live_weight_female_at_slaughter = herd_parameters$live_weight_female_at_slaughter[.I],
      live_weight_male_at_slaughter = herd_parameters$live_weight_male_at_slaughter[.I],
      live_weight_at_weaning = herd_parameters$live_weight_at_weaning[.I],
      live_weight_female_nondemographic_start = herd_parameters$live_weight_female_nondemographic_start[.I],
      live_weight_male_nondemographic_start = herd_parameters$live_weight_male_nondemographic_start[.I],
      live_weight_female_nondemographic_end = herd_parameters$live_weight_female_nondemographic_end[.I],
      live_weight_male_nondemographic_end = herd_parameters$live_weight_male_nondemographic_end[.I],
      phase1_nondemo_fem_duration_days = if (cohort_short == "FN") phase1_days[.I] else NA_real_,
      phase2_nondemo_fem_duration_days = if (cohort_short == "FN") phase2_days[.I] else NA_real_,
      phase1_nondemo_mal_duration_days = if (cohort_short == "MN") phase1_days[.I] else NA_real_,
      phase2_nondemo_mal_duration_days = if (cohort_short == "MN") phase2_days[.I] else NA_real_
    )),
    by = .I
  ]

  # --- Step 4: Calculate Average and Final Weights ---------------------------
  cohort_level_data[
    ,
    c(
      "live_weight_cohort_average",
      "live_weight_cohort_final"
    ) := with_herd_context(cohort_level_data, .I, calc_avg_weights(
      cohort_short = cohort_short,
      live_weight_cohort_initial = live_weight_cohort_initial,
      live_weight_cohort_potential_final = live_weight_cohort_potential_final,
      live_weight_cohort_at_slaughter = live_weight_cohort_at_slaughter,
      offtake_rate = offtake_rate
    )),
    by = .I
  ]

  # --- Step 5: Calculate Daily Weight Gain -----------------------------------
  cohort_level_data[, daily_weight_gain := rep(NA_real_, .N)]
  cohort_level_data[
    ,
    daily_weight_gain := with_herd_context(cohort_level_data, .I, {
      if (nondemographic[.I]) {
        start_weight <- switch(
          cohort_short,
          FN = herd_parameters$live_weight_female_nondemographic_start[.I],
          MN = herd_parameters$live_weight_male_nondemographic_start[.I]
        )
        productive_days <- phase1_days[.I] + phase2_days[.I]
        # Use the interpolation slope directly to avoid rounding at the gain limit.
        gain <- (live_weight_mature_stage - start_weight) / productive_days
        validate_param_range(gain, "daily_weight_gain", cohort_filter = cohort_short)
        gain
      } else {
        calc_daily_weight_gain(
          live_weight_cohort_potential_final = live_weight_cohort_potential_final,
          live_weight_cohort_initial = live_weight_cohort_initial,
          cohort_duration_days = cohort_duration_days
        )
      }
    }),
    by = .I
  ]

  # Clear progress indicator if it was shown
  if (show_indicator) {
    cli::cli_status_clear()
    cli::cli_alert_success("Cohort weights calculation complete.")
  }

  # Return separate result tables
  return(
    list(
      cohort_level_results = cohort_level_data,
      herd_level_results = herd_level_data
    )
  )
}
