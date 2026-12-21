#' Calculate daily fecundity rates
#'
#' Calculates the daily number of male and female offspring produced per adult female.
#'
#' @param reproductive_rate Numeric. Average annual number of parturitions per
#' reproductive female (# parturitions/reproductive female/year). For chickens, annual
#' number of eggs laid for reproduction per breeding hen (# eggs/hen/year).
#' @param offspring_per_reproductive_event Numeric. Average number of offspring born per
#' parturition (# offspring/parturition). For chickens, hatchability of eggs laid for
#' reproduction, calculated as the number of chicks hatched divided by the number of
#' eggs laid for reproduction (fraction).
#' @param birth_fraction_female Numeric. Female birth fraction, defined as the probability that a newborn offspring is female (fraction). Can be calculated  as the number of female offspring born divided by the total number of offspring born.
#'
#' @return A named list with two elements:
#' \describe{
#'   \item{fecundity_female}{Numeric. Daily number of female offspring per adult female (# offspring/day)}
#'   \item{fecundity_male}{Numeric. Daily number of male offspring per adult female (# offspring/day)}
#' }
#' 
#' This function is part of the [run_demographic_herd_module()].
#' 
#' @seealso
#' [run_demographic_herd_module()] 
#' 
#' @examples
#' calc_fecundity_rates(reproductive_rate = 0.8, offspring_per_reproductive_event = 2, birth_fraction_female = 0.5)
#'
#' @export
calc_fecundity_rates <- function(
    reproductive_rate,
    offspring_per_reproductive_event,
    birth_fraction_female
) {
  validate_fecundity_inputs(reproductive_rate, offspring_per_reproductive_event, birth_fraction_female)
  validate_function_required_parameters("calc_fecundity_rates", environment())

  # Calculate fecundity rates
  fecundity_female <-  offspring_per_reproductive_event * birth_fraction_female * (reproductive_rate / 365)
  fecundity_male <- offspring_per_reproductive_event * (1 - birth_fraction_female) * (reproductive_rate / 365)

  return(
    list(
      fecundity_female = fecundity_female,
      fecundity_male = fecundity_male
    )
  )
}

#' Calculate transition probabilities for sex-age classes
#'
#' Calculates hazard rates and daily transition probabilities (death, offtake, survival, and growth)
#' across different sex-age cohorts. Converts annual inputs to daily hazards, then derives daily probabilities
#' from those hazards.
#'
#' @param cohort_duration_days Numeric vector of length 6. Amount of time that each
#'   animal spends in a specific cohort (days). For \code{CHK}, suggested value for
#'   \code{FJ} and \code{MJ} cohorts: 3 days.
#' @param offtake_rate Numeric vector of length 6. Annual proportion of animals removed from the herd for each sex-age cohort (fraction).
#' @param death_rate Numeric vector of length 6. Fraction of animals dying in the
#'   assessed cohort over one year for demographic cohorts (fraction).
#'
#' @return A named list with:
#' \describe{
#'   \item{hazard_death}{Numeric vector of length 6. Instantaneous mortality hazard rate for the 6 sex–age cohorts. Represents the  risk of death per unit time (day) (cohorts= \code{FJ}, \code{FS}, \code{FA}, \code{MJ}, \code{MS}, \code{MA})}
#'   \item{hazard_offtake}{Numeric vector of length 6. Instantaneous offtake hazard rate for the 6 sex-age cohorts. Represents the risk to leave the herd through planned removals per unit of time (day-1) (cohorts= \code{FJ}, \code{FS}, \code{FA}, \code{MJ}, \code{MS}, \code{MA})}
#'   \item{probability_death}{Named numeric vector of length 10. Probability of animal dying within the model time interval for 10 cohorts (fraction).
#'   (cohorts= \code{FB}: Female Birth, \code{FJ}: Female Juvenile, \code{FS}: Female Sub-adult, \code{FA}: Female Adult, \code{FC}: Female Culling, \code{MB}: Male Birth, \code{MJ}: Male Juvenile, \code{MS}: Male Sub-adult, \code{MA}: Male Adult, \code{MC}: Male Culling)}
#'   \item{probability_offtake}{Named numeric vector of length 10. Probability that an animal will be removed from the herd within the model time interval for 10 cohorts (fraction).
#'   (cohorts= \code{FB}: Female Birth, \code{FJ}: Female Juvenile, \code{FS}: Female Sub-adult, \code{FA}: Female Adult, \code{FC}: Female Culling, \code{MB}: Male Birth, \code{MJ}: Male Juvenile, \code{MS}: Male Sub-adult, \code{MA}: Male Adult, \code{MC}: Male Culling)}
#'   \item{probability_survival}{Named numeric vector of length 10. Probability that an animal remains alive in the herd within the model time interval for 10 cohorts (fraction).
#'   (cohorts= \code{FB}: Female Birth, \code{FJ}: Female Juvenile, \code{FS}: Female Sub-adult, \code{FA}: Female Adult, \code{FC}: Female Culling, \code{MB}: Male Birth, \code{MJ}: Male Juvenile, \code{MS}: Male Sub-adult, \code{MA}: Male Adult, \code{MC}: Male Culling)}
#'   \item{probability_growth}{Named numeric vector of length 10. Probability of growing into the next age class for 10 cohorts (fraction)
#'   (cohorts= \code{FB}: Female Birth, \code{FJ}: Female Juvenile, \code{FS}: Female Sub-adult, \code{FA}: Female Adult, \code{FC}: Female Culling, \code{MB}: Male Birth, \code{MJ}: Male Juvenile, \code{MS}: Male Sub-adult, \code{MA}: Male Adult, \code{MC}: Male Culling)}
#' }
#'
#' This function is part of the [run_demographic_herd_module()].
#' 
#' @seealso
#' [run_demographic_herd_module()]
#'
#' @export
calc_transition_probabilities <- function(
    cohort_duration_days,
    offtake_rate,
    death_rate
) {
  validate_transition_inputs(cohort_duration_days, offtake_rate, death_rate)
  validate_function_required_parameters("calc_transition_probabilities", environment())

  # Define cohort names for clarity
  six_cohort_names <- gleam_cohorts_demographic
  ten_cohort_names <- c("FB", "FJ", "FS", "FA", "FC", "MB", "MJ", "MS", "MA", "MC")

  # Prevent 0/0 in downstream hazard math by ensuring each cohort has at least
  # one non-zero rate. We choose to bump mort_rate, leaving offtake_rate at 0.
  epsilon <- 1e-12
  zero_hazard <- offtake_rate == 0 & death_rate == 0
  if (any(zero_hazard)) {
    # bump death_rate for those cohorts
    death_rate[zero_hazard] <- epsilon
  }

  # --- Part 1: Compute values for 6 core sex-age classes ---

  # Instantaneous mortality hazard rate (hazard_death), adjusted by duration
  hazard_death <- ifelse(
    cohort_duration_days < 365,
    -log(1 - death_rate) / cohort_duration_days,
    -log(1 - death_rate) / 365
  )
  names(hazard_death) <- names(cohort_duration_days)

  # Adjusted duration: keep original if <365, otherwise cap at 365
  duration_max365 <- ifelse(cohort_duration_days < 365, cohort_duration_days, 365)
  names(duration_max365) <- names(cohort_duration_days)

  # Initialize offtake hazard rate (hazard_offtake) with names
  hazard_offtake <- numeric(6)
  names(hazard_offtake) <- names(cohort_duration_days)

  # Estimate hazard_offtake using Newton-Raphson method for each class
  for (cohort_name in six_cohort_names) {
    hazard_death_adj <- hazard_death[[cohort_name]] * duration_max365[[cohort_name]]

    for (t in 1:15) {
      class_hazard_offtake <- ifelse(
        t == 1, offtake_rate[[cohort_name]], class_hazard_offtake - (class_f / class_deriv)
      )

      class_f <- (class_hazard_offtake / (hazard_death_adj + class_hazard_offtake)) *
        (1 - exp(-hazard_death_adj - class_hazard_offtake)) - offtake_rate[[cohort_name]]

      class_deriv <- (
        hazard_death_adj * (1 - exp(-hazard_death_adj - class_hazard_offtake)) +
          class_hazard_offtake * (hazard_death_adj + class_hazard_offtake) *
          exp(-hazard_death_adj - class_hazard_offtake)
      ) / (hazard_death_adj + class_hazard_offtake)^2
    }

    hazard_offtake[[cohort_name]] <- class_hazard_offtake / duration_max365[[cohort_name]]
  }

  # --- Part 2: Extend to 10 cohorts (6 sex-age classes + 2 birth + 2 culling) ---

  # Extend hazard_death and hazard_offtake for 10 cohorts using named access
  # Mapping: FB/MB use juvenile rates (FJ/MJ), FC/MC use adult rates (FA/MA)
  hazard_death_all <- c(
    FB = hazard_death[["FJ"]],
    FJ = hazard_death[["FJ"]],
    FS = hazard_death[["FS"]],
    FA = hazard_death[["FA"]],
    FC = hazard_death[["FA"]],
    MB = hazard_death[["MJ"]],
    MJ = hazard_death[["MJ"]],
    MS = hazard_death[["MS"]],
    MA = hazard_death[["MA"]],
    MC = hazard_death[["MA"]]
  )

  hazard_offtake_all <- c(
    FB = hazard_offtake[["FJ"]],
    FJ = hazard_offtake[["FJ"]],
    FS = hazard_offtake[["FS"]],
    FA = hazard_offtake[["FA"]],
    FC = hazard_offtake[["FA"]],
    MB = hazard_offtake[["MJ"]],
    MJ = hazard_offtake[["MJ"]],
    MS = hazard_offtake[["MS"]],
    MA = hazard_offtake[["MA"]],
    MC = hazard_offtake[["MA"]]
  )

  # Extend duration: assign 1 day to birth/culling cohorts; subtract 1 day where split
  duration_all <- c(
    FB = 1,
    FJ = cohort_duration_days[["FJ"]] - 1,
    FS = cohort_duration_days[["FS"]],
    FA = cohort_duration_days[["FA"]],
    FC = 1,
    MB = 1,
    MJ = cohort_duration_days[["MJ"]] - 1,
    MS = cohort_duration_days[["MS"]],
    MA = cohort_duration_days[["MA"]],
    MC = 1
  )

  # Daily probability of death (prob_death)
  probability_death <- (hazard_death_all / (hazard_death_all + hazard_offtake_all)) *
    (1 - exp(-(hazard_death_all + hazard_offtake_all)))
  probability_death[["FC"]] <- 0  # Culling cohorts cannot die again
  probability_death[["MC"]] <- 0

  # Daily probability of offtake (prob_offtake)
  probability_offtake <- (hazard_offtake_all / (hazard_death_all + hazard_offtake_all)) *
    (1 - exp(-(hazard_death_all + hazard_offtake_all)))
  probability_offtake[["FC"]] <- 1  # Culling cohorts are entirely offtaken
  probability_offtake[["MC"]] <- 1

  # Daily survival probability (prob_survival)
  probability_survival <- 1 - probability_death - probability_offtake

  # Probability of growing into the next class (probability_growth)
  probability_growth <- (probability_survival^(duration_all - 1) - probability_survival^duration_all) /
    (1 - probability_survival^duration_all)

  return(
    list(
      hazard_death = hazard_death,
      hazard_offtake = hazard_offtake,
      probability_death = probability_death,
      probability_offtake = probability_offtake,
      probability_survival = probability_survival,
      probability_growth = probability_growth
    )
  )
}

#' Calculate steady-state population structure
#'
#' This function simulates the demographic herd one day at a time to estimate
#' its sex–age composition and growth rate. It tracks changes in herd size and
#' cohort shares based on mortality, offtake, ageing, fecundity and diversion to
#' non-demographic herds such as fattening operations.
#'
#' @param initial_herd_structure Named numeric vector of length 6. Initial number of individuals in each of the 6 sex-age classes used
#' to bootstrap the steady-state simulation (# heads).
#' The required names are \code{FJ}, \code{FS}, \code{FA}, \code{MJ}, \code{MS}, and \code{MA}.
#' Defaults to the Dynmod starting population of 100 juveniles, 50
#' sub-adults, and 30 adults for each sex.
#' @param cohort_share_tolerance Numeric. Maximum absolute change in each of the six
#'   reported cohort shares between one day and the same day a year earlier (fraction of
#'   the herd), with newborns grouped into juveniles. Defaults to `0.001` (0.1 percentage points).
#'   This bounds the change over one year, not the remaining distance to the settled structure,
#'   which can be several times larger in slowly converging herds.
#' @param fecundity_female Numeric. Daily number of female offspring per adult female (# offspring/day)
#' @param fecundity_male Numeric. Daily number of male offspring per adult female (# offspring/day)
#' @param probability_death Named numeric vector of length 10. Probability of animal dying within the model time interval for 10 cohorts (fraction)
#' (cohorts= \code{FB}: Female Birth, \code{FJ}: Female Juvenile, \code{FS}: Female Sub-adult, \code{FA}: Female Adult, \code{FC}: Female Culling, \code{MB}: Male Birth, \code{MJ}: Male Juvenile, \code{MS}: Male Sub-adult, \code{MA}: Male Adult, \code{MC}: Male Culling).
#' @param probability_offtake Named numeric vector of length 10. Probability that an animal will be removed from the herd within the model time interval for 10 cohorts (fraction).
#' (cohorts= \code{FB}: Female Birth, \code{FJ}: Female Juvenile, \code{FS}: Female Sub-adult, \code{FA}: Female Adult, \code{FC}: Female Culling, \code{MB}: Male Birth, \code{MJ}: Male Juvenile, \code{MS}: Male Sub-adult, \code{MA}: Male Adult, \code{MC}: Male Culling).
#' @param probability_growth Named numeric vector of length 10. Probability of growing into the next age class for 10 cohorts (fraction)
#' (cohorts= \code{FB}: Female Birth, \code{FJ}: Female Juvenile, \code{FS}: Female Sub-adult, \code{FA}: Female Adult, \code{FC}: Female Culling, \code{MB}: Male Birth, \code{MJ}: Male Juvenile, \code{MS}: Male Sub-adult, \code{MA}: Male Adult, \code{MC}: Male Culling).
#' @param proportion_nondemographic Named numeric vector of length 6. Fraction of animals diverted from the demographic pathway into the non-demographic pathway for 6 demographic cohorts (fraction). (cohorts= \code{FJ}, \code{FS}, \code{FA}, \code{MJ}, \code{MS}, \code{MA}).
#' 
#' @return A named list with:
#' \describe{
#'   \item{days_herd_simulation}{Numeric. Number of daily transitions until every reported cohort share is within the tolerance of its value one year earlier (days). At least 365. A warning is raised when a male cohort cannot reach a fixed share because it empties no faster than the breeding herd shrinks (the simulation then stops once the female cohorts, as shares of the female herd, have settled), or when 100 simulated years are reached.}
#'   \item{herd_structure}{Named numeric vector of length 8. Final steady-state share of each of 8 sex-age cohorts (\code{FB}, \code{FJ}, \code{FS}, \code{FA}, \code{MB}, \code{MJ}, \code{MS}, \code{MA}) (fraction). Shares should sum to 1.}
#'   \item{cohort_share}{Named numeric vector of length 6. Final steady-state share of 6 grouped sex-age cohorts  (\code{FJ}, \code{FS}, \code{FA}, \code{MJ}, \code{MS}, \code{MA}, where `FJ = FB + FJ` and `MJ = MB + MJ`) (fraction). Shares should sum to 1.}
#'   \item{growth_rate_herd}{Numeric. Annualized growth rate based on the change in total stock over the final day (fraction).}
#'   \item{size_unscaled}{Named numeric vector of length 6. Final steady-state population size by grouped demographic sex-age cohort before rescaling to the observed herd total (heads).}
#' }
#'
#' This function is part of the [run_demographic_herd_module()].
#'
#' @details
#' A herd can grow or shrink while its age and sex composition
#' remains the same. The function simulates the herd day by day
#' until this composition becomes stable.
#'
#' **Starting herd.** By default, the herd contains 100 juveniles,
#' 50 sub-adults and 30 adults of each sex. Births are calculated
#' from the number of adult females and the daily fecundity rates.
#' Newborns are tracked separately.
#'
#' **Daily changes.** Each day, animals may die, be removed through
#' offtake, move to the next age group or leave the demographic herd
#' (e.g. to enter a fattening herd). Surviving newborns become
#' juveniles, and new births are calculated.
#' The function updates herd size and the proportion of animals
#' in each group (cohort shares).
#' Annual growth is estimated by applying the final daily growth
#' rate over 365 days.
#'
#' **Stability.** From day 365 onwards, the function compares
#' cohort shares with those of one year earlier. By default,
#' a share is stable if it changes by no more than 0.1 percentage
#' points (`cohort_share_tolerance = 0.001`).
#' For example, a share of 30% one year ago is considered stable
#' if it is now between 29.9% and 30.1%.
#'
#' **Stopping rules.** The function checks the following rules
#' in order each day:
#'
#' \enumerate{
#'   \item Stop if all six age and sex groups have stable shares
#'     of the whole herd. Newborns are counted as juveniles of
#'     the same sex.
#'   \item If the female herd declines as fast as or faster than
#'     at least one male group, check the age composition of
#'     females alone. Stop with a warning if all three female
#'     shares are stable.
#'   \item If neither condition is met after 100 years
#'     (36,500 days), return the current shares with a warning.
#' }
#'
#' **Why check females separately?** In a shrinking herd,
#' males may become increasingly dominant simply because they
#' remain in the herd longer than females.
#' For example, if the female herd declines by 1% per day
#' and at least 99% of the males in any group remain in that
#' group each day, rule 2 applies.
#' In this situation, the female age composition may stabilize
#' while the overall herd composition continues to change.
#' A warning is issued even if the whole-herd stability check
#' is satisfied.
#'
#' @seealso
#' [run_demographic_herd_module()]
#'
#' @export
calc_steady_state_structure <- function(
    initial_herd_structure = c(FJ = 100, FS = 50, FA = 30, MJ = 100, MS = 50, MA = 30),
    cohort_share_tolerance = 0.001,
    fecundity_female,
    fecundity_male,
    probability_death,
    probability_offtake,
    probability_growth,
    proportion_nondemographic
) {
  validate_steady_state_inputs(
    initial_herd_structure,
    cohort_share_tolerance,
    fecundity_female,
    fecundity_male,
    probability_death,
    probability_offtake,
    probability_growth,
    proportion_nondemographic
  )

  cohorts <- gleam_cohorts_demographic
  initial_cohort_counts <- c(
    FB = initial_herd_structure[["FA"]] * fecundity_female,
    initial_herd_structure[c("FJ", "FS", "FA")],
    MB = initial_herd_structure[["FA"]] * fecundity_male,
    initial_herd_structure[c("MJ", "MS", "MA")]
  )
  simulated_herd_size <- sum(initial_cohort_counts)
  cohort_shares_newborns_separate <- initial_cohort_counts / simulated_herd_size

  daily_survival_factor <- 1 - (probability_death[names(initial_cohort_counts)] + probability_offtake[names(initial_cohort_counts)])
  daily_ageing_probability <- probability_growth[cohorts]
  fraction_retained_after_diversion <- 1 - proportion_nondemographic[cohorts]

  days_simulated <- 0
  # Shares are compared with those of one year earlier, so a slow drift is not mistaken for convergence.
  comparison_lag_days <- 365L
  maximum_days_simulated <- 100L * 365L
  female_cohorts <- c("FJ", "FS", "FA")
  male_cohorts <- c("MJ", "MS", "MA")
  cohort_share_history <- matrix(NA_real_, nrow = comparison_lag_days, ncol = length(cohorts))
  female_share_history <- matrix(NA_real_, nrow = comparison_lag_days, ncol = length(female_cohorts))
  daily_male_retention <- daily_survival_factor[male_cohorts] * (1 - daily_ageing_probability[male_cohorts])
  daily_herd_growth_factor <- NA_real_
  daily_female_growth_factor <- NA_real_
  structure_settles <- TRUE
  reached_time_limit <- FALSE

  repeat {
    current_cohort_shares <- cohort_shares_newborns_separate[cohorts]
    current_cohort_shares[c("FJ", "MJ")] <- current_cohort_shares[c("FJ", "MJ")] + cohort_shares_newborns_separate[c("FB", "MB")]

    female_share_total <- sum(current_cohort_shares[female_cohorts])
    current_female_shares <- if (female_share_total > 0) current_cohort_shares[female_cohorts] / female_share_total else current_cohort_shares[female_cohorts]
    history_slot <- days_simulated %% comparison_lag_days + 1L
    if (days_simulated >= comparison_lag_days) {
      # A male cohort that empties no faster than the breeding herd shrinks never reaches a fixed share.
      # Empty male cohorts are ignored; without females there is no breeding herd to compare with.
      males_cannot_settle <- is.finite(daily_female_growth_factor) &&
        any(daily_male_retention >= daily_female_growth_factor & current_cohort_shares[male_cohorts] > 0)
      if (all(abs(current_cohort_shares - cohort_share_history[history_slot, ]) <= cohort_share_tolerance)) {
        structure_settles <- !males_cannot_settle
        break
      }
      females_settled <- all(abs(current_female_shares - female_share_history[history_slot, ]) <= cohort_share_tolerance)
      if (females_settled && males_cannot_settle) {
        structure_settles <- FALSE
        break
      }
      if (days_simulated >= maximum_days_simulated) {
        reached_time_limit <- TRUE
        break
      }
    }
    cohort_share_history[history_slot, ] <- current_cohort_shares
    female_share_history[history_slot, ] <- current_female_shares

    # Apply mortality and offtake, then age the survivors and retain the demographic flow.
    survivors <- cohort_shares_newborns_separate * daily_survival_factor
    stock_staying_in_cohort <- survivors[cohorts] * (1 - daily_ageing_probability)
    stock_advancing_after_diversion <- survivors[cohorts] * daily_ageing_probability * fraction_retained_after_diversion

    stock_per_starting_animal_next_day <- c(
      FJ = survivors[["FB"]] + stock_staying_in_cohort[["FJ"]],
      FS = stock_advancing_after_diversion[["FJ"]] + stock_staying_in_cohort[["FS"]],
      FA = stock_advancing_after_diversion[["FS"]] + stock_staying_in_cohort[["FA"]],
      MJ = survivors[["MB"]] + stock_staying_in_cohort[["MJ"]],
      MS = stock_advancing_after_diversion[["MJ"]] + stock_staying_in_cohort[["MS"]],
      MA = stock_advancing_after_diversion[["MS"]] + stock_staying_in_cohort[["MA"]]
    )
    stock_per_starting_animal_next_day[["FB"]] <- stock_per_starting_animal_next_day[["FA"]] * fecundity_female
    stock_per_starting_animal_next_day[["MB"]] <- stock_per_starting_animal_next_day[["FA"]] * fecundity_male
    stock_per_starting_animal_next_day <- stock_per_starting_animal_next_day[names(cohort_shares_newborns_separate)]

    # Keep shares separate from total stock so very small or large herds remain comparable.
    daily_herd_growth_factor <- sum(stock_per_starting_animal_next_day)
    female_stock_today <- sum(cohort_shares_newborns_separate[c("FB", female_cohorts)])
    daily_female_growth_factor <- if (female_stock_today > 0) {
      sum(stock_per_starting_animal_next_day[c("FB", female_cohorts)]) / female_stock_today
    } else {
      NA_real_
    }
    cohort_shares_newborns_separate <- stock_per_starting_animal_next_day / daily_herd_growth_factor
    simulated_herd_size <- simulated_herd_size * daily_herd_growth_factor
    days_simulated <- days_simulated + 1
  }

  if (reached_time_limit) {
    cli::cli_warn(c(
      "The herd structure did not stabilise after {maximum_days_simulated / 365} simulated years.",
      "i" = "At least one cohort's share was still changing by more than the allowed tolerance compared with the previous year.",
      "i" = "The model returns the herd structure from the last simulated day.",
      "!" = "Check the mortality rates, offtake rates and cohort durations, or provide observed animal counts for each cohort."
    ))
  }
  if (!structure_settles) {
    cli::cli_warn(c(
      "The male cohort shares may continue to change over time.",
      "i" = "At least one male cohort loses animals at the same rate as, or more slowly than, the female population.",
      "i" = "The model returns the herd structure on simulated day {days_simulated}. The resulting male shares may depend on the initial animal counts.",
      "!" = "Check the mortality rates, offtake rates and cohort durations, or provide observed animal counts for each cohort."
    ))
  }

  list(
    days_herd_simulation = days_simulated,
    herd_structure = cohort_shares_newborns_separate,
    cohort_share = current_cohort_shares,
    growth_rate_herd = daily_herd_growth_factor^365 - 1,
    size_unscaled = simulated_herd_size * current_cohort_shares
  )
}

#' Calculate one year of steady-state population dynamics
#'
#' Calculates one year of population dynamics under steady-state assumptions using demographic parameters
#' and returns population size statistics and offtake results. The steady state is defined as a constant
#' sex–age cohort structure over time, with population size potentially growing or declining at a constant rate.
#'
#' @param herd_size_total Numeric. Total population size, including all cohorts (# heads).
#' @param fecundity_female Numeric. Daily number of female offspring per adult female (# offspring/day)
#' @param fecundity_male Numeric. Daily number of male offspring per adult female (# offspring/day)
#' @param probability_death Named numeric vector of length 10. Probability of animal dying within the model time interval for 10 cohorts (fraction)
#' (cohorts= \code{FB}: Female Birth, \code{FJ}: Female Juvenile, \code{FS}: Female Sub-adult, \code{FA}: Female Adult, \code{FC}: Female Culling, \code{MB}: Male Birth, \code{MJ}: Male Juvenile, \code{MS}: Male Sub-adult, \code{MA}: Male Adult, \code{MC}: Male Culling).
#' @param probability_offtake Named numeric vector of length 10. Probability that an animal will be removed from the herd within the model time interval for 10 cohorts (fraction).
#' (cohorts= \code{FB}: Female Birth, \code{FJ}: Female Juvenile, \code{FS}: Female Sub-adult, \code{FA}: Female Adult, \code{FC}: Female Culling, \code{MB}: Male Birth, \code{MJ}: Male Juvenile, \code{MS}: Male Sub-adult, \code{MA}: Male Adult, \code{MC}: Male Culling).
#' @param probability_growth Named numeric vector of length 10. Probability of growing into the next age class for 10 cohorts (fraction)
#' (cohorts= \code{FB}: Female Birth, \code{FJ}: Female Juvenile, \code{FS}: Female Sub-adult, \code{FA}: Female Adult, \code{FC}: Female Culling, \code{MB}: Male Birth, \code{MJ}: Male Juvenile, \code{MS}: Male Sub-adult, \code{MA}: Male Adult, \code{MC}: Male Culling).
#' @param growth_rate_herd Numeric. Annualized growth rate at which the herd reaches steady state (fraction)
#' @param herd_structure Named numeric vector of length 8. Final steady-state share of each of 8 sex-age cohorts (\code{FB}, \code{FJ}, \code{FS}, \code{FA}, \code{MB}, \code{MJ}, \code{MS}, \code{MA}) (fraction). Shares should sum to 1.
#' @param cohort_share Named numeric vector of length 6. Final steady-state share of 6 grouped sex-age cohorts  (\code{FJ}, \code{FS}, \code{FA}, \code{MJ}, \code{MS}, \code{MA}, where `FJ = FB + FJ` and `MJ = MB + MJ`) (fraction). Shares should sum to 1.
#' @param proportion_nondemographic Named numeric vector of length 6. Fraction of animals diverted from the demographic pathway into the non-demographic pathway for 6 demographic cohorts (fraction). (cohorts= \code{FJ}, \code{FS}, \code{FA}, \code{MJ}, \code{MS}, \code{MA}).
#' 
#' @return A named list with:
#' \describe{
#'   \item{cohort_stock_start}{Numeric vector of length 6. Population size in each of the 6 sex–age cohorts at the start of the year (# heads). (cohorts= \code{FJ}, \code{FS}, \code{FA}, \code{MJ}, \code{MS}, \code{MA})}
#'   \item{cohort_stock_end_projected}{Numeric vector of length 6. Population size in each of the 6 sex–age cohorts at the end of the year, projected using the steady-state growth rate (# heads). (cohorts= \code{FJ}, \code{FS}, \code{FA}, \code{MJ}, \code{MS}, \code{MA})}
#'   \item{cohort_stock_end_exact_simulated}{Numeric vector of length 10. Population size in each of 10 sex–age cohort at the end of the year, based on a demographic daily simulation over 365 days (# heads)
#'   (cohorts= \code{FB}: Female Birth, \code{FJ}: Female Juvenile, \code{FS}: Female Sub-adult, \code{FA}: Female Adult, \code{FC}: Female Culling, \code{MB}: Male Birth, \code{MJ}: Male Juvenile, \code{MS}: Male Sub-adult, \code{MA}: Male Adult, \code{MC}: Male Culling)}
#'   \item{cohort_stock_average}{Numeric vector of length 6. Average population size in each of the 6 sex–age cohorts over the year (# heads). Estimated from cohort_stock_start and cohort_stock_end_projected  (cohorts= \code{FJ}, \code{FS}, \code{FA}, \code{MJ}, \code{MS}, \code{MA})}
#'   \item{cohort_stock_annual_nondemographic}{Numeric vector of length 6. Annual number of animals diverted from the demographic pathway into the non-demographic pathway (# heads), disaggregated by demographic sex–age cohorts (cohorts= \code{FJ}, \code{FS}, \code{FA}, \code{MJ}, \code{MS}, \code{MA}).}
#'   \item{cohort_offtake_heads}{Numeric vector of length 10. Total number of animals removed from the herd over the year, by 10 sex–age cohorts (heads/year)
#'   (cohorts= \code{FB}: Female Birth, \code{FJ}: Female Juvenile, \code{FS}: Female Sub-adult, \code{FA}: Female Adult, \code{FC}: Female Culling, \code{MB}: Male Birth, \code{MJ}: Male Juvenile, \code{MS}: Male Sub-adult, \code{MA}: Male Adult, \code{MC}: Male Culling)}
#' }
#'
#' This function is part of the [run_demographic_herd_module()].
#'
#' @details
#' This projection step applies the same diversion logic used in the steady-state
#' solver, but over the explicit one-year simulated population trajectory. For
#' each eligible transition, the outgoing flow is partitioned into:
#' \itemize{
#'   \item animals that remain in the demographic pathway and enter the next demographic cohort
#'   \item animals diverted into the non-demographic pathway and accumulated in
#'   \code{cohort_stock_annual_nondemographic}
#' }
#'
#' The non-demographic totals returned by this function therefore represent the
#' annual entrant counts that can be passed downstream to the non-demographic herd
#' module.
#' 
#' @seealso
#' [run_demographic_herd_module()]
#'
#' @export
calc_projected_population_size <- function(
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
  validate_population_size_inputs(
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
  )
  validate_function_required_parameters("calc_projected_population_size", environment())

  # Calculate initial number of individuals in each of the 8 sex-age classes
  xini <- herd_size_total * herd_structure

  # Compute beginning, end (via growth rate), and average size for 6 sex-age classes
  size <- herd_size_total * cohort_share
  size_end <- (1 + growth_rate_herd) * size
  size_avg <- (size + size_end) / 2

  # Initialize all tracking vectors
  fem_birth <- fem_juv <- fem_sub <- fem_adult <- fem_cull <- numeric()
  mal_birth <- mal_juv <- mal_sub <- mal_adult <- mal_cull <- numeric()

  fem_birth_death <- fem_juv_death <- fem_sub_death <- fem_adult_death <- fem_cull_death <- numeric()
  mal_birth_death <- mal_juv_death <- mal_sub_death <- mal_adult_death <- mal_cull_death <- numeric()

  fem_juv_grow <- fem_sub_grow <- fem_adult_grow <- fem_cull_grow <- numeric()
  mal_juv_grow <- mal_sub_grow <- mal_adult_grow <- mal_cull_grow <- numeric()
  
  fem_juv_nondemo   <- fem_sub_nondemo   <- fem_adult_nondemo <- numeric()
  mal_juv_nondemo   <- mal_sub_nondemo   <- mal_adult_nondemo <- numeric()

  # Simulate daily dynamics over 366 days (leap year assumption)
  for (t in seq_len(366)) {
    if (t == 1) {
      # Initialize class sizes using xini and fecundity
      fem_juv_fec <- xini[["FJ"]]
      fem_sub_fec <- xini[["FS"]]
      fem_adult_fec <- xini[["FA"]]
      fem_cull_fec <- 0
      fem_birth_fec <- fem_adult_fec * fecundity_female

      mal_juv_fec <- xini[["MJ"]]
      mal_sub_fec <- xini[["MS"]]
      mal_adult_fec <- xini[["MA"]]
      mal_cull_fec <- 0
      mal_birth_fec <- fem_adult_fec * fecundity_male
    } else {
      # Update fecundity stage from previous day's transitions
      fem_juv_fec[t] <- fem_juv_grow[t - 1]
      fem_sub_fec[t] <- fem_sub_grow[t - 1]
      fem_adult_fec[t] <- fem_adult_grow[t - 1]
      fem_cull_fec[t] <- 0
      fem_birth_fec[t] <- fem_adult_fec[t] * fecundity_female

      mal_juv_fec[t] <- mal_juv_grow[t - 1]
      mal_sub_fec[t] <- mal_sub_grow[t - 1]
      mal_adult_fec[t] <- mal_adult_grow[t - 1]
      mal_cull_fec[t] <- 0
      mal_birth_fec[t] <- fem_adult_fec[t] * fecundity_male
    }

    if (t <= 365) {
      # Apply death rates
      fem_birth[t] <- fem_birth_fec[t] * (1 - probability_death[["FB"]] - probability_offtake[["FB"]])
      fem_juv[t] <- fem_juv_fec[t]   * (1 - probability_death[["FJ"]] - probability_offtake[["FJ"]])
      fem_sub[t] <- fem_sub_fec[t]   * (1 - probability_death[["FS"]] - probability_offtake[["FS"]])
      fem_adult[t] <- fem_adult_fec[t] * (1 - probability_death[["FA"]] - probability_offtake[["FA"]])
      fem_cull[t] <- fem_cull_fec[t]  * (1 - probability_death[["FC"]] - probability_offtake[["FC"]])

      mal_birth[t] <- mal_birth_fec[t] * (1 - probability_death[["MB"]] - probability_offtake[["MB"]])
      mal_juv[t] <- mal_juv_fec[t]   * (1 - probability_death[["MJ"]] - probability_offtake[["MJ"]])
      mal_sub[t] <- mal_sub_fec[t]   * (1 - probability_death[["MS"]] - probability_offtake[["MS"]])
      mal_adult[t] <- mal_adult_fec[t] * (1 - probability_death[["MA"]] - probability_offtake[["MA"]])
      mal_cull[t] <- mal_cull_fec[t]  * (1 - probability_death[["MC"]] - probability_offtake[["MC"]])

      # Apply offtake rates
      fem_birth_death[t] <- probability_offtake[["FB"]] * fem_birth_fec[t]
      fem_juv_death[t] <- probability_offtake[["FJ"]] * fem_juv_fec[t]
      fem_sub_death[t] <- probability_offtake[["FS"]] * fem_sub_fec[t]
      fem_adult_death[t] <- probability_offtake[["FA"]] * fem_adult_fec[t]
      fem_cull_death[t] <- probability_offtake[["FC"]] * fem_cull_fec[t]

      mal_birth_death[t] <- probability_offtake[["MB"]] * mal_birth_fec[t]
      mal_juv_death[t] <- probability_offtake[["MJ"]] * mal_juv_fec[t]
      mal_sub_death[t] <- probability_offtake[["MS"]] * mal_sub_fec[t]
      mal_adult_death[t] <- probability_offtake[["MA"]] * mal_adult_fec[t]
      mal_cull_death[t] <- probability_offtake[["MC"]] * mal_cull_fec[t]

      # Transition
      # Female juvenile transition into the female sub-adult cohort
      fem_juv_grow[t] <- fem_birth[t] + (1 - probability_growth[["FJ"]]) * fem_juv[t]
      fem_juv_to_sub_total <- probability_growth[["FJ"]] * fem_juv[t]
      fem_juv_nondemo[t]  <- proportion_nondemographic[["FJ"]] * fem_juv_to_sub_total
      fem_juv_to_sub  <- (1 - proportion_nondemographic[["FJ"]]) * fem_juv_to_sub_total
      
      # Female sub-adult stock update
      fem_sub_grow[t] <- fem_juv_to_sub + (1 - probability_growth[["FS"]]) * fem_sub[t]
      
      # Female sub-adult transition into the female adult cohort
      fem_sub_to_adult_total <- probability_growth[["FS"]] * fem_sub[t]
      fem_sub_nondemo[t]    <- proportion_nondemographic[["FS"]] * fem_sub_to_adult_total
      fem_sub_to_adult  <- (1 - proportion_nondemographic[["FS"]]) * fem_sub_to_adult_total
      
      # Female adult stock update
      fem_adult_grow[t] <- fem_sub_to_adult + (1 - probability_growth[["FA"]]) * fem_adult[t]
      
      # Female adult transition into the female culling cohort
      fem_adult_to_cull_total <- probability_growth[["FA"]] * fem_adult[t]
      fem_adult_nondemo[t] <- proportion_nondemographic[["FA"]] * fem_adult_to_cull_total
      fem_adult_to_cull  <- (1 - proportion_nondemographic[["FA"]]) * fem_adult_to_cull_total
      
      fem_cull_grow[t] <- fem_adult_to_cull
      
      
      # Male juvenile transition into the male sub-adult cohort
      mal_juv_grow[t] <- mal_birth[t] + (1 - probability_growth[["MJ"]]) * mal_juv[t]
      mal_juv_to_sub_total <- probability_growth[["MJ"]] * mal_juv[t]
      mal_juv_nondemo[t]  <- proportion_nondemographic[["MJ"]] * mal_juv_to_sub_total
      mal_juv_to_sub  <- (1 - proportion_nondemographic[["MJ"]]) * mal_juv_to_sub_total
      
      # Male sub-adult stock update
      mal_sub_grow[t] <- mal_juv_to_sub + (1 - probability_growth[["MS"]]) * mal_sub[t]
      
      # Male sub-adult transition into the male adult cohort
      mal_sub_to_adult_total <- probability_growth[["MS"]] * mal_sub[t]
      mal_sub_nondemo[t]    <- proportion_nondemographic[["MS"]] * mal_sub_to_adult_total
      mal_sub_to_adult  <- (1 - proportion_nondemographic[["MS"]]) * mal_sub_to_adult_total
      
      # Male adult stock update
      mal_adult_grow[t] <- mal_sub_to_adult + (1 - probability_growth[["MA"]]) * mal_adult[t]
      
      # Male adult transition into the male culling cohort
      mal_adult_to_cull_total <- probability_growth[["MA"]] * mal_adult[t]
      mal_adult_nondemo[t]   <- proportion_nondemographic[["MA"]] * mal_adult_to_cull_total
      mal_adult_to_cull  <- (1 - proportion_nondemographic[["MA"]]) * mal_adult_to_cull_total
      
      mal_cull_grow[t] <- mal_adult_to_cull
      
    }
  }

  # Compute offtake and final sizes
  offtake <- c(
    sum(fem_birth_death), sum(fem_juv_death), sum(fem_sub_death), sum(fem_adult_death), sum(fem_cull_grow),
    sum(mal_birth_death), sum(mal_juv_death), sum(mal_sub_death), sum(mal_adult_death), sum(mal_cull_grow)
  )

  size_end_exact <- c(
    fem_birth_fec[366], fem_juv_fec[366], fem_sub_fec[366], fem_adult_fec[366],
    fem_cull_fec[366],
    mal_birth_fec[366], mal_juv_fec[366], mal_sub_fec[366], mal_adult_fec[366],
    mal_cull_fec[366]
  )
  
  # Extract total size_nondemo over the assessment period (1 y)
  cohort_stock_annual_nondemographic <- c(
    FJ = sum(fem_juv_nondemo,   na.rm = TRUE),
    FS = sum(fem_sub_nondemo,   na.rm = TRUE),
    FA = sum(fem_adult_nondemo, na.rm = TRUE),
    MJ = sum(mal_juv_nondemo,   na.rm = TRUE),
    MS = sum(mal_sub_nondemo,   na.rm = TRUE),
    MA = sum(mal_adult_nondemo, na.rm = TRUE)
  )

  names(size_end_exact) <- names(offtake) <- c(
    "FB", "FJ", "FS", "FA", "FC", "MB", "MJ", "MS", "MA", "MC"
  )
  names(size) <- names(size_end) <- names(size_avg) <- names(cohort_stock_annual_nondemographic) <- c(
    "FJ", "FS", "FA", "MJ", "MS", "MA"
  )

  return(
    list(
      cohort_stock_start = size,
      cohort_stock_end_projected = size_end,
      cohort_stock_end_exact_simulated = size_end_exact,
      cohort_stock_average = size_avg,
      cohort_stock_annual_nondemographic = cohort_stock_annual_nondemographic,
      cohort_offtake_heads = offtake
    )
  )
}

#' Summarise offtake and stock Variation for a steady-state year
#'
#' Calculates annual offtake quantities and rates, as well as stock variation and their combined values
#' across 6 sex-age classes based on steady-state population projections. The steady state is defined as a constant
#' sex–age cohort structure over time, with population size potentially growing or declining at a constant rate.
#'
#' @param cohort_stock_start Numeric vector of length 6. Population size in each of the 6 sex–age cohorts at the start of the year (# heads). (cohorts= \code{FJ}, \code{FS}, \code{FA}, \code{MJ}, \code{MS}, \code{MA})
#' @param cohort_stock_end_projected Numeric vector of length 6. Population size in each of the 6 sex–age cohorts at the end of the year, projected using the steady-state growth rate (# heads). (cohorts= \code{FJ}, \code{FS}, \code{FA}, \code{MJ}, \code{MS}, \code{MA})
#' @param cohort_stock_average Numeric vector of length 6. Average population size in each of the 6 sex–age cohorts over the year (# heads). Estimated from cohort_stock_start and cohort_stock_end_projected  (cohorts= \code{FJ}, \code{FS}, \code{FA}, \code{MJ}, \code{MS}, \code{MA})
#' @param cohort_offtake_heads Numeric vector of length 10. Total number of animals removed from the herd over the year, by 10 sex–age cohorts (heads/year)
#' (cohorts= \code{FB}: Female Birth, \code{FJ}: Female Juvenile, \code{FS}: Female Sub-adult, \code{FA}: Female Adult, \code{FC}: Female Culling, \code{MB}: Male Birth, \code{MJ}: Male Juvenile, \code{MS}: Male Sub-adult, \code{MA}: Male Adult, \code{MC}: Male Culling)
#' @param simulation_duration Numeric. Length of the assessment period (days).
#'
#' @return A named list with:
#' \describe{
#'   \item{stock_variation_heads}{Numeric vector of length 6. Change in population size between the start and end of the year for each sex–age cohort (# heads) (cohorts= \code{FJ}, \code{FS}, \code{FA}, \code{MJ}, \code{MS}, \code{MA}).}
#'   \item{offtake_heads}{Numeric vector of length 6. Total number of animals removed
#'   from each cohort over the full 365-day simulation horizon (# heads/year).}
#'   \item{offtake_heads_assessment}{Numeric vector of length 6. Total number of animals
#'   removed from each cohort over the assessment period (# heads/assessment period).}
#'   \item{offtake_rate_to_stock_start}{Numeric vector of length 6. Offtake rate relative to the starting population size in each sex–age cohort (fraction) (cohorts= \code{FJ}, \code{FS}, \code{FA}, \code{MJ}, \code{MS}, \code{MA}) }
#'   \item{offtake_rate_to_stock_average}{Numeric vector of length 6. Offtake rate relative to the average population size in each sex–age cohort (fraction) (cohorts= \code{FJ}, \code{FS}, \code{FA}, \code{MJ}, \code{MS}, \code{MA})}
#'   \item{offtake_stock_variation_heads}{Numeric vector of length 6. Sum of offtake and stock variation for each sex–age cohort over the year (# heads) (cohorts= \code{FJ}, \code{FS}, \code{FA}, \code{MJ}, \code{MS}, \code{MA})}
#'   \item{offtake_stock_plus_variation_rate_to_stock_start}{Numeric vector of length 6. Offtake plus stock-variation rate relative to starting population size (fraction) (cohorts= \code{FJ}, \code{FS}, \code{FA}, \code{MJ}, \code{MS}, \code{MA})}
#'   \item{offtake_stock_plus_variation_rate_to_stock_average}{Numeric vector of length 6.  Offtake plus stock-variation rate relative to average population size (fraction) (cohorts= \code{FJ}, \code{FS}, \code{FA}, \code{MJ}, \code{MS}, \code{MA})}
#' }
#'
#' This function is part of the [run_demographic_herd_module()].
#' 
#' @seealso
#' [run_demographic_herd_module()]
#'
#' @export
calc_summary_offtake <- function(
    cohort_stock_start,
    cohort_stock_end_projected,
    cohort_stock_average,
    cohort_offtake_heads,
    simulation_duration
) {
  validate_offtake_summary_inputs(
    cohort_stock_start,
    cohort_stock_end_projected,
    cohort_stock_average,
    cohort_offtake_heads,
    simulation_duration
  )

  # Aggregate offtake: collapse 10 sex-age classes into 6
  offtake_heads <- c(
    FJ = sum(cohort_offtake_heads[c("FB", "FJ")]),
    FS = cohort_offtake_heads["FS"],
    FA = sum(cohort_offtake_heads[c("FA", "FC")]),
    MJ = sum(cohort_offtake_heads[c("MB", "MJ")]),
    MS = cohort_offtake_heads["MS"],
    MA = sum(cohort_offtake_heads[c("MA", "MC")])
  )

  # Offtake rates
  offtake_rate_to_stock_start <- offtake_heads / cohort_stock_start
  offtake_rate_to_stock_average <- offtake_heads / cohort_stock_average

  # Calculate stock variation for each sex-age class from numbers at
  # beginning and end of a steady-state year
  stock_variation_heads <- cohort_stock_end_projected - cohort_stock_start

  # Calculate sum of offtake and stock variation (sv),
  # then calculate the rate for start and average cohort sizes:
  # Offtake + stock variation (SV), and corresponding rates
  offtake_stock_variation_heads <- stock_variation_heads + offtake_heads
  offtake_stock_plus_variation_rate_to_stock_start <- offtake_stock_variation_heads / cohort_stock_start
  offtake_stock_plus_variation_rate_to_stock_average <- offtake_stock_variation_heads / cohort_stock_average

  # Calculate the scaled offtake number by simulation_duration
  # If simulation_duration = 365 this variable will be equal to offtake_number

  offtake_heads_assessment <- offtake_heads / 365 * simulation_duration

  # Assign names
  names(stock_variation_heads) <- names(offtake_heads) <- names(offtake_heads_assessment) <-
    names(offtake_rate_to_stock_start) <- names(offtake_rate_to_stock_average) <-
    names(offtake_stock_variation_heads) <- names(offtake_stock_plus_variation_rate_to_stock_start) <-
    names(offtake_stock_plus_variation_rate_to_stock_average) <- gleam_cohorts_demographic

  return(
    list(
      stock_variation_heads = stock_variation_heads,
      offtake_heads = offtake_heads,
      offtake_heads_assessment = offtake_heads_assessment,
      offtake_rate_to_stock_start = offtake_rate_to_stock_start,
      offtake_rate_to_stock_average = offtake_rate_to_stock_average,
      offtake_stock_variation_heads = offtake_stock_variation_heads,
      offtake_stock_plus_variation_rate_to_stock_start = offtake_stock_plus_variation_rate_to_stock_start,
      offtake_stock_plus_variation_rate_to_stock_average = offtake_stock_plus_variation_rate_to_stock_average
    )
  )
}
