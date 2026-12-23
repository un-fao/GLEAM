#' Validate inputs for calc_metabolic_energy_req_maintenance
#'
#' Maintenance always uses live_weight_cohort_average. Optional args (lactating
#' fraction, offtake rate, age at first parturition) are only required and
#' validated when the species/cohort branch uses them.
#'
#' @noRd
validate_maintenance_inputs <- function(
    species_short,
    cohort_short,
    live_weight_cohort_average,
    lactating_females_fraction = NA_real_,
    offtake_rate = NA_real_,
    age_first_parturition = NA_real_,
    average_annual_temperature = NA_real_,
    lower_critical_temperature = NA_real_,
    nondemo_productive_phase_id = NA_real_,
    is_egg_producing = FALSE
) {
  if (!validation_enabled()) return(invisible(NULL))
  validate_animal_species(species_short)
  validate_cohort_code(cohort_short)
  validate_positive_numeric(live_weight_cohort_average)
 
  if (species_short %in% c("CTL", "BFL") && cohort_short == "FA") {
    validate_param_range(lactating_females_fraction, species_filter = species_short, cohort_filter = cohort_short)
  }

  if (species_short %in% c("CTL", "BFL") && cohort_short %in% c("MA", "MS")) {
    validate_param_range(offtake_rate, species_filter = species_short, cohort_filter = cohort_short)
  }

  if (species_short == "SHP" && cohort_short %in% c("FS", "MS")) {
    validate_param_range(age_first_parturition, species_filter = species_short, cohort_filter = cohort_short)
  }

  if (species_short == "SHP" && cohort_short %in% c("MA", "MS", "MJ")) {
    validate_param_range(offtake_rate, species_filter = species_short, cohort_filter = cohort_short)
  }

  if (species_short == "CHK") {
    validate_scalar_numeric(average_annual_temperature)
    validate_param_range(average_annual_temperature)
    if (!is.na(lower_critical_temperature)) {
      validate_scalar_numeric(lower_critical_temperature)
      
      validate_is_egg_producing_flag(
        species_short = species_short,
        cohort_short = cohort_short,
        is_egg_producing = is_egg_producing,
        nondemo_productive_phase_id = nondemo_productive_phase_id
      )
    }
  }
}

#' Validate inputs for calc_net_energy_activity
#'
#' Activity is used for all species/cohorts that receive activity energy; both
#' fractions and their sum are validated.
#'
#' @noRd
validate_activity_inputs <- function(
    species_short,
    cohort_short,
    metabolic_energy_req_maintenance,
    live_weight_cohort_average,
    low_activity_fraction,
    high_activity_fraction
) {
  if (!validation_enabled()) return(invisible(NULL))
  validate_animal_species(species_short)
  validate_cohort_code(cohort_short)
  validate_positive_numeric(metabolic_energy_req_maintenance)
  validate_positive_numeric(live_weight_cohort_average)

  validate_param_range(low_activity_fraction, species_filter = species_short, cohort_filter = cohort_short)
  validate_param_range(high_activity_fraction, species_filter = species_short, cohort_filter = cohort_short)

  activity_sum <- low_activity_fraction + high_activity_fraction
  if (activity_sum < 0 || activity_sum > 1) {
    cli::cli_abort(
      "Sum of {.field low_activity_fraction} + {.field high_activity_fraction} must be >= 0 and <= 1."
    )
  }
}

#' Validate inputs for calc_metabolic_energy_req_growth
#'
#' Only the arguments used for the given species and cohort are required and validated.
#' Growth is zero for adult cohorts (FA, MA) in all species; other args may be NA when not used.
#'
#' @noRd
validate_growth_inputs <- function(
    species_short,
    cohort_short,
    live_weight_cohort_average,
    live_weight_cohort_final,
    live_weight_cohort_initial,
    live_weight_mature_stage,
    daily_weight_gain,
    offtake_rate,
    cohort_duration_days,
    nondemo_productive_phase_id = NA_real_,
    is_egg_producing = FALSE
) {
  if (!validation_enabled()) return(invisible(NULL))
  validate_animal_species(species_short)
  validate_cohort_code(cohort_short)
  validate_is_egg_producing_flag(
    species_short = species_short,
    cohort_short = cohort_short,
    is_egg_producing = is_egg_producing,
    nondemo_productive_phase_id = nondemo_productive_phase_id
  )
  validate_parameter_relations(list(
    live_weight_cohort_initial = live_weight_cohort_initial,
    live_weight_cohort_average = live_weight_cohort_average,
    live_weight_cohort_final = live_weight_cohort_final
  ), "calc_metabolic_energy_req_growth", species_short, cohort_short)

  if (cohort_short %in% c("FN", "MN") && !species_short %in% c("SHP", "GTS")) {
    validate_scalar_numeric(daily_weight_gain)
    validate_param_range(daily_weight_gain, species_filter = species_short, cohort_filter = cohort_short)
    return(invisible(NULL))
  }

  # --- Cattle and buffalo: growth only for FS, FJ, MS, MJ ---
  if (species_short %in% c("CTL", "BFL") && cohort_short %in% c("FS", "FJ", "MS", "MJ")) {
    validate_param_range(live_weight_cohort_average, species_filter = species_short, cohort_filter = cohort_short)
    validate_param_range(live_weight_cohort_final, species_filter = species_short, cohort_filter = cohort_short)
    validate_param_range(live_weight_cohort_initial, species_filter = species_short, cohort_filter = cohort_short)
    validate_param_range(live_weight_mature_stage, species_filter = species_short, cohort_filter = cohort_short)
    validate_param_range(daily_weight_gain, species_filter = species_short, cohort_filter = cohort_short)
    validate_param_range(cohort_duration_days, species_filter = species_short, cohort_filter = cohort_short)
    if (cohort_short %in% c("MS", "MJ")) {
      validate_param_range(offtake_rate, species_filter = species_short, cohort_filter = cohort_short)
    }
    return()
  }

  # --- Camels: growth only for FS, FJ, MS, MJ; only daily_weight_gain is used ---
  if (species_short == "CML" && cohort_short %in% c("FS", "FJ", "MS", "MJ")) {
    validate_param_range(daily_weight_gain, species_filter = species_short, cohort_filter = cohort_short)
    return()
  }

  # --- Sheep: growth for FS, FJ, MS, MJ; linear formula uses weights and duration ---
  if (species_short == "SHP" && cohort_short %in% c("FS", "FJ", "MS", "MJ")) {
    validate_param_range(live_weight_cohort_final, species_filter = species_short, cohort_filter = cohort_short)
    validate_param_range(live_weight_cohort_initial, species_filter = species_short, cohort_filter = cohort_short)
    validate_param_range(cohort_duration_days, species_filter = species_short, cohort_filter = cohort_short)
    if (cohort_short %in% c("MS", "MJ")) {
      validate_param_range(offtake_rate, species_filter = species_short, cohort_filter = cohort_short)
    }
    return()
  }

  # --- Goats: same as sheep but no offtake_rate in formula ---
  if (species_short == "GTS" && cohort_short %in% c("FS", "FJ", "MS", "MJ")) {
    validate_param_range(live_weight_cohort_final, species_filter = species_short, cohort_filter = cohort_short)
    validate_param_range(live_weight_cohort_initial, species_filter = species_short, cohort_filter = cohort_short)
    validate_param_range(cohort_duration_days, species_filter = species_short, cohort_filter = cohort_short)
    return()
  }

  # --- Pigs: growth only for FS, FJ, MS, MJ; only daily_weight_gain is used ---
  if (species_short == "PGS" && cohort_short %in% c("FS", "FJ", "MS", "MJ")) {
    validate_param_range(daily_weight_gain, species_filter = species_short, cohort_filter = cohort_short)
    return()
  }

  # --- Chickens: growth can apply to all demographic cohorts ---
  if (species_short == "CHK") {
    validate_scalar_numeric(daily_weight_gain)
    return()
  }
}

#' Validate egg-deposition inputs for energy and nitrogen calculations
#'
#' @noRd
validate_egg_inputs <- function(
    species_short,
    cohort_short,
    egg_human_consumption_yield = NA_real_,
    egg_average_weight = NA_real_,
    reproductive_rate = NA_real_,
    nondemo_productive_phase_id = NA_real_,
    is_egg_producing = FALSE
) {
  if (!validation_enabled()) return(invisible(NULL))
  validate_animal_species(species_short)
  validate_cohort_code(cohort_short)
  validate_is_egg_producing_flag(
    species_short = species_short,
    cohort_short = cohort_short,
    is_egg_producing = is_egg_producing,
    nondemo_productive_phase_id = nondemo_productive_phase_id
  )

  if (species_short != "CHK") return()

  has_reproductive_eggs <- cohort_short == "FA"
  has_food_eggs <- isTRUE(is_egg_producing)
  if (!has_reproductive_eggs && !has_food_eggs) return()

  validate_scalar_numeric(egg_average_weight)
  validate_param_range(egg_average_weight)
  if (has_food_eggs) {
    validate_scalar_numeric(egg_human_consumption_yield)
    validate_param_range(egg_human_consumption_yield)
  }
  if (has_reproductive_eggs) {
    validate_scalar_numeric(reproductive_rate)
    validate_param_range(reproductive_rate, species_filter = species_short, cohort_filter = cohort_short)
  }
}

#' Validate inputs for calc_metabolic_energy_req_lactation
#'
#' Lactation is computed only for cohort FA. Only the arguments used for that species
#' are required and validated; others may be NA.
#'
#' @noRd
validate_lactation_inputs <- function(
    species_short,
    cohort_short,
    lactating_females_fraction,
    milk_yield_day,
    milk_fat_fraction,
    non_productive_duration,
    pregnancy_duration,
    offspring_per_reproductive_event,
    death_rate_juvenile,
    live_weight_at_birth,
    live_weight_at_weaning,
    lactation_duration,
    reproductive_rate
) {
  if (!validation_enabled()) return(invisible(NULL))
  validate_animal_species(species_short)
  validate_cohort_code(cohort_short)

  # Lactation is only computed for adult females (FA)
  if (cohort_short != "FA") return()
  validate_parameter_relations(list(
    live_weight_at_birth = live_weight_at_birth, live_weight_at_weaning = live_weight_at_weaning,
    lactating_females_fraction = lactating_females_fraction,
    milk_yield_day = milk_yield_day, milk_fat_fraction = milk_fat_fraction
  ), "calc_metabolic_energy_req_lactation", species_short, cohort_short)

  # Only cattle and buffalo use measured milk fat in the lactation equation.
  if (species_short %in% c("CTL", "BFL")) {
    validate_param_range(milk_fat_fraction, species_filter = species_short, cohort_filter = cohort_short)
  }

  # --- Cattle, buffalo, camels: milk yield, parturition, birth/weaning weights ---
  if (species_short %in% c("CTL", "BFL", "CML")) {
    validate_param_range(lactating_females_fraction, species_filter = species_short, cohort_filter = cohort_short)
    validate_param_range(milk_yield_day, species_filter = species_short, cohort_filter = cohort_short)
    validate_param_range(reproductive_rate, species_filter = species_short, cohort_filter = cohort_short)
    validate_param_range(live_weight_at_birth, species_filter = species_short, cohort_filter = cohort_short)
    validate_param_range(live_weight_at_weaning, species_filter = species_short, cohort_filter = cohort_short)
    return()
  }

  # --- Sheep and goats: same as above plus offspring_per_reproductive_event ---
  if (species_short %in% c("SHP", "GTS")) {
    validate_param_range(lactating_females_fraction, species_filter = species_short, cohort_filter = cohort_short)
    validate_param_range(milk_yield_day, species_filter = species_short, cohort_filter = cohort_short)
    validate_param_range(reproductive_rate, species_filter = species_short, cohort_filter = cohort_short)
    validate_param_range(offspring_per_reproductive_event, species_filter = species_short, cohort_filter = cohort_short)
    validate_param_range(live_weight_at_birth, species_filter = species_short, cohort_filter = cohort_short)
    validate_param_range(live_weight_at_weaning, species_filter = species_short, cohort_filter = cohort_short)
    return()
  }

  # --- Pigs: litter size, death rate, birth/weaning weights, reproductive durations ---
  if (species_short == "PGS") {
    validate_param_range(offspring_per_reproductive_event, species_filter = species_short, cohort_filter = cohort_short)
    validate_scalar_numeric(death_rate_juvenile)
    validate_param_range(death_rate_juvenile)
    validate_param_range(live_weight_at_birth, species_filter = species_short, cohort_filter = cohort_short)
    validate_param_range(live_weight_at_weaning, species_filter = species_short, cohort_filter = cohort_short)
    validate_scalar_numeric(lactation_duration)
    validate_scalar_numeric(non_productive_duration)
    validate_param_range(lactation_duration, species_filter = species_short, cohort_filter = cohort_short)
    validate_param_range(non_productive_duration, species_filter = species_short, cohort_filter = cohort_short)
    validate_gestation_duration(pregnancy_duration, species_short)
    return()
  }
}

#' Validate inputs for calc_net_energy_work
#'
#' Work energy is computed only for CTL, BFL, CML and only for adult cohorts (MA, FA).
#' Other species/cohorts return 0; draught args may be NA when not used.
#'
#' @noRd
validate_work_inputs <- function(
    species_short,
    cohort_short,
    metabolic_energy_req_maintenance,
    draught_work_hours_female,
    draught_work_hours_male,
    draught_fraction_female,
    draught_fraction_male
) {
  if (!validation_enabled()) return(invisible(NULL))
  validate_animal_species(species_short)
  validate_cohort_code(cohort_short)

  # Work is only computed for draught species (CTL, BFL, CML) and adult cohorts (MA, FA)
  if (!species_short %in% c("CTL", "BFL", "CML") || !cohort_short %in% c("MA", "FA")) return()

  # Cattle and buffalo: use maintenance and draught hours/fractions (sex-specific)
  if (species_short %in% c("CTL", "BFL")) {
    validate_positive_numeric(metabolic_energy_req_maintenance)
    if (cohort_short == "MA") {
      validate_param_range(draught_work_hours_male, species_filter = species_short, cohort_filter = cohort_short)
      validate_param_range(draught_fraction_male, species_filter = species_short, cohort_filter = cohort_short)
    } else {
      validate_param_range(draught_work_hours_female, species_filter = species_short, cohort_filter = cohort_short)
      validate_param_range(draught_fraction_female, species_filter = species_short, cohort_filter = cohort_short)
    }
    return()
  }

  # Camels: draught hours and fractions only (no maintenance in formula)
  if (cohort_short == "MA") {
    validate_param_range(draught_work_hours_male, species_filter = species_short, cohort_filter = cohort_short)
    validate_param_range(draught_fraction_male, species_filter = species_short, cohort_filter = cohort_short)
  } else {
    validate_param_range(draught_work_hours_female, species_filter = species_short, cohort_filter = cohort_short)
    validate_param_range(draught_fraction_female, species_filter = species_short, cohort_filter = cohort_short)
  }
}

#' Validate inputs for calc_metabolic_energy_req_fibre
#'
#' Validate fibre yield for SHP, GTS, CML cohorts FA, FN, FS, MA, MN, MS.
#'
#' @noRd
validate_fibre_inputs <- function(
    species_short,
    cohort_short,
    fibre_yield_year
) {
  if (!validation_enabled()) return(invisible(NULL))
  validate_animal_species(species_short)
  validate_cohort_code(cohort_short)

  if (!species_short %in% c("SHP", "GTS", "CML")) return()
  if (!cohort_short %in% c("FA", "FN", "FS", "MA", "MN", "MS")) return()

  # Fibre-producing cohort: require and validate fibre_yield_year
  validate_param_range(fibre_yield_year, species_filter = species_short, cohort_filter = cohort_short)
}

#' Validate inputs for calc_metabolic_energy_req_pregnancy
#'
#' Pregnancy is computed only for female cohorts (FA, FS) and only for CTL, BFL, CML, SHP, GTS, PGS.
#' Only the arguments used for that species and cohort are required and validated.
#'
#' @noRd
validate_pregnancy_inputs <- function(
    species_short,
    cohort_short,
    metabolic_energy_req_maintenance,
    reproductive_rate,
    offspring_per_reproductive_event,
    pregnancy_duration,
    non_productive_duration,
    lactation_duration,
    cohort_duration_days,
    offtake_rate
) {
  if (!validation_enabled()) return(invisible(NULL))
  validate_animal_species(species_short)
  validate_cohort_code(cohort_short)

  if (!cohort_short %in% c("FA", "FS")) return()

  # --- Cattle and buffalo: FA uses parturition + pregnancy duration; FS uses duration + offtake ---
  if (species_short %in% c("CTL", "BFL")) {
    validate_positive_numeric(metabolic_energy_req_maintenance)
    validate_gestation_duration(pregnancy_duration, species_short)
    if (cohort_short == "FA") {
      validate_param_range(reproductive_rate, species_filter = species_short, cohort_filter = cohort_short)
      return()
    }
    validate_param_range(cohort_duration_days, species_filter = species_short, cohort_filter = cohort_short)
    validate_param_range(offtake_rate, species_filter = species_short, cohort_filter = cohort_short)
    return()
  }

  # --- Camels: FA uses maintenance + parturition; FS uses maintenance + duration + offtake ---
  if (species_short == "CML") {
    validate_positive_numeric(metabolic_energy_req_maintenance)
    if (cohort_short == "FA") {
      validate_param_range(reproductive_rate, species_filter = species_short, cohort_filter = cohort_short)
      return()
    }
    validate_gestation_duration(pregnancy_duration, species_short)
    validate_param_range(cohort_duration_days, species_filter = species_short, cohort_filter = cohort_short)
    validate_param_range(offtake_rate, species_filter = species_short, cohort_filter = cohort_short)
    return()
  }

  # --- Sheep and goats: FA uses maintenance + parturition + litter + pregnancy; FS uses duration + offtake ---
  if (species_short %in% c("SHP", "GTS")) {
    validate_positive_numeric(metabolic_energy_req_maintenance)
    if (cohort_short == "FA") {
      validate_param_range(reproductive_rate, species_filter = species_short, cohort_filter = cohort_short)
      validate_param_range(offspring_per_reproductive_event, species_filter = species_short, cohort_filter = cohort_short)
      validate_gestation_duration(pregnancy_duration, species_short)
      return()
    }
    validate_gestation_duration(pregnancy_duration, species_short)
    validate_param_range(cohort_duration_days, species_filter = species_short, cohort_filter = cohort_short)
    validate_param_range(offtake_rate, species_filter = species_short, cohort_filter = cohort_short)
    return()
  }

  # --- Pigs: FA uses litter + gest/lact/idle durations; FS also uses cohort_duration and offtake ---
  if (species_short == "PGS") {
    validate_param_range(offspring_per_reproductive_event, species_filter = species_short, cohort_filter = cohort_short)
    validate_gestation_duration(pregnancy_duration, species_short)
    if (cohort_short == "FA") {
      validate_scalar_numeric(non_productive_duration)
      validate_scalar_numeric(lactation_duration)
      validate_param_range(non_productive_duration, species_filter = species_short, cohort_filter = cohort_short)
      validate_param_range(lactation_duration, species_filter = species_short, cohort_filter = cohort_short)
      return()
    }
    validate_param_range(cohort_duration_days, species_filter = species_short, cohort_filter = cohort_short)
    validate_param_range(offtake_rate, species_filter = species_short, cohort_filter = cohort_short)
    return()
  }
}

#' Validate gestation duration in days against the species range
#' @noRd
validate_gestation_duration <- function(pregnancy_duration, species_short) {
  validate_scalar_numeric(pregnancy_duration)
  validate_param_range(pregnancy_duration, species_filter = species_short)
}

#' Validate inputs for calc_rem_maintenance
#'
#' ration_digestibility_fraction is only used (and required) for ruminants (CTL, BFL, SHP, GTS).
#' For PGS, CML the function returns NA and the argument may be NA.
#'
#' @noRd
validate_rem_inputs <- function(
    species_short,
    ration_digestibility_fraction
) {
  if (!validation_enabled()) return(invisible(NULL))
  validate_animal_species(species_short)
  if (!species_short %in% gleam_species_ruminants) return()
  validate_param_range(ration_digestibility_fraction, species_filter = species_short)
}

#' Validate inputs for calc_reg_growth
#'
#' ration_digestibility_fraction is only used (and required) for ruminants (CTL, BFL, SHP, GTS).
#' For PGS, CML the function returns NA and the argument may be NA.
#'
#' @noRd
validate_reg_inputs <- function(
    species_short,
    ration_digestibility_fraction
) {
  if (!validation_enabled()) return(invisible(NULL))
  validate_animal_species(species_short)
  if (!species_short %in% gleam_species_ruminants) return()
  validate_param_range(ration_digestibility_fraction, species_filter = species_short)
}

#' Validate inputs for calc_total_energy_requirement
#'
#' @noRd
validate_total_energy_inputs <- function(
    species_short,
    metabolic_energy_req_maintenance,
    metabolic_energy_req_activity,
    metabolic_energy_req_lactation,
    metabolic_energy_req_work,
    metabolic_energy_req_pregnancy,
    net_energy_maintenance_digestible_energy_ratio,
    metabolic_energy_req_growth,
    metabolic_energy_req_fibre_production,
    metabolic_energy_req_egg_deposition,
    net_energy_growth_digestible_energy_ratio,
    ration_digestibility_fraction
) {
  if (!validation_enabled()) return(invisible(NULL))
  validate_animal_species(species_short)
  validate_scalar_numeric(metabolic_energy_req_maintenance)
  validate_scalar_numeric(metabolic_energy_req_activity)
  validate_scalar_numeric(metabolic_energy_req_lactation)
  validate_scalar_numeric(metabolic_energy_req_work)
  validate_scalar_numeric(metabolic_energy_req_pregnancy)
  validate_scalar_numeric(metabolic_energy_req_growth)
  validate_scalar_numeric(metabolic_energy_req_fibre_production)
  validate_scalar_numeric(metabolic_energy_req_egg_deposition)
  validate_param_range(ration_digestibility_fraction, species_filter = species_short)

  if (species_short %in% gleam_species_ruminants) {
    validate_scalar_numeric(
      net_energy_maintenance_digestible_energy_ratio
    )
    validate_scalar_numeric(
      net_energy_growth_digestible_energy_ratio
    )
  }
}

#' Validate inputs for calc_ration_intake
#'
#' @noRd
validate_dmi_inputs <- function(
    species_short,
    metabolic_energy_req_total,
    ration_gross_energy,
    ration_metabolizable_energy
) {
  if (!validation_enabled()) return(invisible(NULL))
  validate_animal_species(species_short)
  validate_positive_numeric(metabolic_energy_req_total)
  uses_gross_energy <- species_short %in% gleam_species_ruminants
  validate_param_range(
    ration_gross_energy, species_filter = species_short,
    input_layout_filter = if (uses_gross_energy) "ration_intake" else NULL
  )
  validate_param_range(
    ration_metabolizable_energy, species_filter = species_short,
    input_layout_filter = if (!uses_gross_energy) "ration_intake" else NULL
  )
}
