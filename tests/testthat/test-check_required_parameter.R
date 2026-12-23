test_that("the public helper accepts cohort lists without input data", {
  rules <- gleam::check_required_parameter(
    cohort_short = c("FA", "MA"),
    species_short = c("CTL", "PGS"),
    module_filter = NULL,
    has_herd_structure_filter = TRUE
  )
  expect_s3_class(rules, "data.table")
  expect_setequal(unique(rules$cohort_short), c("FA", "MA"))
  expect_setequal(unique(rules$species_short), c("CTL", "PGS"))
  expect_true(all(rules$has_herd_structure %in% c("TRUE", "ANY")))
  expect_false("herd_size_total" %in% rules$variable)
  expect_true("cohort_stock_size" %in% rules$variable)
  expect_false("ch4_mitigation_factor" %in% rules$variable)
})

test_that("the factors-only report follows the milk and meat rules for each cohort", {
  for (supplied in c(TRUE, FALSE)) {
    report <- function(factors) check_required_parameter(
      "ALL", species_short = gleam_species, has_herd_structure_filter = supplied,
      input_table_filter = "herd_level_data", emission_factors_only = factors
    )
    factors <- report(TRUE)
    full <- report(FALSE)
    production <- c(
      "milk_protein_fraction_standard", "milk_fat_fraction_standard",
      "milk_lactose_fraction_standard", "carcass_dressing_fraction",
      "bone_free_meat_fraction", "meat_protein_fraction"
    )
    expect_true(all(production %in% full$variable))
    expect_false(any(production %in% factors$variable))
    for (field in c("milk_yield_day", "milk_protein_fraction", "milk_fat_fraction")) {
      milk <- factors[variable == field]
      expected <- if (field == "milk_fat_fraction") c("CTL", "BFL") else gleam_species_milk_producers
      expect_setequal(milk$species_short, expected)
      expect_setequal(milk$cohort_short, "FA")
      expect_setequal(full[variable == field, species_short], gleam_species_milk_producers)
    }
  }
  expect_error(check_required_parameter(
    "FA", species_short = "CTL", emission_factors_only = NA
  ), "emission_factors_only")
})

test_that("weight requirements are specific to the selected cohorts", {
  female <- check_required_parameter(
    "FA", module_filter = "run_weights", species_short = "CTL",
    input_table_filter = "herd_level_data"
  )
  expect_equal(female$variable, c("herd_id", "live_weight_female_adult"))
  expect_setequal(female$species_short, "CTL")
  expect_setequal(female$cohort_short, "FA")

  adults <- check_required_parameter(
    c("MA", "FA", "FA"), module_filter = "weights", species_short = c("CTL", "PGS", "CTL"),
    input_table_filter = "herd_level_data"
  )
  expect_equal(nrow(adults), 8L)
  expect_setequal(adults[cohort_short == "FA", variable], c("herd_id", "live_weight_female_adult"))
  expect_setequal(adults[cohort_short == "MA", variable], c("herd_id", "live_weight_male_adult"))
})

test_that("optional mitigation is excluded from required columns in every pipeline mode", {
  for (module in c("enteric", "run_gleam")) for (mode in c(FALSE, TRUE)) {
    rules <- check_required_parameter(
      gleam_cohorts, species_short = gleam_species,
      module_filter = module, has_herd_structure_filter = mode,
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

test_that("the printed report groups required variables under their input tables", {
  rules <- check_required_parameter(
    cohort_short = "FN", species_short = "CTL", module_filter = "run_weights",
    input_table_filter = c("cohort_level_data", "herd_level_data"),
    run_nondemographic = TRUE, run_demographic = FALSE
  )
  expect_identical(capture.output(print(rules)), c(
    "Required cohorts: FN", "Input tables: cohort_level_data, herd_level_data", "",
    "cohort_level_data", "  herd_id", "  species_short", "  cohort_duration_days", "  cohort_short",
    "  nondemo_productive_phase_id", "  offtake_rate", "",
    "herd_level_data", "  herd_id", "  live_weight_female_nondemographic_end",
    "  live_weight_female_nondemographic_start"
  ))
  expect_s3_class(rules, "data.table")
})

test_that("the report lists identifier columns first within each input table", {
  rules <- check_required_parameter("FA", species_short = "CTL", has_herd_structure_filter = TRUE)
  expect_identical(head(rules[input_table == "feed_rations", variable], 3L),
    c("herd_id", "species_short", "feed_id"))
  expect_identical(rules[input_table == "feed_params", variable][1L], "feed_id")
  expect_false("feed_name" %in% rules$variable)
  expect_identical(head(rules[input_table == "herd_level_data", variable], 2L),
    c("herd_id", "species_short"))

  output <- capture.output(print(rules))
  heading <- match("feed_rations", output)
  expect_identical(output[heading + 1:3], c("  herd_id", "  species_short", "  feed_id"))
})

test_that("standalone weight and feed reports place identifiers in their input tables", {
  weights <- check_required_parameter("FN", species_short = "CTL", module_filter = "weights")
  expect_true("herd_id" %in% weights[input_table == "herd_level_data", variable])
  expect_true("species_short" %in% weights[input_table == "cohort_level_data", variable])

  for (module in c("ration_quality", "feed_emissions")) {
    report <- check_required_parameter("FA", species_short = "CTL", module_filter = module)
    feed_table <- if (module == "ration_quality") "feed_params" else "feed_emissions"
    expect_setequal(report$input_table, c("feed_rations", feed_table))
    expect_true(all(c("herd_id", "species_short", "feed_id", "cohort_short") %in%
      report[input_table == "feed_rations", variable]))
    expect_true("feed_id" %in% report[input_table == feed_table, variable])
    expect_false("feed_name" %in% report$variable)
  }
})

test_that("the printed report shows each variable once per table and labels conditional inputs", {
  rules <- check_required_parameter(
    c("FA", "FN"), species_short = "CHK", module_filter = "production",
    input_table_filter = "herd_level_data"
  )
  lines <- capture.output(print(rules))
  expect_equal(sum(lines == "  carcass_dressing_fraction"), 1L)
  expect_equal(sum(lines == "  egg_human_consumption_yield (if is_egg_producing is TRUE)"), 1L)
})

test_that("manure reports exclude defaulted methane density", {
  for (module in c("manure", "run_gleam")) {
    rules <- check_required_parameter(
      "FA", species_short = "CTL", module_filter = module, has_herd_structure_filter = TRUE,
      input_table_filter = "manure_management_system_factors"
    )
    expect_true("methane_conversion_factor_mcf" %in% rules$variable)
    expect_false("ratio_m3CH4_to_kgCH4" %in% rules$variable)
  }
})

test_that("the default and NULL module filters select run_gleam requirements", {
  for (mode in list(NULL, TRUE, FALSE)) {
    default <- check_required_parameter(
      gleam_cohorts_demographic, species_short = "CTL", has_herd_structure_filter = mode
    )
    for (module in list("run_gleam", NULL)) {
      expect_equal(default, check_required_parameter(
        gleam_cohorts_demographic, species_short = "CTL", module_filter = module,
        has_herd_structure_filter = mode
      ))
    }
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
    gleam_cohorts, species_short = "CTL", has_herd_structure_filter = NULL,
    run_nondemographic = FALSE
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

test_that("a non-demographic-only report warns when neither non-demographic cohort is selected", {
  expect_warning(
    rules <- check_required_parameter(
      c("FA", "MA"), species_short = "CTL", module_filter = "run_gleam", run_demographic = FALSE
    ),
    "(?s)Non-demographic-only simulation.*requires.*FN.*MN.*or both", perl = TRUE
  )
  expect_equal(nrow(rules), 0L)
  expect_no_warning(check_required_parameter("FN", species_short = "CTL", run_demographic = FALSE))
  expect_no_warning(check_required_parameter("MN", species_short = "CTL", run_demographic = FALSE))
})

test_that("a non-demographic-only report names excluded demographic cohorts", {
  expect_warning(
    rules <- check_required_parameter(
      c("FN", "MA"), species_short = "CTL", module_filter = "run_gleam", run_demographic = FALSE
    ),
    "(?s)Ignoring demographic cohorts.*MA.*run_demographic", perl = TRUE
  )
  expect_setequal(rules$cohort_short, "FN")
})

test_that("ALL selects the cohorts applicable to the requested workflow", {
  combined <- check_required_parameter("ALL", species_short = "CTL")
  expect_setequal(combined$cohort_short, gleam_cohorts)

  demographic <- check_required_parameter("ALL", species_short = "CTL", run_nondemographic = FALSE)
  expect_setequal(demographic$cohort_short, gleam_cohorts_demographic)

  expect_no_warning(
    nondemographic <- check_required_parameter("ALL", species_short = "CTL", run_demographic = FALSE)
  )
  expect_setequal(nondemographic$cohort_short, c("FN", "MN"))
  expect_identical(capture.output(print(nondemographic))[1L], "Required cohorts: FN, MN")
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

  expect_warning(
    nondemographic_only <- check_required_parameter(
      cohort_codes, has_herd_structure_filter = FALSE, species_short = "CTL",
      run_demographic = FALSE
    ),
    "Ignoring demographic cohorts"
  )
  expect_setequal(nondemographic_only$cohort_short, c("FN", "MN"))
  expect_true(all(c("cohort_stock_fem_annual_nondemo", "cohort_stock_mal_annual_nondemo") %in%
    nondemographic_only$variable))

  start_weights <- c(
    "live_weight_female_nondemographic_start", "live_weight_male_nondemographic_start"
  )
  end_weights <- c(
    "live_weight_female_nondemographic_end", "live_weight_male_nondemographic_end"
  )
  expect_false(any(start_weights %in% simulated$variable))
  expect_true(all(start_weights %in% supplied$variable))
  expect_true(all(start_weights %in% nondemographic_only$variable))
  for (rules in list(simulated, supplied, nondemographic_only)) {
    expect_true(all(end_weights %in% rules$variable))
  }
})

test_that("diverted chicks use hatch weight and other species use weaning weight", {
  for (mode in list(FALSE, NULL)) {
    rules <- check_required_parameter(
      "ALL", species_short = c("CHK", "CTL"), has_herd_structure_filter = mode,
      input_table_filter = "herd_level_data"
    )
    expect_false("live_weight_at_weaning" %in% rules[species_short == "CHK", variable])
    diverted <- rules[cohort_short %in% c("FN", "MN")]
    expect_setequal(diverted[species_short == "CHK" & variable == "live_weight_at_birth", cohort_short],
                    c("FN", "MN"))
    expect_setequal(diverted[species_short == "CTL" & variable == "live_weight_at_weaning", cohort_short],
                    c("FN", "MN"))
  }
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

  simulated <- check_required_parameter(gleam_cohorts_demographic, species_short = "CTL")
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
  expect_setequal(rules[variable == "egg_average_weight", cohort_short], c("FA", "FN"))
  expect_true(is.na(rules[variable == "egg_average_weight" & cohort_short == "FA", required_if_true]))
  expect_equal(
    rules[variable == "egg_average_weight" & cohort_short == "FN", required_if_true],
    "is_egg_producing"
  )
  expect_equal(rules[variable == "reproductive_rate", cohort_short], "FA")
  expect_setequal(rules[variable == "egg_human_consumption_yield", cohort_short], c("FA", "FN"))
  expect_equal(
    unique(rules[variable == "egg_human_consumption_yield", required_if_true]),
    "is_egg_producing"
  )
})

test_that("pipeline reports include camel and pig activity shares and input table identifiers", {
  rules <- check_required_parameter("FA", species_short = c("CML", "PGS"))
  for (species in c("CML", "PGS")) {
    reported <- rules[species_short == species & input_table == "cohort_level_data", variable]
    expect_true(all(c("low_activity_fraction", "high_activity_fraction") %in% reported))
  }
  expect_true(all(c("herd_id", "species_short", "cohort_short", "feed_id") %in%
    rules[input_table == "feed_rations", variable]))
  expect_true("feed_id" %in% rules[input_table == "feed_params", variable])
  expect_true("herd_id" %in% rules[input_table == "herd_level_data", variable])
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
  expect_error(check_required_parameter("FA"), "species_short")
  for (species in list(NULL, character(), 1, NA_character_, "DOG")) {
    expect_error(check_required_parameter("FA", species_short = species), "species_short")
  }
  expect_error(check_required_parameter("FA", species_short = "CTL", module_filter = "weight"), "Unknown module filter")
  for (tables in list("herd_data", c("herd_level_data", "herd_data"))) {
    expect_error(
      check_required_parameter("FA", species_short = "CTL", input_table_filter = tables),
      "Unknown input table filter.*herd_data"
    )
  }
  for (tables in list(character(), 1, list("herd_level_data"), NA_character_, c("herd_level_data", NA_character_))) {
    expect_error(check_required_parameter("FA", species_short = "CTL", input_table_filter = tables), "input_table_filter")
  }
  expect_error(check_required_parameter("FA", species_short = "CTL", has_herd_structure_filter = NA), "TRUE or FALSE")
  empty <- check_required_parameter(
    "FA", species_short = "CTL", module_filter = "weights", input_table_filter = "feed_params"
  )
  expect_equal(nrow(empty), 0L)
  expect_named(empty, c(
    "input_table", "variable", "species_short", "cohort_short", "has_herd_structure", "required_if_true"
  ))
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
