#' Validate a feed emission factor with range bounds in the CSV
#'
#' @noRd
validate_feed_emission_factor_range <- function(
    x,
    arg_name = deparse(substitute(x))
) {
  validate_scalar_numeric_or_na(x, arg_name, min_val = -Inf)
  if (!is.na(x)) validate_param_range(x, arg_name)
}

#' Validate inputs for calc_co2_ration_fertilizer
#'
#' @noRd
validate_co2_ration_fertilizer_inputs <- function(
    feed_ration_fraction,
    co2_feed_fertilizer
) {
  if (!validation_enabled()) return(invisible(NULL))
  validate_param_range(feed_ration_fraction)
  validate_feed_emission_factor_range(co2_feed_fertilizer)
}

#' Validate inputs for calc_co2_ration_pesticides
#'
#' @noRd
validate_co2_ration_pesticides_inputs <- function(
    feed_ration_fraction,
    co2_feed_pesticides
) {
  if (!validation_enabled()) return(invisible(NULL))
  validate_param_range(feed_ration_fraction)
  validate_feed_emission_factor_range(co2_feed_pesticides)
}

#' Validate inputs for calc_co2_ration_crop_activities
#'
#' @noRd
validate_co2_ration_crop_activities_inputs <- function(
    feed_ration_fraction,
    co2_feed_crop_activities
) {
  if (!validation_enabled()) return(invisible(NULL))
  validate_param_range(feed_ration_fraction)
  validate_feed_emission_factor_range(co2_feed_crop_activities)
}

#' Validate inputs for calc_co2_ration_luc_nopeat
#'
#' @noRd
validate_co2_ration_luc_nopeat_inputs <- function(
    feed_ration_fraction,
    co2_feed_luc_nopeat
) {
  if (!validation_enabled()) return(invisible(NULL))
  validate_param_range(feed_ration_fraction)
  validate_scalar_numeric_or_na(co2_feed_luc_nopeat, min_val = -Inf)
}

#' Validate inputs for calc_co2_ration_luc_peat
#'
#' @noRd
validate_co2_ration_luc_peat_inputs <- function(
    feed_ration_fraction,
    co2_feed_luc_peat
) {
  if (!validation_enabled()) return(invisible(NULL))
  validate_param_range(feed_ration_fraction)
  validate_scalar_numeric_or_na(co2_feed_luc_peat, min_val = -Inf)
}

#' Validate inputs for calc_n2o_ration_fertilizer
#'
#' @noRd
validate_n2o_ration_fertilizer_inputs <- function(
    feed_ration_fraction,
    n2o_feed_fertilizer
) {
  if (!validation_enabled()) return(invisible(NULL))
  validate_param_range(feed_ration_fraction)
  validate_feed_emission_factor_range(n2o_feed_fertilizer)
}

#' Validate inputs for calc_n2o_ration_manure
#'
#' @noRd
validate_n2o_ration_manure_applied_inputs <- function(
    feed_ration_fraction,
    n2o_feed_manure_applied
) {
  if (!validation_enabled()) return(invisible(NULL))
  validate_param_range(feed_ration_fraction)
  validate_feed_emission_factor_range(n2o_feed_manure_applied)
}

#' Validate inputs for calc_n2o_ration_crop_residues
#'
#' @noRd
validate_n2o_ration_crop_residues_inputs <- function(
    feed_ration_fraction,
    n2o_feed_crop_residues
) {
  if (!validation_enabled()) return(invisible(NULL))
  validate_param_range(feed_ration_fraction)
  validate_feed_emission_factor_range(n2o_feed_crop_residues)
}

#' Validate inputs for calc_ch4_ration_rice
#'
#' @noRd
validate_ch4_ration_rice_inputs <- function(
    feed_ration_fraction,
    ch4_feed_rice
) {
  if (!validation_enabled()) return(invisible(NULL))
  validate_param_range(feed_ration_fraction)
  validate_feed_emission_factor_range(ch4_feed_rice)
}
