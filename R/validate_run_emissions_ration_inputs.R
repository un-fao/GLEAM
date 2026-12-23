#' Validate inputs for run_emissions_ration_module
#'
#' Validates that rations_share and feed_emissions have the expected structure,
#' required columns, and consistent identifiers.
#'
#' @param rations_share data.table. Feed shares per cohort.
#' @param feed_emissions data.table. Feed production emission factors for feed items.
#'
#' @noRd
validate_run_emissions_ration_module_inputs <- function(
    rations_share,
    feed_emissions
) {
  if (!validation_enabled()) return(invisible(NULL))
  # --- Basic type and structure checks ----------------------------------------
  check_data_table(rations_share, "rations_share")
  check_data_table(feed_emissions, "feed_emissions", rations_share)

  # --- Required columns validation --------------------------------------------
  required_rations_cols <- c(
    "herd_id", "species_short", "feed_id", "cohort_short",
    "feed_ration_fraction"
  )

  required_emissions_cols <- c(
    "feed_id",
    "co2_feed_fertilizer",
    "co2_feed_pesticides",
    "co2_feed_crop_activities",
    "co2_feed_luc_nopeat",
    "co2_feed_luc_peat",
    "n2o_feed_fertilizer",
    "n2o_feed_manure_applied",
    "n2o_feed_crop_residues",
    "ch4_feed_rice"
  )

  check_module_input_columns(
    rations_share, required_rations_cols, "rations_share", "feed_emissions",
    rations_share, input_table_filter = "feed_rations"
  )
  # Missing identifiers can otherwise match each other in the feed_id join.
  has_value <- function(x) !is.na(x) & nzchar(trimws(x))
  missing_ids <- which(!has_value(rations_share$feed_id))
  if (length(missing_ids)) {
    cli::cli_abort(
      "{.arg rations_share$feed_id} must not be missing or blank.{validation_rows(rations_share, missing_ids)}"
    )
  }
  check_module_input_columns(
    feed_emissions, required_emissions_cols, "feed_emissions", "feed_emissions", rations_share
  )
  missing_ids <- which(!has_value(feed_emissions$feed_id))
  if (length(missing_ids)) {
    cli::cli_abort(
      "{.arg feed_emissions$feed_id} must not be missing or blank in rows {.val {missing_ids}}."
    )
  }

  # --- Ration share consistency ------------------------------------------------
  ration_scope <- c("herd_id", "species_short", "cohort_short")
  if ("nondemo_productive_phase_id" %in% names(rations_share)) {
    ration_scope <- c(ration_scope, "nondemo_productive_phase_id")
  }

  check_ration_sums(rations_share, ration_scope, "Feed emissions fractions")

  # Check each feed ID and any supplied names within the same ration and phase.
  for (column in intersect(c("feed_id", "feed_name"), names(rations_share))) {
    duplicates <- which(
      duplicated(rations_share, by = c(ration_scope, column)) & has_value(rations_share[[column]])
    )
    if (length(duplicates)) {
      cli::cli_abort(
        "{.arg rations_share} contains duplicated {.arg {column}} within a herd, species, cohort and phase.{validation_rows(rations_share, duplicates)}"
      )
    }
  }

  # --- Feed emissions integrity checks ----------------------------------------
  dup_feed_ids <- feed_emissions[
    duplicated(feed_id) | duplicated(feed_id, fromLast = TRUE),
    unique(feed_id)
  ]

  if (length(dup_feed_ids) > 0) {
    cols_to_show <- intersect(c("feed_id", "feed_name"), names(feed_emissions))
    dup_rows <- unique(feed_emissions[feed_id %in% dup_feed_ids, ..cols_to_show])
    preview <- utils::head(dup_rows, 10)

    cli::cli_abort(c(
      "{.arg feed_emissions$feed_id} must be unique.",
      "i" = "Duplicated feed_id(s): {.val {dup_feed_ids}}{feed_herds(rations_share, dup_feed_ids)}",
      "i" = "Offending rows (first 10):",
      "x" = paste(utils::capture.output(print(preview)), collapse = "\n")
    ))
  }

  # Supplied feed names must be unique in the emission factors.
  if ("feed_name" %in% names(feed_emissions)) {
    dup_feed_names <- feed_emissions[
      has_value(feed_name) &
        (duplicated(feed_name) | duplicated(feed_name, fromLast = TRUE)),
      unique(feed_name)
    ]

    if (length(dup_feed_names) > 0) {
      # Summarize which feed_ids each duplicated feed_name maps to
      dup_map <- feed_emissions[
        feed_name %in% dup_feed_names,
        .(feed_ids = paste(sort(unique(feed_id)), collapse = ", "),
          n_ids = data.table::uniqueN(feed_id)),
        by = feed_name
      ][order(-n_ids, feed_name)]

      preview <- utils::head(dup_map, 10)
      affected <- feed_herds(rations_share, feed_emissions[feed_name %in% dup_feed_names, feed_id])

      cli::cli_abort(c(
        "{.arg feed_emissions$feed_name} must be unique.",
        "i" = "Duplicated feed_name(s): {.val {dup_feed_names}}{affected}",
        "i" = "feed_name -> feed_id mapping (first 10 names):",
        "x" = paste(utils::capture.output(print(preview)), collapse = "\n")
      ))
    }
  }

  # Compare labels only when both tables provide a name for the same feed ID.
  if ("feed_name" %in% names(rations_share) && "feed_name" %in% names(feed_emissions)) {
    ration_names <- as.character(rations_share$feed_name)
    index <- match(rations_share$feed_id, feed_emissions$feed_id)
    factor_names <- as.character(feed_emissions$feed_name[index])
    mismatches <- which(has_value(ration_names) & has_value(factor_names) & ration_names != factor_names)
    if (length(mismatches)) {
      cli::cli_abort(
        "Found mismatched feed_name for the same feed_id in {.arg rations_share} and {.arg feed_emissions}.{validation_rows(rations_share, mismatches)}"
      )
    }
  }

  # --- Emissions value validation (type + range) ------------------------------
  emissions_value_cols <- setdiff(required_emissions_cols, "feed_id")

  # Type checks: must be numeric. NA allowed.
  for (col in emissions_value_cols) {
    x <- feed_emissions[[col]]
    if (!is.numeric(x)) {
      cli::cli_abort("{.arg {col}} must be numeric.{feed_herds(rations_share, feed_emissions$feed_id)}")
    }
  }
}
