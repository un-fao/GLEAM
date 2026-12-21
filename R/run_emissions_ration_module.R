#' Run Emissions from Feed Production Module Pipeline
#'
#' Computes cohort-level average greenhouse gas (GHG) emission factors from feed production by
#' weighting emission factors of individual feed components by diet composition.
#' Returns diet-level average GHG emission factors by gas and emission source for each cohort.
#'
#' @param rations_share data.table. Cohort-level feed ration composition shares with the
#'   following minimum data requirement:
#'   \describe{
#'     \item{herd_id}{Character. Unique identifier for the herd, repeated for each
#'     cohort belonging to the same herd.}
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
#'     \item{feed_id}{Character. Unique identifier for the feed component, used
#'     to join feed ration data with feed parameter tables.}
#'     \item{feed_name}{Character. Feed component name (optional, for readability and
#'     reporting). If provided, it should uniquely identify the same feed component as \code{feed_id}.}
#'     \item{feed_ration_fraction}{Numeric. Proportion of a specific feed component in the total ration, expressed as its fraction of diet dry matter intake (fraction).
#'     Within each herd_id and cohort, proportions should sum to 1.}
#'   }
#'
#' @param feed_emissions data.table. Emission factors of individual feed components with the
#'   following data requirement:
#'   \describe{
#'     \item{feed_id}{Character. Unique identifier for the feed component, used
#'     to join feed ration data with feed parameter tables.}
#'     \item{feed_name}{Character. Feed component name (optional, for readability and
#'     reporting). If provided, it should uniquely identify the same feed component as \code{feed_id}.}
#'     \item{co2_feed_fertilizer}{Numeric. Carbon dioxide (CO2) emission factor of a
#'     feed component, representing CO2 emissions from fertilizer manufacture in feed
#'     production, expressed per kilogram of dry matter intake (g CO2/kg DM).}
#'     \item{co2_feed_pesticides}{Numeric. Carbon dioxide (CO2) emission factor of a
#'     feed component, representing CO2 emissions from pesticide manufacture in feed
#'     production, expressed per kilogram of dry matter intake (g CO2/kg DM).}
#'     \item{co2_feed_crop_activities}{Numeric. Carbon dioxide (CO2) emission factor of a
#'     feed component, representing CO2 emissions from on-field agricultural activities in
#'     feed production, expressed per kilogram of dry matter intake (g CO2/kg DM).}
#'     \item{co2_feed_luc_nopeat}{Numeric. Carbon dioxide (CO2) emission factor of a
#'     feed component, representing CO2 emissions from land-use change in feed production
#'     (excluding peatland drainage), expressed per kilogram of dry matter intake (g CO2/kg DM).}
#'     \item{co2_feed_luc_peat}{Numeric. Carbon dioxide (CO2) emission factor of a
#'     feed component, representing CO2 emissions from peatland drainage in feed production,
#'     expressed per kilogram of dry matter intake (g CO2/kg DM).}
#'     \item{n2o_feed_fertilizer}{Numeric. Nitrous oxide (N2O) emission factor of a
#'     feed component, representing N2O emissions from fertilizer use in feed production,
#'     expressed per kg of dry matter intake (g N2O/kg DM).}
#'     \item{n2o_feed_manure_applied}{Numeric. Nitrous oxide (N2O) emission factor of a
#'     feed component, representing N2O emissions from manure applied to or deposited
#'     on soil in feed production, expressed per kg of dry matter intake (g N2O/kg DM).}
#'     \item{n2o_feed_crop_residues}{Numeric. Nitrous oxide (N2O) emission factor of a
#'     feed component, representing N2O emissions from crop residues decomposition in
#'     feed production, expressed per kg of dry matter intake (g N2O/kg DM).}
#'     \item{ch4_feed_rice}{Numeric. Methane (CH4) emission factor of a feed component,
#'     representing CH4 emissions from rice cultivation in feed production,
#'     expressed per kg of dry matter intake (g CH4/kg DM).}
#'   }
#'
#' @param show_indicator Logical. Whether to display progress indicators during calculations.
#'   Defaults to \code{TRUE}.
#'
#' @param validate_inputs Controls input validation (default \code{TRUE}).
#'   Set to \code{FALSE} to skip input validation. This is not recommended,
#'   except for large datasets or repeated runs using inputs that have already
#'   been validated. A warning is issued when validation is disabled. Invalid
#'   inputs may lead to incorrect results or calculation errors.
#'
#' @return data.table. Cohort-level emission factors summarized by \code{herd_id},
#'   \code{species_short}, \code{cohort_short}, and
#'   \code{nondemo_productive_phase_id} when present, with the following columns:
#'   \describe{
#'     \item{co2_ration_fertilizer}{
#'       Numeric. Diet-level average carbon dioxide (CO2) emission factor from
#'       fertilizer manufacture in feed production (g CO2/kg DM).
#'     }
#'     \item{co2_ration_pesticides}{
#'       Numeric. Diet-level average carbon dioxide (CO2) emission factor from
#'       pesticide manufacture in feed production (g CO2/kg DM).
#'     }
#'     \item{co2_ration_crop_activities}{
#'       Numeric. Diet-level average carbon dioxide (CO2) emission factor from
#'       on-field agricultural activities in feed production (g CO2/kg DM).
#'     }
#'     \item{co2_ration_luc_nopeat}{
#'       Numeric. Diet-level average carbon dioxide (CO2) emission factor from
#'       land-use change (excluding peatland drainage) in feed production (g CO2/kg DM).
#'     }
#'     \item{co2_ration_luc_peat}{
#'       Numeric. Diet-level average carbon dioxide (CO2) emission factor from
#'       peatland drainage in feed production (g CO2/kg DM).
#'     }
#'     \item{n2o_ration_fertilizer}{
#'       Numeric. Diet-level average nitrous oxide (N2O) emission factor from
#'       fertilizer use in feed production (g N2O/kg DM).
#'     }
#'     \item{n2o_ration_manure_applied}{
#'       Numeric. Diet-level average nitrous oxide (N2O) emission factor from
#'       manure applied to or deposited on soil in feed production (g N2O/kg DM).
#'     }
#'     \item{n2o_ration_crop_residues}{
#'       Numeric. Diet-level average nitrous oxide (N2O) emission factor from
#'       crop residues decomposition in feed production (g N2O/kg DM).
#'     }
#'     \item{ch4_ration_rice}{
#'       Numeric. Diet-level average methane (CH4) emission factor from
#'       rice cultivation in feed production (g CH4/kg DM).
#'     }
#'   }
#'
#' @details
#' This function represents the intermediate module of the Global Livestock Environmental
#' Assessment Model (GLEAM) computational pipeline [run_gleam()] to estimate emissions from 
#' feed production used in the animal's ration. 
#' The function joins \code{rations_share} with \code{feed_emissions} by \code{feed_id},
#' uses \code{species_short} directly, and computes ration-weighted emission
#' factors by cohort.
#'
#' The following calculation sequence is applied:
#' \enumerate{
#'
#'   \item \strong{Merge ration shares with emission factors} at the feed-component level using \code{\link[base]{merge}} on
#'   \code{feed_id} (left join: \code{all.x = TRUE}).
#'
#'   \item \strong{Compute feed-component contributions} (row-wise) for each emission source by
#'   multiplying the ration share of each feed component (\code{feed_ration_fraction})
#'   by the corresponding feed emission factor.
#'   Each contribution is computed using the specific helper below (called with \code{by = .I}):
#'   \itemize{
#'     \item CO2 fertilizer: \code{\link{calc_co2_ration_fertilizer}}
#'     \item CO2 pesticides: \code{\link{calc_co2_ration_pesticides}}
#'     \item CO2 crop operations: \code{\link{calc_co2_ration_crop_activities}}
#'     \item CO2 land-use change (no peat): \code{\link{calc_co2_ration_luc_nopeat}}
#'     \item CO2 land-use change (peat): \code{\link{calc_co2_ration_luc_peat}}
#'     \item N2O fertilizer: \code{\link{calc_n2o_ration_fertilizer}}
#'     \item N2O manure applied: \code{\link{calc_n2o_ration_manure}}
#'     \item N2O crop residues: \code{\link{calc_n2o_ration_crop_residues}}
#'     \item CH4 rice cultivation: \code{\link{calc_ch4_ration_rice}}
#'   }
#'
#'   \item \strong{Aggregate to cohort-level diet emission factors} by summing feed-component contributions
#'   across all feeds within each group \code{(herd_id, species_short, cohort_short)}
#'   and within \code{nondemo_productive_phase_id} when that column is provided.
#' }
#'
#' For each emission source, cohort-level dietary emission factors are computed as:
#'
#' \deqn{
#'   \mathrm{diet\_ef} =
#'   \sum_{i=1}^{n}
#'   \left(
#'     \mathrm{feed\_ration\_fraction}_{i}
#'     \times
#'     \mathrm{feed\_ef}_{i}
#'   \right)
#' }
#'
#' @seealso
#' \code{\link{run_gleam}},
#' \code{\link{calc_co2_ration_fertilizer}},
#' \code{\link{calc_co2_ration_pesticides}},
#' \code{\link{calc_co2_ration_crop_activities}},
#' \code{\link{calc_co2_ration_luc_nopeat}},
#' \code{\link{calc_co2_ration_luc_peat}},
#' \code{\link{calc_n2o_ration_fertilizer}},
#' \code{\link{calc_n2o_ration_manure}},
#' \code{\link{calc_n2o_ration_crop_residues}},
#' \code{\link{calc_ch4_ration_rice}}
#'
#' @examples
#' \donttest{
#' # Load ration shares and feed emission factors
#' rations_share <- data.table::fread(system.file(
#'   "extdata/run_modules_examples/feed_rations_share_chrt.csv",
#'   package = "gleam"
#' ))
#' feed_emissions <- data.table::fread(system.file(
#'   "extdata/run_modules_examples/feed_emission_factors.csv",
#'   package = "gleam"
#' ))
#'
#' # Run feed emissions calculations
#' results <- run_emissions_ration_module(
#'   rations_share = rations_share,
#'   feed_emissions = feed_emissions
#' )
#' }
#'
#' @export

run_emissions_ration_module <- function(
    rations_share,
    feed_emissions,
    show_indicator = TRUE,
    validate_inputs = TRUE
) {
  restore_validation <- setup_validation(validate_inputs)
  on.exit(restore_validation(), add = TRUE)
  # --- Step 1: Validate inputs ------------------------------------------------
  validate_run_emissions_ration_module_inputs(rations_share, feed_emissions)

  # Show progress indicator if requested
  if (show_indicator) {
    cli::cli_status("\U1F552 Aggregating feed emissions, please wait\U2026")
  }

  # --- Step 2: Create working copies ------------------------------------------
  rations_share <- data.table::copy(rations_share)
  feed_emissions <- data.table::copy(feed_emissions)
  ration_group_cols <- c("herd_id", "species_short", "cohort_short")
  if ("nondemo_productive_phase_id" %in% names(rations_share)) {
    ration_group_cols <- c(ration_group_cols, "nondemo_productive_phase_id")
  }

  # --- Step 3: Merge ration shares with feed emission parameters --------------
  feed_emissions_detailed <- merge(
    rations_share,
    feed_emissions,
    by = "feed_id",
    all.x = TRUE
  )

  # --- Step 4: Calculate cohort feed contributions ----------------------------
  feed_emissions_detailed[
    ,
    co2_ration_fertilizer := with_herd_context(feed_emissions_detailed, .I, calc_co2_ration_fertilizer(
      feed_ration_fraction = feed_ration_fraction,
      co2_feed_fertilizer = co2_feed_fertilizer
    )),
    by = .I
  ]

  feed_emissions_detailed[
    ,
    co2_ration_pesticides := with_herd_context(feed_emissions_detailed, .I, calc_co2_ration_pesticides(
      feed_ration_fraction = feed_ration_fraction,
      co2_feed_pesticides = co2_feed_pesticides
    )),
    by = .I
  ]

  feed_emissions_detailed[
    ,
    co2_ration_crop_activities := with_herd_context(feed_emissions_detailed, .I, calc_co2_ration_crop_activities(
      feed_ration_fraction = feed_ration_fraction,
      co2_feed_crop_activities = co2_feed_crop_activities
    )),
    by = .I
  ]

  feed_emissions_detailed[
    ,
    co2_ration_luc_nopeat := with_herd_context(feed_emissions_detailed, .I, calc_co2_ration_luc_nopeat(
      feed_ration_fraction = feed_ration_fraction,
      co2_feed_luc_nopeat = co2_feed_luc_nopeat
    )),
    by = .I
  ]

  feed_emissions_detailed[
    ,
    co2_ration_luc_peat := with_herd_context(feed_emissions_detailed, .I, calc_co2_ration_luc_peat(
      feed_ration_fraction = feed_ration_fraction,
      co2_feed_luc_peat = co2_feed_luc_peat
    )),
    by = .I
  ]

  feed_emissions_detailed[
    ,
    n2o_ration_fertilizer := with_herd_context(feed_emissions_detailed, .I, calc_n2o_ration_fertilizer(
      feed_ration_fraction = feed_ration_fraction,
      n2o_feed_fertilizer = n2o_feed_fertilizer
    )),
    by = .I
  ]

  feed_emissions_detailed[
    ,
    n2o_ration_manure_applied := with_herd_context(feed_emissions_detailed, .I, calc_n2o_ration_manure(
      feed_ration_fraction = feed_ration_fraction,
      n2o_feed_manure_applied = n2o_feed_manure_applied
    )),
    by = .I
  ]

  feed_emissions_detailed[
    ,
    n2o_ration_crop_residues := with_herd_context(feed_emissions_detailed, .I, calc_n2o_ration_crop_residues(
      feed_ration_fraction = feed_ration_fraction,
      n2o_feed_crop_residues = n2o_feed_crop_residues
    )),
    by = .I
  ]

  feed_emissions_detailed[
    ,
    ch4_ration_rice := with_herd_context(feed_emissions_detailed, .I, calc_ch4_ration_rice(
      feed_ration_fraction = feed_ration_fraction,
      ch4_feed_rice = ch4_feed_rice
    )),
    by = .I
  ]

  # --- Step 5: Summarize dietary emissions at cohort level --------------------
  feed_emissions_summary <- feed_emissions_detailed[
    ,
    .(
      co2_ration_fertilizer = sum(co2_ration_fertilizer, na.rm = TRUE),
      co2_ration_pesticides = sum(co2_ration_pesticides, na.rm = TRUE),
      co2_ration_crop_activities = sum(co2_ration_crop_activities, na.rm = TRUE),
      co2_ration_luc_nopeat = sum(co2_ration_luc_nopeat, na.rm = TRUE),
      co2_ration_luc_peat = sum(co2_ration_luc_peat, na.rm = TRUE),
      n2o_ration_fertilizer = sum(n2o_ration_fertilizer, na.rm = TRUE),
      n2o_ration_manure_applied = sum(n2o_ration_manure_applied, na.rm = TRUE),
      n2o_ration_crop_residues = sum(n2o_ration_crop_residues, na.rm = TRUE),
      ch4_ration_rice = sum(ch4_ration_rice, na.rm = TRUE)
    ),
    by = ration_group_cols
  ]

  # Clear progress indicator if it was shown
  if (show_indicator) {
    cli::cli_status_clear()
    cli::cli_alert_success("Feed emissions aggregation complete.")
  }

  return(feed_emissions_summary)
}
