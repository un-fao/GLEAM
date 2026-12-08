test_that("the public helper accepts cohort lists without input data", {
  rules <- gleam::check_required_parameter(
    cohort_short = c("FA", "MA"),
    module_filter = NULL,
    has_herd_structure_filter = TRUE
  )
  expect_s3_class(rules, "data.table")
  expect_setequal(unique(rules$cohort_short), c("FA", "MA"))
  expect_setequal(unique(rules$species_short), gleam_species)
  expect_true(all(rules$has_herd_structure %in% c("TRUE", "ANY")))
  expect_false("herd_size_total" %in% rules$variable)
  expect_true("cohort_stock_size" %in% rules$variable)
  expect_false("ch4_mitigation_factor" %in% rules$variable)
})

test_that("weight requirements are specific to the selected cohorts", {
  female <- check_required_parameter(
    "FA", module_filter = "run_weights", species_short = "CTL",
    input_table_filter = "herd_level_data"
  )
  expect_equal(female$variable, "live_weight_female_adult")
  expect_equal(female$species_short, "CTL")
  expect_equal(female$cohort_short, "FA")

  adults <- check_required_parameter(
    c("MA", "FA", "FA"), module_filter = "weights", species_short = c("CTL", "PGS", "CTL"),
    input_table_filter = "herd_level_data"
  )
  expect_equal(nrow(adults), 4L)
  expect_true(all(adults[cohort_short == "FA", variable] == "live_weight_female_adult"))
  expect_true(all(adults[cohort_short == "MA", variable] == "live_weight_male_adult"))
})

test_that("optional mitigation is excluded from required columns in every pipeline mode", {
  for (module in c("enteric", "run_gleam")) for (mode in c(FALSE, TRUE)) {
    rules <- check_required_parameter(
      gleam_cohorts, module_filter = module, has_herd_structure_filter = mode,
      input_table_filter = "cohort_level_data"
    )[variable == "ch4_mitigation_factor"]
    expect_equal(nrow(rules), 0L)
  }
})

test_that("multiple input tables return their combined requirements without duplicates", {
  tables <- c("cohort_level_data", "herd_level_data")
  rules <- check_required_parameter(
    "FJ", module_filter = "run_gleam", has_herd_structure_filter = TRUE,
    species_short = "CTL", input_table_filter = tables
  )
  expect_setequal(unique(rules$input_table), tables)
  for (table in tables) {
    expect_equal(rules[input_table == table], check_required_parameter(
      "FJ", module_filter = "run_gleam", has_herd_structure_filter = TRUE,
      species_short = "CTL", input_table_filter = table
    ))
  }
  expect_equal(rules, check_required_parameter(
    "FJ", module_filter = "run_gleam", has_herd_structure_filter = TRUE,
    species_short = "CTL", input_table_filter = c(tables, tables)
  ))
})

test_that("run_gleam explicitly selects pipeline requirements in both modes", {
  for (mode in list(NULL, TRUE, FALSE)) {
    expect_equal(
      check_required_parameter(c("FA", "MA"), module_filter = "run_gleam",
                                     has_herd_structure_filter = mode),
      check_required_parameter(c("FA", "MA"), has_herd_structure_filter = mode)
    )
  }
})

test_that("a demographic-only pipeline report includes both diversion inputs", {
  rules <- check_required_parameter(
    gleam_cohorts, has_herd_structure_filter = FALSE, species_short = "CTL",
    run_nondemographic = FALSE
  )

  expect_equal(rules[variable == "prop_nondemo_fem_juv", cohort_short], "FJ")
  expect_equal(rules[variable == "prop_nondemo_mal_juv", cohort_short], "MJ")
  expect_setequal(rules$cohort_short, gleam_cohorts_demographic)
  expect_false("rest_between_nondemo_cycles_duration" %in% rules$variable)

  both_modes <- check_required_parameter(
    gleam_cohorts, species_short = "CTL", run_nondemographic = FALSE
  )
  expect_setequal(both_modes[cohort_short %in% c("FN", "MN"), has_herd_structure], "TRUE")
})

test_that("a partial demographic simulation report names missing cohorts", {
  selected <- c(setdiff(gleam_cohorts_demographic, "MJ"), "FN")
  expect_message(
    rules <- check_required_parameter(selected, has_herd_structure_filter = FALSE, species_short = "CTL"),
    "(?s)requires all six demographic cohorts per herd.*missing.*MJ", perl = TRUE
  )
  expect_setequal(rules$cohort_short, selected)

  expect_no_message(check_required_parameter(
    gleam_cohorts_demographic, has_herd_structure_filter = FALSE, species_short = "CTL"
  ))
  expect_no_message(check_required_parameter(
    selected, has_herd_structure_filter = TRUE, species_short = "CTL"
  ))
  expect_no_message(check_required_parameter(
    "FN", has_herd_structure_filter = FALSE, species_short = "CTL", run_demographic = FALSE
  ))
})

test_that("pipeline reports list cohort timing for non-demographic phases", {
  cohort_codes <- c(gleam_cohorts_demographic, "FN", "MN")
  timing_inputs <- c(
    "phase1_nondemo_fem_duration_days", "phase1_nondemo_mal_duration_days",
    "phase2_nondemo_fem_duration_days", "phase2_nondemo_mal_duration_days"
  )
  cycle_inputs <- c("nondemo_productive_phase_id", "rest_between_nondemo_cycles_duration", "death_rate")
  simulated <- check_required_parameter(cohort_codes, has_herd_structure_filter = FALSE, species_short = "CTL")
  supplied <- check_required_parameter(c("FN", "MN"), has_herd_structure_filter = TRUE, species_short = "CTL")

  for (cohort in c("FN", "MN")) {
    expect_true(all(c("cohort_duration_days", cycle_inputs) %in% simulated[cohort_short == cohort, variable]))
    expect_true(all(c("cohort_duration_days", "nondemo_productive_phase_id") %in% supplied[cohort_short == cohort, variable]))
    expect_false(any(timing_inputs %in% simulated[cohort_short == cohort, variable]))
    expect_false(any(timing_inputs %in% supplied[cohort_short == cohort, variable]))
  }

  nondemographic_only <- check_required_parameter(
    cohort_codes, has_herd_structure_filter = FALSE, species_short = "CTL",
    run_demographic = FALSE
  )
  expect_setequal(nondemographic_only$cohort_short, c("FN", "MN"))
  expect_true(all(c("cohort_stock_fem_annual_nondemo", "cohort_stock_mal_annual_nondemo") %in%
    nondemographic_only$variable))
})

test_that("the pipeline column controls requirements independently of module flags", {
  deps <- data.table::copy(parameter_rules)
  deps[variable == "live_weight_female_adult", run_gleam := ""]
  testthat::local_mocked_bindings(parameter_rules = deps, .package = "gleam")
  for (module in list(NULL, "run_gleam")) {
    rules <- check_required_parameter("FA", module_filter = module, species_short = "CTL")
    expect_false("live_weight_female_adult" %in% rules$variable)
  }
  weights <- check_required_parameter("FA", module_filter = "weights", species_short = "CTL")
  expect_true("live_weight_female_adult" %in% weights$variable)
})

test_that("species and herd-structure differences remain visible", {
  production <- check_required_parameter(
    c("FA", "MA"), species_short = c("PGS", "CTL"), module_filter = "production"
  )
  milk <- production[variable == "milk_yield_day"]
  expect_equal(milk$species_short, "CTL")
  expect_equal(milk$cohort_short, "FA")

  simulated <- check_required_parameter("FA", species_short = "CTL", has_herd_structure_filter = FALSE)
  expect_true("herd_size_total" %in% simulated$variable)
  expect_false("cohort_stock_size" %in% simulated$variable)
  expect_true(all(simulated$has_herd_structure %in% c("FALSE", "ANY")))
})

test_that("chicken rules distinguish reproductive eggs from conditional food eggs", {
  rules <- check_required_parameter(
    c("FA", "FN"), module_filter = "metabolic_energy", species_short = "CHK"
  )
  expect_setequal(rules[variable == "is_egg_producing", cohort_short], c("FA", "FN"))
  expect_setequal(rules[variable == "average_annual_temperature", cohort_short], c("FA", "FN"))
  expect_equal(rules[variable == "egg_average_weight", cohort_short], "FA")
  expect_equal(rules[variable == "reproductive_rate", cohort_short], "FA")
  expect_false("egg_human_consumption_yield" %in% rules$variable)
})

test_that("herd requirements distinguish standalone entrants from combined simulation", {
  standalone <- check_required_parameter(
    "MN", module_filter = "nondemographic", species_short = "CHK"
  )
  expect_setequal(standalone[input_table == "herd_level_data", variable], c(
    "cohort_stock_fem_annual_nondemo", "cohort_stock_mal_annual_nondemo",
    "rest_between_nondemo_cycles_duration"
  ))
  expect_setequal(standalone[input_table == "cohort_level_data", variable], c(
    "herd_id", "cohort_short", "nondemo_productive_phase_id", "cohort_duration_days", "death_rate"
  ))

  combined <- check_required_parameter(
    c("FJ", "MN"), module_filter = "run_all_herd", species_short = "CHK"
  )
  expect_true("prop_nondemo_fem_juv" %in% combined[cohort_short == "FJ", variable])
  expect_true("rest_between_nondemo_cycles_duration" %in% combined[cohort_short == "MN", variable])
  expect_false(any(grepl("^cohort_stock_.*_annual_nondemo$", combined$variable)))
})

test_that("non-demographic cohort identifiers are reported for modules using the cohort table", {
  cohort_modules <- c(
    "run_nondemographic_herd", "run_all_herd", "run_weights",
    "run_metabolic_energy_req", "run_emissions_enteric", "run_nitrogen_balance",
    "run_emissions_manure", "run_production", "run_allocation", "run_aggregation", "run_gleam"
  )

  for (module in cohort_modules) {
    rules <- check_required_parameter(
      c("FN", "MN"), module_filter = module, species_short = "CTL",
      input_table_filter = "cohort_level_data"
    )
    expect_setequal(rules[variable == "cohort_short", cohort_short], c("FN", "MN"))
  }
})

test_that("egg requirements follow the active chicken row and its configured phase", {
  cohorts <- data.table::data.table(
    herd_id = 1:3, species_short = c("CHK", "CHK", "PGS"),
    cohort_short = c("FN", "FN", "MA"), nondemo_productive_phase_id = c(2, 2, NA),
    is_egg_producing = c(TRUE, FALSE, TRUE)
  )
  herds <- data.table::data.table(
    herd_id = 1:3, carcass_dressing_fraction = 0.7,
    bone_free_meat_fraction = 0.6, meat_protein_fraction = 0.2
  )
  expect_error(check_module_input_columns(
    herds, "herd_id", "herd_level_data", "production", cohorts
  ), "Missing required columns.*egg")
  herds[, `:=`(egg_average_weight = c(0.06, NA, NA), egg_human_consumption_yield = c(200, NA, NA))]
  expect_true(check_module_input_columns(
    herds, "herd_id", "herd_level_data", "production", cohorts
  ))

  rules <- data.table::copy(parameter_rules)
  rules[variable == "is_egg_producing" & cohort_short == "FN", required_phase_id := 1L]
  testthat::local_mocked_bindings(parameter_rules = rules, .package = "gleam")
  expect_true(validate_is_egg_producing_flag("CHK", "FN", TRUE, 1))
  expect_error(validate_is_egg_producing_flag("CHK", "FN", TRUE, 2), "only when.*1")
  herds[, egg_average_weight := NULL]
  expect_true(check_module_input_columns(
    herds, "herd_id", "herd_level_data", "production", cohorts
  ))
  cohorts[herd_id == 1, nondemo_productive_phase_id := 1]
  expect_error(check_module_input_columns(
    herds, "herd_id", "herd_level_data", "production", cohorts
  ), "Missing required columns.*egg_average_weight")
})

test_that("invalid filters are rejected and valid empty results are allowed", {
  for (cohort in list(character(), NULL, 1, list("FA"), NA_character_, "XX")) {
    expect_error(check_required_parameter(cohort), "cohort_short")
  }
  for (species in list(character(), 1, NA_character_, "DOG")) {
    expect_error(check_required_parameter("FA", species_short = species), "species_short")
  }
  expect_error(check_required_parameter("FA", module_filter = "weight"), "Unknown module filter")
  expect_error(check_required_parameter("FA", input_table_filter = "herd_data"), "Unknown input table filter")
  expect_error(check_required_parameter("FA", input_table_filter = c("herd_level_data", "herd_data")), "Unknown input table filter.*herd_data")
  for (tables in list(character(), 1, list("herd_level_data"), NA_character_, c("herd_level_data", NA_character_))) {
    expect_error(check_required_parameter("FA", input_table_filter = tables), "input_table_filter")
  }
  expect_error(check_required_parameter("FA", has_herd_structure_filter = NA), "TRUE or FALSE")
  empty <- check_required_parameter("FA", module_filter = "weights", input_table_filter = "feed_params")
  expect_equal(nrow(empty), 0L)
  expect_named(empty, c("input_table", "variable", "species_short", "cohort_short", "has_herd_structure"))
})

test_that("inspecting rules does not modify the dependency matrix", {
  before <- data.table::copy(parameter_rules)
  check_required_parameter(c("FA", "MA"), species_short = "CTL")
  expect_equal(parameter_rules, before)
})

test_that("overlapping pipeline rules report each required column once", {
  rules <- check_required_parameter(
    cohort_short = "FA", module_filter = NULL,
    has_herd_structure_filter = FALSE, species_short = "CTL",
    input_table_filter = "herd_level_data"
  )
  expect_equal(anyDuplicated(rules$variable), 0L)
  expect_equal(nrow(rules[variable == "reproductive_rate"]), 1L)
  expect_equal(rules[variable == "reproductive_rate", has_herd_structure], "ANY")
  expect_equal(rules[variable == "herd_size_total", has_herd_structure], "FALSE")
  # The distinct source rules remain available to the model validators.
  expect_setequal(parameter_rules[
    requirement %in% c("R", "O") & species_short %in% c("ANY", "CTL") &
      cohort_short %in% c("ANY", "FA") & variable == "reproductive_rate",
    has_herd_structure
  ], c("ANY", "FALSE"))
})

test_that("combined mode reporting respects the selected mode", {
  deps <- data.table::copy(parameter_rules)
  both_modes <- deps[
    requirement %in% c("R", "O") & species_short %in% c("ANY", "CTL") &
      cohort_short %in% c("ANY", "FA") & variable == "reproductive_rate"
  ]
  both_modes[, `:=`(variable = "both_modes_parameter", species_short = "CTL", cohort_short = "FA")]
  both_modes[has_herd_structure == "ANY", has_herd_structure := "TRUE"]
  deps <- data.table::rbindlist(list(deps, both_modes))
  testthat::local_mocked_bindings(parameter_rules = deps, .package = "gleam")
  for (mode in list(NULL, FALSE, TRUE)) {
    result <- check_required_parameter("FA", species_short = "CTL", has_herd_structure_filter = mode)
    expected <- if (is.null(mode)) "ANY" else as.character(mode)
    expect_equal(result[variable == "both_modes_parameter", has_herd_structure], expected)
  }
})
