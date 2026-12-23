#' Validate inputs for run_ration_quality_module
#'
#' Validates that rations_share and feed_params have the expected structure,
#' required columns, and consistent identifiers.
#'
#' @param rations_share data.table. Feed shares per cohort.
#' @param feed_params data.table. Nutrient parameters for feed items.
#'
#' @noRd
validate_run_ration_quality_module_inputs <- function(
    rations_share,
    feed_params
) {
  if (!validation_enabled()) return(invisible(NULL))
  # --- Basic type and structure checks ----------------------------------------
  check_data_table(rations_share, "rations_share")
  check_data_table(feed_params, "feed_params", rations_share)

  # --- Required columns validation --------------------------------------------
  required_rations_cols <- c(
    "herd_id", "species_short", "feed_id", "cohort_short",
    "feed_ration_fraction"
  )
  required_feed_cols <- c(
    "feed_id", "feed_gross_energy",
    "feed_digestible_energy_ruminant", "feed_digestible_energy_pigs",
    "feed_metabolizable_energy_ruminant", "feed_metabolizable_energy_pigs",
    "feed_metabolizable_energy_chicken", "feed_nitrogen_content",
    "feed_urinary_energy_ruminant", "feed_urinary_energy_pigs",
    "feed_ash"
  )

  check_module_input_columns(
    rations_share, required_rations_cols, "rations_share", "ration_quality",
    rations_share, input_table_filter = "feed_rations"
  )
  check_module_input_columns(
    feed_params, required_feed_cols, "feed_params", "ration_quality", rations_share
  )
  used_feed_params <- feed_params[feed_id %in% rations_share$feed_id]
  validate_used_feed_energy(used_feed_params, rations_share)

  # --- Ration share consistency ------------------------------------------------
  ration_group_cols <- c("herd_id", "species_short", "cohort_short")
  if ("nondemo_productive_phase_id" %in% names(rations_share)) {
    ration_group_cols <- c(ration_group_cols, "nondemo_productive_phase_id")
  }

  check_ration_sums(rations_share, ration_group_cols, "Feed rations")

  # --- Feed parameter integrity checks ----------------------------------------
  duplicate_ids <- unique(feed_params$feed_id[duplicated(feed_params$feed_id)])
  if (length(duplicate_ids)) {
    cli::cli_abort("{.arg feed_params$feed_id} must be unique. Duplicates include {.val {duplicate_ids}}.{feed_herds(rations_share, duplicate_ids)}")
  }
  ration_unique_cols <- c(ration_group_cols, "feed_id")
  duplicates <- which(duplicated(rations_share, by = ration_unique_cols))
  if (length(duplicates)) {
    cli::cli_abort(
      "{.arg rations_share$feed_id} must be unique within each herd, species, cohort and phase.{validation_rows(rations_share, duplicates)}"
    )
  }

  warn_zero_feed_energy(rations_share, used_feed_params, ration_group_cols)
}

validate_used_feed_energy <- function(feeds, rations) {
  validate_param_range(feeds$feed_gross_energy, "feed_gross_energy",
                       row_labels = parameter_row_labels(feeds, rations))
  validate_parameter_relations(as.list(feeds), "calc_feed_digestibility_fraction", rations = rations)
}

check_ration_sums <- function(rations, group_cols, description) {
  check_numeric_column(rations, "feed_ration_fraction")
  sums <- rations[, .(feed_ration_sum = sum(feed_ration_fraction)), by = group_cols]
  invalid <- sums[is.na(feed_ration_sum) | abs(feed_ration_sum - 1) > 1e-6]
  if (nrow(invalid)) {
    cli::cli_abort("{description} must sum to 1 within each herd, species, cohort and phase.{validation_rows(invalid)}")
  }
}

# Warn once per run, even when a feed appears in many herds or phases.
warn_zero_feed_energy <- function(rations, feeds, group_cols) {
  energy_columns <- grep("^feed_(gross|digestible|metabolizable)_energy", names(feeds), value = TRUE)
  zero_columns <- energy_columns[vapply(energy_columns, function(column) {
    any(feeds[[column]] == 0, na.rm = TRUE)
  }, logical(1))]
  if (!length(zero_columns)) return(invisible(NULL))

  # Only consider energy inputs required by the species and cohort eating the feed.
  rules <- get_required_parameter_rules(rations, "ration_quality", "feed_params")
  affected <- data.table::rbindlist(lapply(zero_columns, function(column) {
    ids <- feeds$feed_id[which(feeds[[column]] == 0)]
    pairs <- rules[variable == column, .(species_short, cohort_short)]
    rows <- rations[feed_ration_fraction > 0 & feed_id %in% ids][
      pairs, on = .(species_short, cohort_short), nomatch = 0L
    ]
    if (!nrow(rows)) return(NULL)
    rows[, variable := column]
  }))
  if (!nrow(affected)) return(invisible(NULL))

  # Show the largest share so the user can check the most affected ration.
  by_feed <- affected[, .(
    row = .I[which.max(feed_ration_fraction)],
    fields = paste(unique(variable), collapse = ", ")
  ), by = feed_id]
  examples <- affected[by_feed$row]
  labels <- as.character(examples$feed_id)
  feed_names <- feeds[["feed_name"]] %||% rep(NA_character_, nrow(feeds))
  feed_names <- as.character(feed_names[match(examples$feed_id, feeds$feed_id)])
  feed_names <- data.table::fcoalesce(feed_names, as.character(examples[["feed_name"]] %||% NA_character_))
  named <- which(!is.na(feed_names) & nzchar(feed_names))
  labels[named] <- paste0(labels[named], " (", feed_names[named], ")")
  keys <- format_missing_row_keys(examples[, group_cols, with = FALSE])
  details <- paste(sprintf("%s - %s. Largest share %.4g%% (%s).",
                           labels, by_feed$fields, 100 * examples$feed_ration_fraction, keys),
                   collapse = "\n")
  cli::cli_warn(c(
    "Zero energy (0 MJ/kg DM) in the following feeds.",
    "i" = "{details}",
    "i" = "Check the feed values and ration shares. Too little energy can prevent intake calculations."
  ))
}
