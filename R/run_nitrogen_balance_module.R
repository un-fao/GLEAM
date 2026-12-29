#' Run Nitrogen Balance Module Pipeline
#'
#' Calculates cohort-level daily nitrogen intake, retention, and excretion (kg N/head/day)
#' by applying IPCC Tier 2 approach.
#'
#' @param cohort_level_data data.table. Cohort-level input table with the following data requirement:
#'  \describe{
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
#'     \item{nondemo_productive_phase_id}{Numeric. Optional productive phase identifier
#'     for non-demographic cohorts (\code{FN}, \code{MN}). Takes value \code{1} for
#'     phase 1 and optionally \code{2} for phase 2.}
#'     \item{is_egg_producing}{Logical. Cohort-level flag identifying egg-producing
#'     \code{CHK} cohorts. This can be \code{TRUE} only for \code{FA} and for \code{FN}
#'     with \code{nondemo_productive_phase_id = 2}.}
#'     \item{ration_intake}{Numeric. Average daily dry matter intake of feed (kg DM/head/day).}
#'     \item{ration_nitrogen}{Numeric. Average nitrogen content of diet (kg N/kg DM).}
#'     \item{daily_weight_gain}{Numeric. Average live weight gain of the cohort over the cohort stage (kg/head/day).}
#'     \item{cohort_duration_days}{Numeric. Amount of time that each animal spends in a specific cohort (days). For \code{CHK}, suggested value for \code{FJ} and \code{MJ} cohorts: 3 days.}
#'   }
#'
#' @param herd_level_data data.table. Herd-level input table (one row per \code{herd_id}) with
#' the following data requirement:
#'   \describe{
#'    \item{herd_id}{Character. Unique identifier for the herd, repeated for each cohort belonging
#'     to the same herd.}
#'     \item{species_short}{Character. Code identifying the livestock species.
#'         Supported values include:
#'         \itemize{
#'         \item \code{PGS}: pigs
#'         \item \code{CML}: camels
#'         \item \code{CTL}: cattle
#'         \item \code{BFL}: buffalo
#'         \item \code{SHP}: sheep
#'         \item \code{GTS}: goats
#'         \item \code{CHK}: chickens
#'         }}
#'    \item{milk_protein_fraction}{Numeric. Milk protein fraction (kg protein / kg milk).
#'    Required only for species = CML, CTL, BFL, SHP, and GTS.}
#'     \item{milk_yield_day}{Numeric. Average milk yield per milk-producing animal during
#'     the assessment duration (kg/head/day). This value is calculated as the total quantity
#'     of milk produced for human consumption by milk-producing animals during the assessment period,
#'     divided by the number of milk-producing animals, and the length of the assessment period (days).
#'     Required only for species = CML, CTL, BFL, SHP, and GTS.}
#'     \item{lactating_females_fraction}{Numeric. Proportion of adult females that are lactating during the assessment period (fraction).
#'     Required only for species = CML, CTL, BFL, SHP, and GTS.}
#'     \item{fibre_yield_year}{Numeric. Annual production yield of fibre, such as
#'     wool, cashmere, mohair (kg/head/year).
#'     Required only for species = CML, SHP, and GTS.}
#'     \item{offspring_per_reproductive_event}{Numeric. Average number of offspring born
#'     per parturition (# offspring/parturition). For chickens, hatchability of eggs
#'     laid for reproduction, calculated as the number of chicks hatched divided by the
#'     number of eggs laid for reproduction (fraction).}
#'     \item{reproductive_rate}{Numeric. Average annual number of parturitions per
#'     reproductive female (# parturitions/reproductive female/year). For chickens,
#'     annual number of eggs laid for reproduction per breeding hen (# eggs/hen/year).}
#'     \item{live_weight_at_weaning}{Numeric. Live weight of the animal at weaning (kg).}
#'     \item{live_weight_at_birth}{Numeric. Live weight of the animal at birth (kg).}
#'     \item{pregnancy_duration}{Numeric. Duration of pregnancy period (days).}
#'     \item{egg_average_weight}{Numeric. Average egg weight (kg/egg).}
#'     \item{egg_human_consumption_yield}{Numeric. Number of eggs produced for human consumption in one year by hen (eggs/year/animal). Used for \code{CHK}.}
#'   }
#'
#' @param show_indicator Logical. Whether to display progress indicators during simulation.
#'   Defaults to `TRUE`.
#'
#' @param validate_inputs Controls input validation (default \code{TRUE}).
#'   Set to \code{FALSE} to skip input validation. This is not recommended,
#'   except for large datasets or repeated runs using inputs that have already
#'   been validated. A warning is issued when validation is disabled. Invalid
#'   inputs may lead to incorrect results or calculation errors.
#'
#' @return A \code{data.table} with the original cohort-level input columns plus the
#'   following new variables. If \code{nondemo_productive_phase_id} is present in
#'   the input, the returned table preserves phase-specific rows for \code{FN} and
#'   \code{MN}:
#'   \describe{
#'     \item{nitrogen_intake}{Numeric. Daily nitrogen intake (kg N/head/day).}
#'     \item{nitrogen_retention}{Numeric. Daily nitrogen retention in animal body
#'     tissues and products (e.g., growth, pregnancy, milk...) (kg N/head/day)}
#'     \item{nitrogen_excretion}{Numeric. Daily nitrogen excretion (kg N/head/day).}
#'   }
#'
#' @details
#' This function represents the intermediate module of the Global Livestock Environmental
#' Assessment Model (GLEAM) computational pipeline [run_gleam()] to compute the nitrogen balance.
#' The function joins \code{cohort_level_data} with \code{herd_level_data} by \code{herd_id},
#' uses \code{species_short} directly for all species-specific nitrogen balance calculations,
#' and computes cohort-level nitrogen balance components following the IPCC Tier 2 structure.
#'
#' The following calculation sequence is applied:
#' \enumerate{
#'   \item Daily nitrogen intake is computed using \code{\link{calc_nitrogen_intake}}
#'   from \code{ration_intake} and \code{ration_nitrogen}.
#'   \item Daily nitrogen retention is computed using \code{\link{calc_nitrogen_retention}}
#'   from cohort-level and herd-level species parameters.
#'   \item Daily nitrogen excretion is computed using \code{\link{calc_nitrogen_excretion}}
#'   as intake minus retention (species-specific validation applied).
#' }
#'
#' @seealso
#' \code{\link{run_gleam}},
#' \code{\link{calc_nitrogen_intake}},
#' \code{\link{calc_nitrogen_retention}},
#' \code{\link{calc_nitrogen_excretion}}
#'
#' @examples
#' \donttest{
#' # Load nitrogen balance inputs (cohort and herd-level)
#' nitrogen_balance_chrt_dt <- data.table::fread(system.file(
#'   "extdata/run_modules_examples/nitrogen_balance_input_chrt_data.csv",
#'   package = "gleam"
#' ))
#' nitrogen_balance_hrd_dt <- data.table::fread(system.file(
#'   "extdata/run_modules_examples/nitrogen_balance_input_hrd_data.csv",
#'   package = "gleam"
#' ))
#'
#' # Run nitrogen balance calculations
#' results <- run_nitrogen_balance_module(
#'   cohort_level_data = nitrogen_balance_chrt_dt,
#'   herd_level_data = nitrogen_balance_hrd_dt
#' )
#'
#' # Compare daily nitrogen retention and excretion per adult female
#' # across the five milk-producing species.
#' balance <- merge(results, nitrogen_balance_hrd_dt, by = "herd_id")
#' subset(
#'   balance, cohort_short == "FA" & lactating_females_fraction > 0,
#'   select = c(herd_id, species_short, lactating_females_fraction,
#'              nitrogen_retention, nitrogen_excretion)
#' )
#' }
#'
#' @export
#'
#' @importFrom data.table := .I
run_nitrogen_balance_module <- function(
    cohort_level_data,
    herd_level_data,
    show_indicator = TRUE,
    validate_inputs = TRUE
) {
  restore_validation <- setup_validation(validate_inputs)
  on.exit(restore_validation(), add = TRUE)
  cohort_level_data <- data.table::as.data.table(cohort_level_data)
  herd_level_data <- data.table::as.data.table(herd_level_data)
  # --- Step 1: Validate inputs ------------------------------------------------
  validate_run_nitrogen_balance_module_inputs(cohort_level_data, herd_level_data)

  if (show_indicator) {
    cli::cli_status("\U1F552 Calculating nitrogen balance, please wait\U2026")
  }

  # --- Step 2: Create working copies ------------------------------------------
  cohort_level_data <- data.table::copy(cohort_level_data)
  herd_level_data <- data.table::copy(herd_level_data)

  # Resolve herd rows and unused inputs once for all requested cohorts.
  herd_parameters <- get_optional_parameters(
    herd_level_data, c(
      "species_short", "milk_protein_fraction",
      "milk_yield_day", "lactating_females_fraction", "fibre_yield_year",
      "offspring_per_reproductive_event", "reproductive_rate",
      "live_weight_at_weaning", "live_weight_at_birth",
      "pregnancy_duration", "egg_human_consumption_yield", "egg_average_weight"
    ), cohort_level_data
  )
  cohort_parameters <- get_optional_parameters(
    cohort_level_data, c(
      "cohort_duration_days", "nondemo_productive_phase_id", "is_egg_producing"
    )
  )

  # --- Step 3: Intake – N consumed per head/day -------------------------------
  cohort_level_data[
    ,
    nitrogen_intake := with_herd_context(cohort_level_data, .I, calc_nitrogen_intake(
      ration_intake = ration_intake,
      ration_nitrogen = ration_nitrogen
    )),
    by = .I
  ]

  # --- Step 4: Retention – N allocated to growth, milk, reproduction, fibre ---
  cohort_level_data[
    ,
    nitrogen_retention := with_herd_context(cohort_level_data, .I, calc_nitrogen_retention(
      species_short = herd_parameters$species_short[.I],
      cohort_short = cohort_short,
      nondemo_productive_phase_id = cohort_parameters$nondemo_productive_phase_id[.I],
      milk_protein_fraction = herd_parameters$milk_protein_fraction[.I],
      milk_yield_day = herd_parameters$milk_yield_day[.I],
      lactating_females_fraction = herd_parameters$lactating_females_fraction[.I],
      daily_weight_gain = daily_weight_gain,
      fibre_yield_year = herd_parameters$fibre_yield_year[.I],
      offspring_per_reproductive_event = herd_parameters$offspring_per_reproductive_event[.I],
      reproductive_rate = herd_parameters$reproductive_rate[.I],
      live_weight_at_weaning = herd_parameters$live_weight_at_weaning[.I],
      live_weight_at_birth = herd_parameters$live_weight_at_birth[.I],
      pregnancy_duration = herd_parameters$pregnancy_duration[.I],
      cohort_duration_days = cohort_parameters$cohort_duration_days[.I],
      egg_human_consumption_yield = herd_parameters$egg_human_consumption_yield[.I],
      egg_average_weight = herd_parameters$egg_average_weight[.I],
      is_egg_producing = cohort_parameters$is_egg_producing[.I]
    )),
    by = .I
  ]

  # --- Step 5: Excretion – N lost (intake - retention) ------------------------
  cohort_level_data[
    ,
    nitrogen_excretion := with_herd_context(cohort_level_data, .I, calc_nitrogen_excretion(
      species_short = herd_parameters$species_short[.I],
      nitrogen_intake = nitrogen_intake,
      nitrogen_retention = nitrogen_retention
    )),
    by = .I
  ]

  # Clear progress indicator if it was shown
  if (show_indicator) {
    cli::cli_status_clear()
    cli::cli_alert_success("Nitrogen balance calculation complete.")
  }

  return(cohort_level_data)
}
