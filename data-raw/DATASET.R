# Shared parameter dependencies, bounds, and comparisons are maintained in this CSV.
# Use ANY in species_short or cohort_short when a rule applies to all codes.
# Dependency requirements and numeric bounds share each parameter row.
# Use O with required_if_true for inputs needed when a valid cohort flag is TRUE.
# allows_true lists eligible species/cohort scopes for that flag. A populated
# required_phase_id restricts the scope to that productive phase.
# Use input_layout for bounds that depend on the calculation context.
# range_species_short/range_cohort_short specify where the bounds apply.
# comparison_operator = positive_if_positive requires variable > 0 whenever
# comparison_variable > 0. The rule is limited by species, cohort and function.
parameter_rules <- data.table::fread("data-raw/parameter_rules.csv")
if (any(!is.na(parameter_rules$requirement) & !parameter_rules$requirement %in% c("", "R", "O"))) {
  stop("Unknown dependency requirement in parameter_rules.csv; use R, O, or leave blank.")
}

# Snapshot as internal data.
usethis::use_data(
  parameter_rules,
  internal = TRUE,
  overwrite = TRUE
)

message("Built internal validation data from data-raw/parameter_rules.csv.")
