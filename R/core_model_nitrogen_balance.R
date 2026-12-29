#' Calculate daily nitrogen intake
#'
#' Calculates the daily nitrogen intake per head (kg N/head/day) as the product of feed dry matter
#' intake (DMI) and diet nitrogen content. 
#'
#' @param ration_intake Numeric. Average daily dry matter intake of feed (kg DM/head/day).
#' @param ration_nitrogen Numeric. Average nitrogen content of diet (kg N/kg DM).
#'
#' @return Numeric. Daily nitrogen intake (kg N/head/day).
#' 
#' @details
#' This approach follows the IPCC Tier 2 approach and estimates \code{ration_intake}  as follows:
#'
#' \eqn{nitrogen\_intake = dry\_matter\_intake \times diet\_nitrogen}
#' 
#' This function is part of the [run_nitrogen_balance_module()].
#' 
#' @seealso
#' \code{\link{run_nitrogen_balance_module}},
#' \code{\link{calc_ration_intake}}, 
#' \code{\link{run_metabolic_energy_req_module}},
#' \code{\link{calc_ration_nitrogen_content}}, 
#' \code{\link{run_ration_quality_module}}
#'
#' @references
#' IPCC. (2019). \emph{2019 Refinement to the 2006 IPCC Guidelines for National Greenhouse Gas Inventories}, 
#' Chapter 10: Emissions from
#' Livestock and Manure Management. Equation 10.32.
#'
#' IPCC. (2006). \emph{2006 IPCC Guidelines for National Greenhouse Gas Inventories}, 
#' Chapter 10: Emissions from
#' Livestock and Manure Management. Equation 10.32.
#'
#' @export
calc_nitrogen_intake <- function(ration_intake, ration_nitrogen) {
  # Validate inputs
  validate_nitrogen_intake_inputs(ration_intake, ration_nitrogen)

  nitrogen_intake <- ration_intake * ration_nitrogen
  validate_param_range(nitrogen_intake)
  return(nitrogen_intake)
}

#' Calculate daily nitrogen retention
#'
#' Calculates daily nitrogen retention per animal by species and cohort (kg N/head/day).
#' Nitrogen retention represents the portion of consumed nitrogen that is
#' incorporated into animal products or body tissues.
#'
#' @param species_short Character. Code identifying the livestock species.
#'         Supported values include:
#'         \itemize{
#'         \item \code{PGS}: pigs
#'         \item \code{CML}: camels
#'         \item \code{CTL}: cattle
#'         \item \code{BFL}: buffalo
#'         \item \code{SHP}: sheep
#'         \item \code{GTS}: goats
#'         \item \code{CHK}: chickens
#'         }
#' @param cohort_short Character. Sex-specific cohort code describing the age and/or the
#'   production stage of the animals. Supported values include:
#'   \itemize{
#'     \item \code{FA}: adult females (from age at first parturition)
#'     \item \code{FS}: sub-adult females (from weaning to age at first parturition)
#'     \item \code{FJ}: juvenile females (from birth to weaning)
#'     \item \code{MA}: adult males (from age at first breeding)
#'     \item \code{MS}: sub-adult males (from weaning to age at first breeding)
#'     \item \code{MJ}: juvenile males (from birth to weaning)
#'     \item \code{FN}: non-demographic females
#'     \item \code{MN}: non-demographic males
#'   }
#' @param milk_protein_fraction Numeric. Milk protein fraction (kg protein / kg milk). 
#' Required only for species = CML, CTL, BFL, SHP, and GTS.
#' @param milk_yield_day Numeric. Average milk yield per milk-producing animal during 
#' the assessment duration (kg/head/day). This value is calculated as the total quantity 
#' of milk produced for human consumption by milk-producing animals during the assessment period, 
#' divided by the number of milk-producing animals, and the length of the assessment period (days). 
#' Required only for species = CML, CTL, BFL, SHP, and GTS.
#' @param daily_weight_gain Numeric. Average live weight gain of the cohort over the cohort stage (kg/head/day).
#' @param fibre_yield_year Numeric. Annual production yield of fibre, such as wool, cashmere, mohair (kg/head/year). 
#' Required only for species = CML, SHP, and GTS.
#' @param offspring_per_reproductive_event Numeric. Average number of offspring born per
#' parturition (# offspring/parturition). For chickens, hatchability of eggs laid for
#' reproduction, calculated as the number of chicks hatched divided by the number of
#' eggs laid for reproduction (fraction).
#' @param reproductive_rate Numeric. Average annual number of parturitions per
#' reproductive female (# parturitions/reproductive female/year). For chickens, annual
#' number of eggs laid for reproduction per breeding hen (# eggs/hen/year).
#' @param live_weight_at_weaning Numeric. Live weight of the animal at weaning (kg).
#' @param live_weight_at_birth Numeric. Live weight of the animal at birth (kg).
#' @param pregnancy_duration Numeric. Duration of pregnancy period (days).
#' @param cohort_duration_days Numeric. Amount of time that each animal spends in a specific cohort (days). For \code{CHK}, suggested value for \code{FJ} and \code{MJ} cohorts: 3 days.
#' @param egg_human_consumption_yield Numeric. Number of eggs produced for human
#'   consumption in one year by hen (eggs/year/animal). Used for \code{CHK}.
#' @param egg_average_weight Numeric. Average egg weight (kg/egg).
#' @param nondemo_productive_phase_id Numeric. Optional productive phase identifier for
#'   non-demographic cohorts (\code{FN}, \code{MN}). Takes value \code{1} for phase 1
#'   and optionally \code{2} for phase 2.
#' @param is_egg_producing Logical. Cohort-level flag identifying egg-producing
#'   \code{CHK} cohorts. This can be \code{TRUE} only for \code{FA} and for \code{FN}
#'   with \code{nondemo_productive_phase_id = 2}.
#' @param lactating_females_fraction Numeric. Proportion of adult females that are lactating during the assessment period (fraction).
#' Required only for species = CML, CTL, BFL, SHP, and GTS.
#'
#' @return Numeric. Daily nitrogen retention in animal body tissues and products
#' (e.g., growth, pregnancy, milk...) (kg N/head/day)
#'
#' @details
#' Species-specific nitrogen retention calculations are applied.
#'
#' \strong{For CTL, BFL, SHP, GTS, and CML}:
#'
#' Nitrogen retained in products and tissues is
#' computed consistent with the process described in the Technical paper
#' from MPI (Ministry for Primary Industries (MPI), 2025), where nitrogen retention is calculated as the sum of:
#' \itemize{
#'   \item nitrogen secreted in milk,
#'   \item nitrogen retained in live weight gain (tissue),
#'   \item nitrogen retained in fibre (for fibre-producing species).
#' }
#'
#' Coefficients for nitrogen content of deposited tissue, fibre, and milk
#' are derived from Chapter 5 (Nitrogen Excretion) of the MPI Technical paper.
#'
#' The following constants are used:
#' \itemize{
#'   \item \strong{Tissue nitrogen content (\code{tissue_n})}
#'     \itemize{
#'       \item \code{CTL} and \code{BFL}: \strong{0.0326 kg N/kg live weight}
#'       \item \code{SHP}, \code{GTS} and \code{CML}:
#'         \strong{0.026 kg N/kg live weight}
#'     }
#'   \item \strong{Fibre nitrogen content (\code{fibre_n})}
#'     \itemize{
#'       \item \code{SHP}, \code{GTS} and \code{CML}:
#'       \strong{0.134 kg N/kg fibre}
#'      } 
#'   \item \strong{Milk nitrogen content (\code{milk_n})}:
#'     \itemize{
#'       \item \code{CTL}, \code{BFL}, \code{SHP}, \code{GTS} and \code{CML}:
#'     derived from \code{milk_protein_fraction} using a protein-to-nitrogen conversion factor
#'     of \strong{6.25 kg protein/kg nitrogen}. Milk yield is multiplied by
#'     \code{lactating_females_fraction} to express milk nitrogen per adult female.
#'     }
#'     }
#' 
#' \strong{For PGS}
#'
#' Nitrogen retention is calculated following the IPCC (2019) Tier 2 equations
#' for swine (Equations 10.33A and 10.33B).
#'
#' Nitrogen retention includes nitrogen retained in:
#' \itemize{
#'   \item live weight gain (tissue),
#'   \item reproductive outputs (conceptus and weaned offspring).
#' }
#'
#' In this implementation:
#' \itemize{
#'   \item Nitrogen content of live weight gain is assumed to be
#'     \strong{\code{0.025} kg N/kg live weight}.
#'   \item Protein digestibility fraction is assumed to be
#'    \strong{ \code{0.98} (dimensionless)}.
#'   \item For breeding cohorts, the reproductive component is represented by 
#'     annual nitrogen retention in conceptus and weaned offspring,
#'     expressed as a daily average by distributing the annual value uniformly 
#'     over the year (365 days). 
#'   \item A constant factor of \strong{ \code{0.806} (dimensionless)} 
#'     is applied to piglets' live weight gain to correct for their higher nitrogen 
#'     content per unit of live weight gain, following IPCC (2019).  
#' }
#'
#' \strong{For CHK}:
#'
#' Nitrogen retention includes growth and egg deposition. Reproductive eggs
#' are included for \code{FA} regardless of the food-egg flag. Eggs for human
#' consumption are included only when \code{is_egg_producing = TRUE}:
#'
#' \deqn{nitrogen\_retention = growth\_component + egg\_component}
#'
#' with:
#'
#' \deqn{growth\_component = daily\_weight\_gain \times 0.032}
#'
#' and:
#'
#' \deqn{
#' egg\_component =
#' (human\_consumption\_eggs\_head\_day + reproductive\_eggs\_head\_day)
#' \times egg\_average\_weight \times 0.02
#' }
#' Human-consumption eggs per head per day equal
#' \code{egg_human_consumption_yield / 365} when the food-egg flag is true,
#' and zero otherwise. Reproductive eggs per head per day equal
#' \code{reproductive_rate / 365} for \code{FA}, and zero for other cohorts.
#'
#' The coefficient 0.032 represents nitrogen retained in live-weight gain
#' (kg N/kg live weight), following Lessire (2004). The coefficient 0.02
#' represents nitrogen content of egg mass (kg N/kg egg mass), based on the egg
#' protein composition summarized by Caffa et al. (2025). As implemented in the
#' poultry pathway, the food-egg component is activated by the cohort-level
#' \code{is_egg_producing} flag. Validation restricts this flag to demographic
#' laying hens (\code{FA}) and to non-demographic \code{FN} phase 2 when
#' intensive layers are modeled outside the demographic structure.
#'
#' This function is part of the [run_nitrogen_balance_module()].
#' 
#' @seealso
#' \code{\link{run_nitrogen_balance_module}}
#'
#'@references
#' Ministry for Primary Industries (MPI). (2025).
#' \emph{Detailed methodologies for agricultural greenhouse gas emission calculation:
#' Methodology for calculation of New Zealand’s agricultural greenhouse gas emissions}
#' (Version 11). MPI Technical Paper, Wellington, New Zealand. Chapter 5.
#'
#' IPCC. (2019). \emph{2019 Refinement to the 2006 IPCC Guidelines for National
#' Greenhouse Gas Inventories}, Chapter 10: Emissions from
#' Livestock and Manure Management. Equation 10.33A, 10.33B.
#'
#' IPCC. (2006). \emph{2006 IPCC Guidelines for National Greenhouse Gas Inventories}, Chapter 10: Emissions from
#' Livestock and Manure Management. Equation 10.33.
#'
#' Caffa, I., Proietti, E., Turrini, F., Borgarelli, C., Ferrando, M. R.,
#' Formisano, E., ... & Pisciotta, L. (2025). Nutritional Aspects of Eggs for a
#' Healthy and Sustainable Consumption: A Narrative Review. \emph{Food Science &
#' Nutrition}, 13(9), e70285.
#'
#' Lessire, M. (2004). Nutritional values for poultry. In \emph{Tables of
#' composition and nutritional value of feed materials} (pp. 37-42). Wageningen
#' Academic.
#'
#' @examples
#' # Herd 1 in the mixed example. Four in ten adult cows are lactating.
#' # Each lactating cow produces 27.9 kg of milk per day.
#' calc_nitrogen_retention(
#'   species_short = "CTL", cohort_short = "FA",
#'   milk_yield_day = 27.9, lactating_females_fraction = 0.4,
#'   milk_protein_fraction = 0.031, daily_weight_gain = 0
#' )
#' # 27.9 * 0.4 * 0.031 / 6.25 = 0.0553536 kg N per adult cow per day
#'
#' @export
calc_nitrogen_retention <- function(
    species_short,
    cohort_short,
    milk_protein_fraction = NA_real_,
    milk_yield_day = NA_real_,
    daily_weight_gain = NA_real_,
    fibre_yield_year = NA_real_,
    offspring_per_reproductive_event = NA_real_,
    reproductive_rate = NA_real_,
    live_weight_at_weaning = NA_real_,
    live_weight_at_birth = NA_real_,
    pregnancy_duration = NA_real_,
    cohort_duration_days = NA_real_,
    egg_human_consumption_yield = NA_real_,
    egg_average_weight = NA_real_,
    nondemo_productive_phase_id = NA_real_,
    is_egg_producing = FALSE,
    lactating_females_fraction = NA_real_
) {
  # Validate inputs
  validate_nitrogen_retention_inputs(
    species_short, cohort_short, milk_protein_fraction, milk_yield_day,
    daily_weight_gain, fibre_yield_year, offspring_per_reproductive_event, reproductive_rate,
    live_weight_at_weaning, live_weight_at_birth, pregnancy_duration, cohort_duration_days,
    egg_human_consumption_yield, egg_average_weight,
    nondemo_productive_phase_id, is_egg_producing, lactating_females_fraction
  )
  validate_function_required_parameters("calc_nitrogen_retention", environment(), species_filter = species_short, cohort_filter = cohort_short)

  if (species_short %in% gleam_species_milk_producers) {
    tissue_n <- ifelse(species_short %in% c("CTL", "BFL"), 0.0326, 0.026)
    milk_n <- milk_protein_fraction / 6.25
    fibre_n <- 0.134

    milk_comp <- if (!is.na(milk_yield_day) &&
      cohort_short == "FA" && milk_yield_day > 0) {
      milk_yield_day * lactating_females_fraction * milk_n
    } else {
      0
    }
    growth_comp <- if (!is.na(daily_weight_gain) && daily_weight_gain > 0) daily_weight_gain * tissue_n else 0
    fibre_comp <- if (!is.na(fibre_yield_year) &&
      cohort_short %in% c("FA", "FS", "MA", "MS", "FN", "MN") &&
      species_short %in% c("SHP", "GTS", "CML") &&
      fibre_yield_year > 0) {
      fibre_yield_year / 365 * fibre_n
    } else {
      0
    }

    nitrogen_retention <- milk_comp + growth_comp + fibre_comp

  } else if (species_short == "PGS") {
    if (cohort_short == "FA") {
      nitrogen_retention <- (
        (0.025 * offspring_per_reproductive_event * reproductive_rate * (live_weight_at_weaning - live_weight_at_birth) / 0.98 +
           0.025 * offspring_per_reproductive_event * reproductive_rate * live_weight_at_birth) / 365
      )
    } else if (cohort_short == "FS") {
      nitrogen_retention <- 0.025 * daily_weight_gain +
            (0.025 * offspring_per_reproductive_event *  (pregnancy_duration / cohort_duration_days)  * live_weight_at_birth / 0.806) / 365
    } else {
      nitrogen_retention <- 0.025 * daily_weight_gain
    }
  } else if (species_short == "CHK") {
    growth_n <- 0.032
    egg_n <- 0.02

    growth_comp <- if (!is.na(daily_weight_gain) && daily_weight_gain > 0) {
      daily_weight_gain * growth_n
    } else {
      0
    }

    egg_comp <- if (cohort_short == "FA" || isTRUE(is_egg_producing)) {
      human_consumption_eggs_head_day <- if (isTRUE(is_egg_producing)) {
        egg_human_consumption_yield / 365
      } else {
        0
      }
      reproductive_eggs_head_day <- if (cohort_short == "FA") {
        reproductive_rate / 365
      } else {
        0
      }
      egg_mass_day <- (human_consumption_eggs_head_day + reproductive_eggs_head_day) * egg_average_weight
      egg_mass_day * egg_n
    } else {
      0
    }

    nitrogen_retention <- growth_comp + egg_comp

  }

  return(nitrogen_retention)
}

#' Calculate daily nitrogen excretion
#'
#' Calculates daily nitrogen excretion per animal (kg N/head/day) as the difference between
#' nitrogen intake and nitrogen retention.
#'
#' @param species_short Character. Code identifying the livestock species.
#'         Supported values include:
#'         \itemize{
#'         \item \code{PGS}: pigs
#'         \item \code{CML}: camels
#'         \item \code{CTL}: cattle
#'         \item \code{BFL}: buffalo
#'         \item \code{SHP}: sheep
#'         \item \code{GTS}: goats
#'         \item \code{CHK}: chickens
#'         }
#' @param nitrogen_intake Numeric. Daily nitrogen intake (kg N/head/day).
#' @param nitrogen_retention Numeric. Daily nitrogen retention in animal body
#' tissues and products (e.g., growth, pregnancy, milk...) (kg N/head/day).
#'
#' @return Numeric. Daily nitrogen excretion (kg N/head/day).
#' 
#' @details
#' Nitrogen excretion represents the fraction of consumed nitrogen that is not
#' retained in animal tissues or products and is therefore excreted in urine
#' and dung.
#'
#' Nitrogen excretion is calculated as:
#'
#' \eqn{nitrogen\_excretion = nitrogen\_intake - nitrogen\_retention}
#'
#' where all quantities are expressed in kg N/head/day.
#'
#' This quantity forms the basis for subsequent calculations of nitrous oxide
#' (N2O) emissions from manure management under
#' the IPCC Tier 2 methodology.
#' 
#'
#' @references
#' IPCC. (2019). \emph{2019 Refinement to the 2006 IPCC Guidelines for National
#' Greenhouse Gas Inventories}, Chapter 10: Emissions from
#' Livestock and Manure Management. Equation 10.31A.
#'
#' This function is part of the [run_nitrogen_balance_module()].
#' 
#' @seealso
#' \code{\link{run_nitrogen_balance_module}},
#' \code{\link{calc_nitrogen_retention}}
#'
#' @export
calc_nitrogen_excretion <- function(
    species_short,
    nitrogen_intake,
    nitrogen_retention
) {
  # Validate inputs
  validate_nitrogen_excretion_inputs(species_short, nitrogen_intake, nitrogen_retention)

  nitrogen_excretion <- nitrogen_intake - nitrogen_retention
  return(nitrogen_excretion)
}
