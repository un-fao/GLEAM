test_that("other bundled ranges remain common to every species and cohort", {
  scoped_variables <- c(
    "daily_weight_gain", "fibre_yield_year", "reproductive_rate",
    "offspring_per_reproductive_event", "pregnancy_duration",
    "lactation_duration", "non_productive_duration"
  )
  ranges <- get_parameter_range_rules()[!variable %in% scoped_variables]
  expect_true(all(ranges$species_short == "ANY"))
  expect_true(all(ranges$cohort_short == "ANY"))
  expect_equal(anyDuplicated(ranges$variable), 0L)
  for (species in gleam_species) {
    for (cohort in gleam_cohorts) {
      expect_no_error(validate_param_range(
        c(0, 1000), "live_weight_at_birth", species_filter = species, cohort_filter = cohort
      ))
      expect_error(validate_param_range(
        1001, "live_weight_at_birth", species_filter = species, cohort_filter = cohort
      ), "out of range")
    }
  }
})

test_that("gestation range checks skip herds for species without a gestation rule", {
  context <- data.table::data.table(herd_id = 1:2, species_short = c("PGS", "CHK"), cohort_short = "FA")
  herds <- data.table::data.table(herd_id = 1:2, pregnancy_duration = c(115, 0))
  expect_no_error(check_contextual_parameter_ranges(herds, context))
  herds[herd_id == 1, pregnancy_duration := 107]
  expect_error(check_contextual_parameter_ranges(herds, context), "pregnancy_duration.*out of range.*PGS")
})

test_that("range errors identify the herd after joins and removal of optional values", {
  context <- data.table::data.table(
    herd_id = c(14, 92, 37), species_short = "CTL", cohort_short = "FA"
  )
  herds <- data.table::data.table(
    herd_id = c(92, 37, 14), pregnancy_duration = c(240, 280, NA_real_)
  )
  for (invalid in c(240, Inf)) {
    herds[herd_id == 92, pregnancy_duration := invalid]
    expect_error(
      check_contextual_parameter_ranges(herds, context),
      "pregnancy_duration.*herd=92.*out of range"
    )
  }
})

test_that("reproductive rate applies the requested bounds by species", {
  for (species in c("CML", "CTL", "SHP", "GTS", "BFL", "PGS")) {
    expect_no_error(validate_param_range(c(0.01, 3), "reproductive_rate", species_filter = species))
    expect_error(validate_param_range(3.01, "reproductive_rate", species_filter = species), "out of range")
  }
  expect_no_error(validate_param_range(c(0.01, 365), "reproductive_rate", species_filter = "CHK"))
  for (species in gleam_species) {
    expect_error(validate_param_range(0, "reproductive_rate", species_filter = species), "out of range")
  }
})

test_that("non-demographic energy and nitrogen calculations apply the gain cap", {
  for (cohort in c("FN", "MN")) {
    for (species in gleam_species) {
      expect_no_error(calc_nitrogen_retention(species, cohort, daily_weight_gain = 3, fibre_yield_year = 0))
      expect_error(
        calc_nitrogen_retention(species, cohort, daily_weight_gain = 3.01, fibre_yield_year = 0),
        "daily_weight_gain.*out of range"
      )
    }

    for (species in setdiff(gleam_species, c("SHP", "GTS"))) {
      expect_no_error(calc_metabolic_energy_req_growth(
        species, cohort, live_weight_cohort_average = 40, live_weight_mature_stage = 100,
        daily_weight_gain = 3
      ))
      expect_error(
        calc_metabolic_energy_req_growth(species, cohort, daily_weight_gain = 3.01),
        "daily_weight_gain.*out of range"
      )
    }
  }
})

test_that("non-demographic fibre calculations require finite non-negative yield", {
  calculations <- list(
    function(species, cohort, yield) {
      calc_fibre_production(species, cohort, yield, simulation_duration = 365, cohort_stock_size = 1)
    },
    function(species, cohort, yield) {
      calc_metabolic_energy_req_fibre(species, cohort, yield)
    },
    function(species, cohort, yield) {
      calc_nitrogen_retention(species, cohort, fibre_yield_year = yield)
    }
  )

  for (calculate in calculations) {
    for (species in c("SHP", "GTS", "CML")) {
      for (cohort in c("FN", "MN")) {
        expect_equal(calculate(species, cohort, 0), 0)
        expect_gt(calculate(species, cohort, 1.5), 0)
        expect_error(calculate(species, cohort, NA_real_), "fibre_yield_year")
        expect_error(calculate(species, cohort, -1), "fibre_yield_year.*out of range")
        expect_error(calculate(species, cohort, Inf), "fibre_yield_year.*out of range")
      }
    }
  }
})

test_that("demographic cohort durations range from 2 to 8000 days inclusive", {
  expect_no_error(validate_param_range(c(2, 8000), "cohort_duration_days"))
  for (days in c(1, 1.01, 8001)) {
    expect_error(validate_param_range(days, "cohort_duration_days"), "cohort_duration_days.*out of range")
  }
})

test_that("active non-demographic phases accept finite durations over one day", {
  for (cohort in c("FN", "MN")) {
    expect_no_error(validate_param_range(
      c(1.01, 2, 8000, 8001), "cohort_duration_days",
      cohort_filter = cohort, input_layout_filter = "nondemographic"
    ))
    for (days in c(1, Inf)) {
      expect_error(
        validate_param_range(days, "cohort_duration_days",
                             cohort_filter = cohort, input_layout_filter = "nondemographic"),
        "cohort_duration_days.*out of range"
      )
    }
  }
})

test_that("bounds on dependency rows keep their independent range scope", {
  rules <- data.table::data.table(
    variable = c("herd_id", "example_parameter"), species_short = "ANY",
    cohort_short = c("ANY", "FA"), requirement = "R", input_table = "herd_level_data",
    has_herd_structure = "ANY", run_weights = "X",
    lower_bound = c(NA_real_, 0), lower_inclusive = c(NA, TRUE),
    upper_bound = c(NA_real_, 10), upper_inclusive = c(NA, TRUE),
    range_species_short = c("", "ANY"), range_cohort_short = c("", "ANY")
  )
  context <- data.table::data.table(species_short = "CTL", cohort_short = "FA")
  expect_setequal(unique(get_required_parameter_rules(context, "weights", dependencies = rules)$variable),
                  c("herd_id", "example_parameter"))
  context[, cohort_short := "MA"]
  expect_equal(unique(get_required_parameter_rules(context, "weights", dependencies = rules)$variable), "herd_id")
  # The common bounds still apply outside the dependency's cohort and without context.
  expect_no_error(validate_param_range(10, "example_parameter", rules))
  expect_error(validate_param_range(11, "example_parameter", rules, "CTL", "MA"), "out of range")
  rules[variable == "example_parameter", upper_bound := 5]
  expect_error(validate_param_range(6, "example_parameter", rules, "CTL", "FA"), "out of range")
})

test_that("matching species and cohort rules tighten common limits", {
  rules <- data.table::data.table(
    variable = "example_parameter", species_short = c("ANY", "CTL", "ANY", "CTL"),
    cohort_short = c("ANY", "ANY", "FJ", "FJ"),
    lower_bound = 0, lower_inclusive = TRUE,
    upper_bound = c(100, 10, 7, 5), upper_inclusive = TRUE
  )
  original <- data.table::copy(rules)
  expect_no_error(validate_param_range(90, "example_parameter", rules))
  expect_no_error(validate_param_range(9, "example_parameter", rules, "CTL", "FA"))
  expect_error(validate_param_range(11, "example_parameter", rules, "CTL", "FA"), "CTL/FA")
  expect_no_error(validate_param_range(7, "example_parameter", rules, "PGS", "FJ"))
  expect_error(validate_param_range(8, "example_parameter", rules, "PGS", "FJ"), "PGS/FJ")
  expect_no_error(validate_param_range(5, "example_parameter", rules, "CTL", "FJ"))
  expect_error(validate_param_range(c(first = 5, second = 6), "example_parameter", rules, "CTL", "FJ"), "second.*out of range")
  expect_equal(rules, original)
})

test_that("scoped range endpoints, conflicts and invalid rules are checked", {
  rules <- data.table::data.table(
    variable = "example_parameter", species_short = c("ANY", "CTL"), cohort_short = "ANY",
    lower_bound = 0, lower_inclusive = c(TRUE, FALSE),
    upper_bound = 10, upper_inclusive = c(TRUE, FALSE)
  )
  expect_no_error(validate_param_range(c(0, 10), "example_parameter", rules, "PGS"))
  expect_error(validate_param_range(0, "example_parameter", rules, "CTL"), "out of range")
  expect_error(validate_param_range(10, "example_parameter", rules, "CTL"), "out of range")
  duplicate <- data.table::rbindlist(list(rules, rules[1]))
  expect_no_error(validate_param_range(5, "example_parameter", duplicate))
  duplicate[3L, upper_bound := 9]
  expect_error(validate_param_range(5, "example_parameter", duplicate), "Duplicate parameter range")
  conflict <- data.table::copy(rules)
  conflict[species_short == "CTL", lower_bound := 10]
  expect_error(validate_param_range(5, "example_parameter", conflict, "CTL"), "Conflicting parameter range")
  invalid <- data.table::copy(rules)
  invalid[species_short == "CTL", species_short := "CTLL"]
  expect_error(validate_param_range(5, "example_parameter", invalid), "Invalid species/cohort scope")
  expect_error(validate_param_range(5, "example_parameter", rules, "DOG"), "species_short")
  expect_error(validate_param_range(5, "example_parameter", rules, "CTL", "XX"), "cohort_short")
  expect_error(validate_param_range(5, "absent_parameter", rules), "No parameter range rule")
  legacy <- rules[1, !c("species_short", "cohort_short")]
  expect_no_error(validate_param_range(10, "example_parameter", legacy, "CTL", "FA"))
  expect_named(legacy, c("variable", "lower_bound", "lower_inclusive", "upper_bound", "upper_inclusive"))
})

test_that("unbounded ranges accept finite values and reject infinities", {
  expect_no_error(validate_param_range(c(916, 1e6), "live_weight_male_adult"))
  expect_error(
    validate_param_range(c(916, Inf), "live_weight_male_adult"),
    "live_weight_male_adult.*must be finite"
  )
  expect_error(
    validate_param_range(-Inf, "live_weight_male_adult"),
    "live_weight_male_adult.*must be finite"
  )
})

test_that("standalone weights and modules use their supplied range context", {
  specific <- data.table::copy(parameter_rules[variable == "live_weight_female_adult"][1L])
  specific[, `:=`(range_species_short = "CTL", range_cohort_short = "FA", upper_bound = 400)]
  ranges <- data.table::rbindlist(list(parameter_rules, specific))
  testthat::local_mocked_bindings(parameter_rules = ranges, .package = "gleam")
  expect_error(calc_cohort_weights(cohort_short = "FA", live_weight_female_adult = 500, species_short = "CTL"), "out of range.*CTL/FA")
  expect_no_error(calc_cohort_weights(cohort_short = "FA", live_weight_female_adult = 500, species_short = "PGS"))
  # Omitting species continues to use the common bounds.
  expect_no_error(calc_cohort_weights(cohort_short = "FA", live_weight_female_adult = 500))
  cohorts <- data.table::data.table(
    herd_id = c("cattle", "pigs"), species_short = c("CTL", "PGS"),
    cohort_short = "FA", offtake_rate = 0, cohort_duration_days = 365
  )
  herd <- data.table::data.table(herd_id = c("cattle", "pigs"), live_weight_female_adult = c(350, 500))
  expect_no_error(run_weights_module(cohorts, herd, FALSE))
  herd[herd_id == "cattle", live_weight_female_adult := 500]
  expect_error(run_weights_module(cohorts, herd, FALSE), "out of range.*CTL/FA")
})

test_that("contextual range checks match feed IDs and allow missing optional values", {
  specific <- data.table::copy(parameter_rules[variable == "feed_gross_energy"][1L])
  specific[, `:=`(range_species_short = "CTL", range_cohort_short = "FJ", upper_bound = 20)]
  testthat::local_mocked_bindings(
    parameter_rules = data.table::rbindlist(list(parameter_rules, specific)), .package = "gleam"
  )
  context <- data.table::data.table(
    herd_id = 1:2, species_short = c("CTL", "PGS"), cohort_short = "FJ", feed_id = 1:2
  )
  feed <- data.table::data.table(feed_id = 1:3, feed_gross_energy = c(15, 40, 100))
  expect_no_error(check_contextual_parameter_ranges(feed, context))
  feed[feed_id == 1, feed_gross_energy := 25]
  expect_error(check_contextual_parameter_ranges(feed, context), "feed_id=1.*CTL/FJ")
  feed[feed_id == 1, feed_gross_energy := NA_real_]
  expect_no_error(check_contextual_parameter_ranges(feed, context))
})

test_that("both pipeline modes apply scoped ranges before calculations", {
  specific <- data.table::copy(parameter_rules[variable == "live_weight_female_adult"][1L])
  specific[, `:=`(range_species_short = "CTL", range_cohort_short = "FA", upper_bound = 1)]
  testthat::local_mocked_bindings(
    parameter_rules = data.table::rbindlist(list(parameter_rules, specific)), .package = "gleam"
  )
  path <- system.file("extdata/run_gleam_examples", package = "gleam")
  for (mode in c(FALSE, TRUE)) {
    cohort_file <- if (mode) "master_chrt_lvl_structure_data.csv" else "master_chrt_lvl_no_structure_mixed_data.csv"
    cohorts <- data.table::fread(file.path(path, cohort_file))[herd_id == 1]
    if (mode) cohorts <- cohorts[cohort_short == "FA"]
    selected_cohorts <- cohorts$cohort_short
    feed <- data.table::fread(file.path(path, "feed_rations_share_chrt.csv"))[herd_id == 1 & cohort_short %in% selected_cohorts]
    expect_error(run_gleam(
      has_herd_structure = mode, cohort_level_data = cohorts,
      herd_level_data = data.table::fread(file.path(path, "master_hrd_lvl_mixed_data.csv"))[herd_id == 1],
      feed_rations = feed,
      feed_params = data.table::fread(file.path(path, "feed_quality.csv"))[feed_id %in% feed$feed_id],
      feed_emissions = data.table::fread(file.path(path, "feed_emission_factors.csv"))[feed_id %in% feed$feed_id],
      manure_management_system_fraction = data.table::fread(file.path(path, "manure_management_system_fraction.csv"))[herd_id == 1 & cohort_short %in% selected_cohorts],
      manure_management_system_factors = data.table::fread(file.path(path, "manure_management_system_factors.csv"))[herd_id == 1],
      show_indicator = FALSE
    ), "out of range.*CTL/FA")
  }
})
