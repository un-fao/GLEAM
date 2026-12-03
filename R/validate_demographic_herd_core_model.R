#' Validate inputs for calc_fecundity_rates
#'
#' @noRd
validate_fecundity_inputs <- function(
    reproductive_rate,
    offspring_per_reproductive_event,
    birth_fraction_female
) {
  validate_scalar_numeric(reproductive_rate)
  validate_scalar_numeric(offspring_per_reproductive_event)
  validate_scalar_numeric(birth_fraction_female)

  # Enforce configured bounds
    validate_param_range(reproductive_rate)
  validate_param_range(offspring_per_reproductive_event)
  validate_param_range(birth_fraction_female)
}

#' Validate inputs for calc_transition_probabilities
#'
#' @noRd
validate_transition_inputs <- function(
    cohort_duration_days,
    offtake_rate,
    death_rate
) {
  validate_named_numeric_vector(cohort_duration_days, 6)
  validate_named_numeric_vector(offtake_rate, 6)
  validate_named_numeric_vector(death_rate, 6)

  # Enforce configured bounds
  validate_param_range(cohort_duration_days)
  validate_param_range(death_rate)
  validate_param_range(offtake_rate)
}

#' Validate inputs for calc_steady_state_structure
#'
#' @noRd
validate_steady_state_inputs <- function(
    initial_herd_structure,
    cohort_share_tolerance,
    fecundity_female,
    fecundity_male,
    probability_death,
    probability_offtake,
    probability_growth,
    proportion_nondemographic
) {
  # Define expected names
  six_cohort_names <- gleam_cohorts_demographic
  ten_cohort_names <- c("FB", "FJ", "FS", "FA", "FC", "MB", "MJ", "MS", "MA", "MC")

  # Vector inputs with required names
  validate_named_numeric_vector(
    initial_herd_structure, 6, expected_names = six_cohort_names
  )
  if (any(!is.finite(initial_herd_structure)) || any(initial_herd_structure < 0)) {
    cli::cli_abort("{.arg initial_herd_structure} must contain finite, non-negative counts.")
  }
  validate_named_numeric_vector(
    probability_death, 10, expected_names = ten_cohort_names
  )
  validate_named_numeric_vector(
    probability_offtake, 10, expected_names = ten_cohort_names
  )
  validate_named_numeric_vector(
    probability_growth, 10, expected_names = ten_cohort_names
  )
  validate_named_numeric_vector(
    proportion_nondemographic, 6, expected_names = six_cohort_names
  )

  # Scalar numeric inputs
  validate_fraction(cohort_share_tolerance)
  validate_scalar_numeric(fecundity_female)
  validate_scalar_numeric(fecundity_male)

  fecundity <- c(fecundity_female, fecundity_male)
  if (any(!is.finite(fecundity)) || any(fecundity < 0)) {
    cli::cli_abort("Daily fecundity must be finite and non-negative.")
  }

  validate_param_range(
    proportion_nondemographic,
    "proportion_nondemographic"
  )

  active_cohorts <- setdiff(ten_cohort_names, c("FC", "MC"))
  survival <- 1 - probability_death[active_cohorts] - probability_offtake[active_cohorts]
  ageing <- probability_growth[six_cohort_names]
  invalid_cohorts <- union(
    names(survival)[!is.finite(survival) | survival < 0],
    names(ageing)[!is.finite(ageing) | ageing < 0 | ageing > 1]
  )
  if (length(invalid_cohorts) > 0) {
    cli::cli_abort("Daily survival or ageing would produce invalid stock for cohorts {.val {invalid_cohorts}}.")
  }
}

#' Validate that the simulated herd has a defined composition
#'
#' @param herd_size Total stock before scaling it to proportions.
#' @noRd
validate_simulated_herd_size <- function(herd_size) {
  if (!is.finite(herd_size)) {
    cli::cli_abort("The simulated daily herd total is too large to represent.")
  }
  if (herd_size <= 0) {
    cli::cli_abort("The demographic simulation reached zero animals, so cohort shares are undefined.")
  }
}

#' Validate that the demographic simulation is outside a repeating cycle
#'
#' @param herd_structure Current daily shares of the active cohorts.
#' @param checkpoint_structure Daily shares recorded at an earlier simulation checkpoint.
#' @noRd
validate_steady_state_cycle <- function(herd_structure, checkpoint_structure) {
  if (identical(herd_structure, checkpoint_structure)) {
    cli::cli_abort("The herd composition repeats without meeting {.arg cohort_share_tolerance}.")
  }
}

#' Validate inputs for calc_projected_population_size
#'
#' @noRd
validate_population_size_inputs <- function(
    herd_size_total,
    fecundity_female,
    fecundity_male,
    probability_death,
    probability_offtake,
    probability_growth,
    growth_rate_herd,
    herd_structure,
    cohort_share,
    proportion_nondemographic
) {
  # Expected cohort names
  six_cohort_names <- gleam_cohorts_demographic
  eight_cohort_names <- c("FB", "FJ", "FS", "FA", "MB", "MJ", "MS", "MA")
  ten_cohort_names <- c("FB", "FJ", "FS", "FA", "FC", "MB", "MJ", "MS", "MA", "MC")

  # Named vector inputs with required names
  validate_named_numeric_vector(
    probability_death, 10, expected_names = ten_cohort_names
  )
  validate_named_numeric_vector(
    probability_offtake, 10, expected_names = ten_cohort_names
  )
  validate_named_numeric_vector(
    probability_growth, 10, expected_names = ten_cohort_names
  )
  validate_named_numeric_vector(
    herd_structure, 8, expected_names = eight_cohort_names
  )
  validate_named_numeric_vector(
    cohort_share, 6, expected_names = six_cohort_names
  )
  validate_named_numeric_vector(
    proportion_nondemographic, 6, expected_names = six_cohort_names
  )

  # Scalar numeric inputs
  validate_scalar_numeric(herd_size_total)
  validate_scalar_numeric(fecundity_female)
  validate_scalar_numeric(fecundity_male)
  validate_scalar_numeric(growth_rate_herd)

  # Enforce configured bounds
  validate_param_range(herd_size_total)
  validate_param_range(
    proportion_nondemographic,
    "proportion_nondemographic"
  )
}

#' Validate inputs for calc_summary_offtake
#'
#' @noRd
validate_offtake_summary_inputs <- function(
    cohort_stock_start,
    cohort_stock_end_projected,
    cohort_stock_average,
    cohort_offtake_heads,
    simulation_duration
) {
  validate_named_numeric_vector(cohort_stock_start, 6)
  validate_named_numeric_vector(cohort_stock_end_projected, 6)
  validate_named_numeric_vector(cohort_stock_average, 6)
  validate_named_numeric_vector(cohort_offtake_heads, 10)
  validate_scalar_numeric(simulation_duration)
}
