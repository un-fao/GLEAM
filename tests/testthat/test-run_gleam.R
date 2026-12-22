# Tests for run_gleam() — main pipeline entry point

run_gleam_examples_path <- local({
  p <- testthat::test_path("..", "..", "inst", "extdata", "run_gleam_examples")
  if (dir.exists(p)) p else system.file("extdata", "run_gleam_examples", package = "gleam")
})

demographic_cohorts <- c("FA", "FJ", "FS", "MA", "MJ", "MS")

# Load example data once at file scope to avoid re-reading CSVs in every test.
d_gleam <- local({
  path <- run_gleam_examples_path
  cohort_no_structure <- data.table::fread(
    file.path(path, "master_chrt_lvl_no_structure_mixed_data.csv")
  )
  cohort_structure <- data.table::fread(
    file.path(path, "master_chrt_lvl_structure_data.csv")
  )
  herd <- data.table::fread(file.path(path, "master_hrd_lvl_mixed_data.csv"))
  fn_herds <- unique(cohort_no_structure[cohort_short == "FN", herd_id])
  mn_herds <- unique(cohort_no_structure[cohort_short == "MN", herd_id])
  herd[is.na(prop_nondemo_fem_juv), prop_nondemo_fem_juv := 0]
  herd[is.na(prop_nondemo_mal_juv), prop_nondemo_mal_juv := 0]
  herd[!herd_id %in% fn_herds, prop_nondemo_fem_juv := 0]
  herd[!herd_id %in% mn_herds, prop_nondemo_mal_juv := 0]
  herd[is.na(live_weight_female_nondemographic_end), live_weight_female_nondemographic_end := live_weight_female_at_slaughter]
  herd[is.na(live_weight_male_nondemographic_end), live_weight_male_nondemographic_end := live_weight_male_at_slaughter]

  list(
    cohort_no_structure = cohort_no_structure,
    cohort_structure = cohort_structure,
    herd = herd,
    feed_rations = data.table::fread(
      file.path(path, "feed_rations_share_chrt.csv")
    ),
    feed_params = data.table::fread(file.path(path, "feed_quality.csv")),
    feed_emissions = data.table::fread(
      file.path(path, "feed_emission_factors.csv")
    ),
    mms_fraction = data.table::fread(
      file.path(path, "manure_management_system_fraction.csv")
    ),
    mms_factors = data.table::fread(
      file.path(path, "manure_management_system_factors.csv")
    )
  )
})

# The current full-pipeline master already includes the mixed herd cohorts.
d_gleam_mixed <- d_gleam

d_gleam_chk_industrial <- local({
  path <- run_gleam_examples_path

  list(
    cohort_no_structure = data.table::fread(
      file.path(path, "master_chrt_lvl_no_structure_nondemo_data.csv")
    ),
    herd = data.table::fread(
      file.path(path, "master_hrd_lvl_nondemo_data.csv")
    ),
    feed_rations = data.table::fread(
      file.path(path, "feed_rations_share_chrt_nondemo.csv")
    ),
    feed_params = data.table::fread(file.path(path, "feed_quality.csv")),
    feed_emissions = data.table::fread(
      file.path(path, "feed_emission_factors.csv")
    ),
    mms_fraction = data.table::fread(
      file.path(path, "manure_management_system_fraction_nondemo.csv")
    ),
    mms_factors = data.table::fread(
      file.path(path, "manure_management_system_factors_nondemo.csv")
    )
  )
})

# Helper: call run_gleam with defaults, allowing any argument to be overridden.
# Unlike modifyList, this preserves NULL overrides (important for NULL-rejection tests).
run_gleam_default <- function(data, has_herd_structure = FALSE, ...) {
  use_structure <- isTRUE(has_herd_structure)
  cohort_selected <- if (use_structure) data$cohort_structure else data$cohort_no_structure
  run_demographic_default <- any(cohort_selected$cohort_short %in% demographic_cohorts, na.rm = TRUE)
  run_nondemographic_default <- any(cohort_selected$cohort_short %in% c("FN", "MN"), na.rm = TRUE)
  defaults <- list(
    has_herd_structure = has_herd_structure,
    cohort_level_data = cohort_selected,
    herd_level_data = data$herd,
    feed_rations = data$feed_rations,
    feed_params = data$feed_params,
    feed_emissions = data$feed_emissions,
    manure_management_system_fraction = data$mms_fraction,
    manure_management_system_factors = data$mms_factors,
    run_demographic = run_demographic_default,
    run_nondemographic = run_nondemographic_default,
    show_indicator = FALSE
  )
  overrides <- list(...)
  for (nm in names(overrides)) defaults[nm] <- list(overrides[[nm]])
  do.call(run_gleam, defaults)
}

run_gleam_no_structure <- function(d, ...) run_gleam_default(d, has_herd_structure = FALSE, ...)
run_gleam_with_structure <- function(d, ...) run_gleam_default(d, has_herd_structure = TRUE, ...)

res_with_structure <- run_gleam_with_structure(d_gleam)
res_no_structure <- run_gleam_no_structure(d_gleam)

test_that("module examples match the mixed herd pipeline", {
  path <- system.file("extdata", "run_modules_examples", package = "gleam", mustWork = TRUE)
  expect_example <- function(file, results, keys) {
    stored <- data.table::fread(file.path(path, file))
    expected <- results[, names(stored), with = FALSE]
    data.table::setorderv(stored, keys)
    data.table::setorderv(expected, keys)
    expect_equal(
      as.data.frame(stored), as.data.frame(expected), tolerance = 1e-8,
      info = paste(file, "is out of date. Run Rscript data-raw/generate_module_examples.R")
    )
  }

  cohorts <- res_no_structure$cohort_level_results
  cohort_keys <- c("herd_id", "cohort_short", "nondemo_productive_phase_id")
  for (module in c(
    "weights", "metabolic_energy_req", "emissions_enteric", "nitrogen_balance",
    "emissions_manure", "production", "allocation", "aggregation"
  )) {
    expect_example(paste0(module, "_input_chrt_data.csv"), cohorts, cohort_keys)
  }

  nondemo_ids <- unique(cohorts[cohort_short %in% c("FN", "MN"), herd_id])
  expect_example(
    "nondemographic_herd_input_hrd_data.csv",
    res_no_structure$herd_level_results[herd_id %in% nondemo_ids], "herd_id"
  )
  expect_example(
    "aggregation_allocation_input_data.csv", res_no_structure$allocation_long,
    c("herd_id", "variable_name", "commodity_name", "commodity_type")
  )
})

test_that("all run functions accept only TRUE or FALSE for validate_inputs", {
  run_functions <- grep("^run_", getNamespaceExports("gleam"), value = TRUE)
  for (function_name in run_functions) {
    for (flag in list(NA, NULL, logical(), c(TRUE, FALSE), 0, 1, "FALSE")) {
      expect_error(
        do.call(getExportedValue("gleam", function_name), list(validate_inputs = flag)),
        "validate_inputs.*must be TRUE or FALSE"
      )
    }
  }
})

test_that("unchecked pipeline skips validators and preserves results in both modes", {
  previous <- options("gleam.validate", "gleam.validation_active", "gleam.validation_cache")
  # A real range lookup would fail with an empty rules table.
  testthat::local_mocked_bindings(
    parameter_rules = parameter_rules[0L], .package = "gleam"
  )
  for (mode in c(FALSE, TRUE)) {
    warnings <- character()
    result <- withCallingHandlers(
      run_gleam_default(d_gleam, has_herd_structure = mode, validate_inputs = c(enabled = FALSE)),
      warning = function(w) {
        warnings <<- c(warnings, conditionMessage(w))
        invokeRestart("muffleWarning")
      }
    )
    expect_length(warnings, 1L)
    expect_match(warnings, "Input validation has been turned off")
    expected <- if (mode) res_with_structure else res_no_structure
    expect_equal(result, expected, ignore_attr = TRUE)
    expect_identical(options("gleam.validate", "gleam.validation_active", "gleam.validation_cache"), previous)
  }
  expect_warning(
    expect_error(run_gleam_default(d_gleam, validate_inputs = TRUE), "parameter_rules.*must contain at least one row"),
    NA
  )
})

test_that("validation is restored after nested runs and calculation errors", {
  previous <- options("gleam.validate", "gleam.validation_active", "gleam.validation_cache")
  testthat::local_mocked_bindings(
    run_weights_module = function(...) {
      expect_false(validation_enabled())
      expect_error(run_gleam(simulation_duration = 0), "simulation_duration.*positive")
      expect_false(validation_enabled())
      stop("Example calculation failure")
    },
    .package = "gleam"
  )
  expect_warning(
    expect_error(run_gleam_with_structure(d_gleam, validate_inputs = FALSE), "Example calculation failure"),
    "Input validation has been turned off"
  )
  expect_identical(options("gleam.validate", "gleam.validation_active", "gleam.validation_cache"), previous)
  expect_error(calc_cohort_weights(cohort_short = "invalid"), "cohort_short")
})

test_that("standalone modules skip validation only when requested", {
  previous <- options("gleam.validate", "gleam.validation_active", "gleam.validation_cache")
  expected <- run_weights_module(
    d_gleam$cohort_structure, d_gleam$herd, show_indicator = FALSE
  )
  testthat::local_mocked_bindings(
    parameter_rules = parameter_rules[0L], .package = "gleam"
  )
  expect_warning(
    result <- run_weights_module(
      d_gleam$cohort_structure, d_gleam$herd, show_indicator = FALSE, validate_inputs = FALSE
    ),
    "Input validation has been turned off"
  )
  expect_equal(result, expected, ignore_attr = TRUE)
  expect_identical(options("gleam.validate", "gleam.validation_active", "gleam.validation_cache"), previous)
  expect_error(
    run_weights_module(d_gleam$cohort_structure, d_gleam$herd, show_indicator = FALSE),
    "parameter_rules.*must contain at least one row"
  )
  expect_identical(options("gleam.validate", "gleam.validation_active", "gleam.validation_cache"), previous)
})

test_that("standalone modules restore validation after calculation errors", {
  previous <- options("gleam.validate", "gleam.validation_active", "gleam.validation_cache")
  testthat::local_mocked_bindings(
    calc_cohort_weights = function(...) {
      expect_false(validation_enabled())
      stop("Example calculation failure")
    },
    .package = "gleam"
  )
  expect_warning(
    expect_error(
      run_weights_module(
        d_gleam$cohort_structure, d_gleam$herd, show_indicator = FALSE, validate_inputs = FALSE
      ),
      "Example calculation failure"
    ),
    "Input validation has been turned off"
  )
  expect_identical(options("gleam.validate", "gleam.validation_active", "gleam.validation_cache"), previous)
})

test_that("both pipeline modes reject an empty rule table", {
  testthat::local_mocked_bindings(parameter_rules = parameter_rules[0L], .package = "gleam")
  for (mode in c(FALSE, TRUE)) {
    expect_error(run_gleam_default(d_gleam, has_herd_structure = mode),
                 "parameter_rules.*must contain at least one row")
  }
})

test_that("modules share the pipeline cache and nested pipelines restore it", {
  previous <- options("gleam.validate", "gleam.validation_active", "gleam.validation_cache")
  caches <- list()
  original_setup <- setup_validation
  original_weights <- run_weights_module
  testthat::local_mocked_bindings(
    setup_validation = function(validate_inputs, new_cache = FALSE) {
      restore <- original_setup(validate_inputs, new_cache)
      caches[[length(caches) + 1L]] <<- getOption("gleam.validation_cache")
      restore
    },
    run_weights_module = function(...) {
      outer_cache <- getOption("gleam.validation_cache")
      expect_true(is.environment(outer_cache))
      original_weights(...)
      expect_identical(caches[[2L]], outer_cache)
      expect_error(run_gleam(simulation_duration = 0), "simulation_duration.*positive")
      expect_false(identical(caches[[3L]], outer_cache))
      expect_identical(getOption("gleam.validation_cache"), outer_cache)
      stop("Example calculation failure")
    },
    .package = "gleam"
  )
  expect_error(run_gleam_with_structure(d_gleam), "Example calculation failure")
  expect_length(caches, 3L)
  expect_identical(options("gleam.validate", "gleam.validation_active", "gleam.validation_cache"), previous)
  expect_error(calc_cohort_weights(cohort_short = "invalid"), "cohort_short")
})

test_that("cached rules still validate later values for the same species and cohort", {
  bad_herd <- data.table::copy(d_gleam$herd)
  bound <- max(bad_herd$live_weight_female_adult)
  rules <- data.table::copy(parameter_rules)
  rules[variable == "live_weight_female_adult", upper_bound := bound]
  testthat::local_mocked_bindings(parameter_rules = rules, .package = "gleam")
  bad_herd[herd_id == 2, live_weight_female_adult := bound + 1]
  expect_error(run_gleam_with_structure(d_gleam, herd_level_data = bad_herd),
               "live_weight_female_adult.*out of range.*CTL/")
})

test_that("both pipeline modes default missing mitigation to one and preserve supplied factors", {
  small <- lapply(d_gleam, function(data) {
    if ("herd_id" %in% names(data)) data[herd_id == 1L] else data.table::copy(data)
  })
  for (mode in c(FALSE, TRUE)) {
    cohorts <- data.table::copy(if (mode) small$cohort_structure else small$cohort_no_structure)
    baseline <- if (mode) res_with_structure else res_no_structure
    expect_false("ch4_mitigation_factor" %in% names(cohorts))
    expect_true(all(baseline$cohort_level_results$ch4_mitigation_factor == 1))
    cohorts[, ch4_mitigation_factor := 1]
    cohorts[1L, ch4_mitigation_factor := NA_real_]
    expect_error(run_gleam_default(small, has_herd_structure = mode,
      cohort_level_data = cohorts), "(?s)ch4_mitigation_factor.*herd=1", perl = TRUE)
    cohorts[, ch4_mitigation_factor := rep(c(0, 0.5, 1), length.out = .N)]
    result <- run_gleam_default(small, has_herd_structure = mode, cohort_level_data = cohorts)
    actual <- result$cohort_level_results
    cohort_keys <- c("herd_id", "cohort_short", "nondemo_productive_phase_id")
    reference <- baseline$cohort_level_results[actual, on = cohort_keys, ch4_enteric]
    expect_equal(actual$ch4_enteric, reference * actual$ch4_mitigation_factor)
    expect_equal(actual[cohorts, on = cohort_keys, ch4_mitigation_factor],
                 cohorts$ch4_mitigation_factor)
  }
})

# ---- validate_run_gleam_inputs: has_herd_structure ---------------------------
test_that("rejects non-logical has_herd_structure", {
  expect_error(
    run_gleam_default(d_gleam, has_herd_structure = "yes"),
    "single logical value"
  )
})

test_that("rejects NA has_herd_structure", {
  expect_error(
    run_gleam_default(d_gleam, has_herd_structure = NA),
    "not NA"
  )
})

test_that("existing herd structure ignores herd-simulation defaults", {
  expect_no_error(
    run_gleam(
      has_herd_structure = TRUE,
      cohort_level_data = d_gleam$cohort_structure,
      herd_level_data = data.table::fread(
        file.path(run_gleam_examples_path, "master_hrd_lvl_mixed_data.csv")
      ),
      feed_rations = d_gleam$feed_rations,
      feed_params = d_gleam$feed_params,
      feed_emissions = d_gleam$feed_emissions,
      manure_management_system_fraction = d_gleam$mms_fraction,
      manure_management_system_factors = d_gleam$mms_factors,
      show_indicator = FALSE
    )
  )
})

# ---- validate_run_gleam_inputs: simulation_duration --------------------------
test_that("rejects non-numeric simulation_duration", {
  expect_error(
    run_gleam_no_structure(d_gleam, simulation_duration = "365"),
    "simulation_duration.*numeric"
  )
})

test_that("rejects non-positive simulation_duration", {
  expect_error(
    run_gleam_no_structure(d_gleam, simulation_duration = 0),
    "simulation_duration.*positive"
  )
})

# ---- validate_run_gleam_inputs: global_warming_potential_set -----------------
test_that("rejects invalid global_warming_potential_set", {
  expect_error(
    run_gleam_no_structure(d_gleam, global_warming_potential_set = "AR3"),
    "global_warming_potential_set"
  )
})

# ---- validate_run_gleam_inputs: data frame checks ----------------------------
test_that("rejects NULL cohort_level_data", {
  expect_error(
    run_gleam_no_structure(d_gleam, cohort_level_data = NULL),
    "cohort_level_data.*must be a data frame"
  )
})

test_that("rejects NULL herd_level_data", {
  expect_error(
    run_gleam_no_structure(d_gleam, herd_level_data = NULL),
    "herd_level_data.*must be a data frame"
  )
})

test_that("rejects NULL feed_rations", {
  expect_error(
    run_gleam_no_structure(d_gleam, feed_rations = NULL),
    "feed_rations.*must be a data frame"
  )
})

test_that("unknown ration feed IDs are reported before feed nutrient checks", {
  rations <- data.table::copy(d_gleam$feed_rations)
  rations[1L, feed_id := "NOPE"]
  expected <- "(?s)feed_params.*unknown.*feed_id.*NOPE"
  expect_error(run_gleam_with_structure(d_gleam, feed_rations = rations), expected, perl = TRUE)
  expect_error(
    run_ration_quality_module(rations, d_gleam$feed_params, show_indicator = FALSE), expected, perl = TRUE
  )
})

test_that("negative gross energy is rejected before the weights or digestibility calculations", {
  feeds <- data.table::copy(d_gleam$feed_params)
  feeds[feed_id == d_gleam$feed_rations$feed_id[[1L]], feed_gross_energy := -1]
  testthat::local_mocked_bindings(
    run_weights_module = function(...) stop("Reached weight calculations"),
    calc_feed_digestibility_fraction = function(...) stop("Reached digestibility calculations"),
    .package = "gleam"
  )

  expect_error(
    run_gleam_with_structure(d_gleam, feed_params = feeds),
    "feed_gross_energy.*out of range"
  )
  expect_error(
    run_ration_quality_module(d_gleam$feed_rations, feeds, show_indicator = FALSE),
    "feed_gross_energy.*out of range"
  )
})

test_that("feed energy above gross energy is rejected before calculations", {
  feeds <- data.table::copy(d_gleam$feed_params)
  feeds[1L, feed_digestible_energy_ruminant := feed_gross_energy + 1]
  testthat::local_mocked_bindings(
    run_weights_module = function(...) stop("Reached weight calculations"),
    calc_feed_digestibility_fraction = function(...) stop("Reached digestibility calculations"),
    .package = "gleam"
  )
  expected <- "feed_digestible_energy_ruminant.*must be less than or equal to.*feed_gross_energy"
  expect_error(run_gleam_with_structure(d_gleam, feed_params = feeds), expected)
  expect_error(
    run_ration_quality_module(d_gleam$feed_rations, feeds, show_indicator = FALSE), expected
  )
})

test_that("rejects NULL feed_params", {
  expect_error(
    run_gleam_no_structure(d_gleam, feed_params = NULL),
    "feed_params.*must be a data frame"
  )
})

test_that("rejects NULL feed_emissions", {
  expect_error(
    run_gleam_no_structure(d_gleam, feed_emissions = NULL),
    "feed_emissions.*must be a data frame"
  )
})

test_that("rejects NULL manure_management_system_fraction", {
  expect_error(
    run_gleam_no_structure(d_gleam, manure_management_system_fraction = NULL),
    "manure_management_system_fraction.*must be a data frame"
  )
})

test_that("rejects NULL manure_management_system_factors", {
  expect_error(
    run_gleam_no_structure(d_gleam, manure_management_system_factors = NULL),
    "manure_management_system_factors.*must be a data frame"
  )
})

# ---- validate_run_gleam_inputs: calculated columns blocked -------------------
test_that("rejects cohort data containing calculated columns", {
  bad_cohort <- data.table::copy(d_gleam$cohort_no_structure)
  bad_cohort[, daily_weight_gain := 0.5]
  expect_error(
    run_gleam_no_structure(d_gleam, cohort_level_data = bad_cohort),
    "daily_weight_gain"
  )
})

test_that("blocks cohort_stock_size in no-structure mode", {
  bad_cohort <- data.table::copy(d_gleam$cohort_no_structure)
  bad_cohort[, cohort_stock_size := 100]
  expect_error(
    run_gleam_no_structure(d_gleam, cohort_level_data = bad_cohort),
    "cohort_stock_size"
  )
})

test_that("allows cohort_stock_size in structure mode", {
  expect_true("cohort_stock_size" %in% names(d_gleam$cohort_structure))
})

# ---- validate_run_gleam_inputs: herd_id consistency -------------------------
test_that("rejects mismatched herd_id across inputs", {
  bad_herd <- data.table::copy(d_gleam$herd)
  bad_herd[, `:=`(
    prop_nondemo_fem_juv = 0,
    prop_nondemo_mal_juv = 0
  )]
  bad_herd[, herd_id := paste0(herd_id, "_bad")]
  error <- expect_error(
    run_gleam_no_structure(d_gleam, herd_level_data = bad_herd),
    "same.*herd_id"
  )
  expect_match(conditionMessage(error), "1_bad", fixed = TRUE)
})

test_that("rejects missing FN rows when prop_nondemo_fem_juv is positive", {
  bad_cohort <- data.table::copy(d_gleam_mixed$cohort_no_structure)
  bad_cohort <- bad_cohort[!(herd_id == 9 & cohort_short == "FN")]

  expect_error(
    run_gleam_no_structure(d_gleam_mixed, cohort_level_data = bad_cohort),
    "Missing .*FN.*herd_id.*9|proportion_nondemographic"
  )
})

test_that("rejects missing MN rows when prop_nondemo_mal_juv is positive", {
  bad_cohort <- data.table::copy(d_gleam_mixed$cohort_no_structure)
  bad_cohort <- bad_cohort[!(herd_id == 1 & cohort_short == "MN")]

  expect_error(
    run_gleam_no_structure(d_gleam_mixed, cohort_level_data = bad_cohort),
    "Missing .*MN.*herd_id.*1|proportion_nondemographic"
  )
})

# ---- run_gleam: return structure ---------------------------------------------
test_that("run_gleam returns a named list with expected elements", {
  expect_type(res_with_structure, "list")
  expect_named(
    res_with_structure,
    c("cohort_level_results", "herd_level_results", "allocation_long", "aggregation_results"),
    ignore.order = FALSE
  )
})

test_that("aggregation_results has expected sub-elements", {
  expect_named(
    res_with_structure$aggregation_results,
    c("results_emissions", "results_feed", "results_production", "results_nitrogen"),
    ignore.order = FALSE
  )
})

# ---- run_gleam: has_herd_structure = TRUE ------------------------------------
test_that("run_gleam succeeds with has_herd_structure = TRUE", {
  cohort <- res_with_structure$cohort_level_results
  expect_s3_class(cohort, "data.table")
  expect_true(nrow(cohort) > 0)
  expect_true("herd_id" %in% names(cohort))
  expect_true("cohort_short" %in% names(cohort))
})

test_that("run_gleam TRUE path produces weight columns", {
  cohort <- res_with_structure$cohort_level_results
  weight_cols <- c(
    "live_weight_mature_stage", "daily_weight_gain", "live_weight_cohort_average"
  )
  for (col in weight_cols) {
    expect_true(col %in% names(cohort), info = paste("Missing column:", col))
  }
})

test_that("run_gleam TRUE path produces energy columns", {
  cohort <- res_with_structure$cohort_level_results
  energy_cols <- c(
    "metabolic_energy_req_maintenance", "metabolic_energy_req_total", "ration_intake"
  )
  for (col in energy_cols) {
    expect_true(col %in% names(cohort), info = paste("Missing column:", col))
  }
})

test_that("run_gleam TRUE path produces ration quality columns", {
  cohort <- res_with_structure$cohort_level_results
  ration_cols <- c(
    "ration_gross_energy", "ration_digestibility_fraction", "ration_nitrogen"
  )
  for (col in ration_cols) {
    expect_true(col %in% names(cohort), info = paste("Missing column:", col))
  }
})

test_that("run_gleam TRUE path produces enteric emission columns", {
  cohort <- res_with_structure$cohort_level_results
  enteric_cols <- c("ch4_conversion_factor_ym", "ch4_enteric")
  for (col in enteric_cols) {
    expect_true(col %in% names(cohort), info = paste("Missing column:", col))
  }
})

test_that("run_gleam TRUE path produces nitrogen balance columns", {
  cohort <- res_with_structure$cohort_level_results
  nitrogen_cols <- c("nitrogen_intake", "nitrogen_retention", "nitrogen_excretion")
  for (col in nitrogen_cols) {
    expect_true(col %in% names(cohort), info = paste("Missing column:", col))
  }
})

test_that("run_gleam TRUE path produces manure emission columns", {
  cohort <- res_with_structure$cohort_level_results
  manure_cols <- c(
    "volatile_solids",
    "ch4_manure_pasture", "ch4_manure_burned", "ch4_manure_other",
    "n2o_manure_pasture_total", "n2o_manure_burned_total", "n2o_manure_other_total"
  )
  for (col in manure_cols) {
    expect_true(col %in% names(cohort), info = paste("Missing column:", col))
  }
})

test_that("run_gleam TRUE path produces feed emission columns", {
  cohort <- res_with_structure$cohort_level_results
  feed_emission_cols <- c(
    "co2_ration_fertilizer", "co2_ration_pesticides",
    "n2o_ration_fertilizer", "ch4_ration_rice"
  )
  for (col in feed_emission_cols) {
    expect_true(col %in% names(cohort), info = paste("Missing column:", col))
  }
})

test_that("run_gleam TRUE path produces production columns", {
  cohort <- res_with_structure$cohort_level_results
  production_cols <- c(
    "milk_production_fpcm_cohort", "meat_production_live_weight_cohort",
    "meat_production_protein_cohort"
  )
  for (col in production_cols) {
    expect_true(col %in% names(cohort), info = paste("Missing column:", col))
  }
})

test_that("run_gleam TRUE path produces allocation energy columns", {
  cohort <- res_with_structure$cohort_level_results
  allocation_cols <- c(
    "milk_allocation_energy", "meat_allocation_energy",
    "fibre_allocation_energy", "work_allocation_energy"
  )
  for (col in allocation_cols) {
    expect_true(col %in% names(cohort), info = paste("Missing column:", col))
  }
})

test_that("run_gleam TRUE path preserves the structured cohort set per herd", {
  cohort <- res_with_structure$cohort_level_results
  for (hid in unique(cohort$herd_id)) {
    result_rows <- cohort[herd_id == hid, .(cohort_short, nondemo_productive_phase_id)]
    input_rows <- d_gleam$cohort_structure[
      herd_id == hid, .(cohort_short, nondemo_productive_phase_id)
    ]
    data.table::setorder(result_rows, cohort_short, nondemo_productive_phase_id)
    data.table::setorder(input_rows, cohort_short, nondemo_productive_phase_id)
    expect_equal(result_rows, input_rows, info = paste("herd_id:", hid))
  }
})

test_that("run_gleam TRUE path produces calculated columns", {
  cohort <- res_with_structure$cohort_level_results
  expected_cols <- c(
    "live_weight_mature_stage", "daily_weight_gain",
    "metabolic_energy_req_total", "ration_intake",
    "ration_gross_energy"
  )
  for (col in expected_cols) {
    expect_true(col %in% names(cohort), info = paste("Missing column:", col))
  }
})

test_that("run_gleam TRUE path preserves cohort_stock_size from input", {
  cohort <- res_with_structure$cohort_level_results
  expect_true("cohort_stock_size" %in% names(cohort))
  input_sizes <- d_gleam$cohort_structure[, .(
    herd_id, cohort_short, nondemo_productive_phase_id, cohort_stock_size
  )]
  result_sizes <- cohort[, .(
    herd_id, cohort_short, nondemo_productive_phase_id, cohort_stock_size
  )]
  data.table::setorder(input_sizes, herd_id, cohort_short, nondemo_productive_phase_id)
  data.table::setorder(result_sizes, herd_id, cohort_short, nondemo_productive_phase_id)
  expect_equal(result_sizes, input_sizes, ignore_attr = TRUE)
})

# ---- run_gleam: output consistency -------------------------------------------
test_that("TRUE path includes key shared output columns", {
  cohort <- res_with_structure$cohort_level_results
  shared_cols <- c(
    "herd_id", "cohort_short", "live_weight_mature_stage", "daily_weight_gain",
    "metabolic_energy_req_total", "ration_intake",
    "ration_gross_energy", "ration_digestibility_fraction"
  )
  for (col in shared_cols) {
    expect_true(col %in% names(cohort), info = paste("Missing:", col))
  }
})

test_that("numeric output columns contain no NA values for key fields", {
  cohort <- res_with_structure$cohort_level_results
  key_cols <- c("metabolic_energy_req_total", "ration_intake", "ration_gross_energy")
  for (col in key_cols) {
    expect_false(anyNA(cohort[[col]]), info = paste("NA found in", col))
  }
})

# ---- run_gleam: allocation_long output ---------------------------------------
test_that("allocation_long has expected columns", {
  alloc <- res_with_structure$allocation_long
  expect_s3_class(alloc, "data.table")
  expected_cols <- c(
    "herd_id", "species_short", "variable_name",
    "commodity_name", "commodity_type", "allocation_share"
  )
  for (col in expected_cols) {
    expect_true(col %in% names(alloc), info = paste("Missing column:", col))
  }
})

test_that("allocation_long allocation_share is between 0 and 1", {
  alloc <- res_with_structure$allocation_long
  expect_true(all(alloc$allocation_share >= 0 & alloc$allocation_share <= 1))
})

# ---- run_gleam: aggregation_results output -----------------------------------
test_that("aggregation results_emissions is non-empty data.table", {
  emissions <- res_with_structure$aggregation_results$results_emissions
  expect_s3_class(emissions, "data.table")
  expect_true(nrow(emissions) > 0)
})

test_that("aggregation results_production is non-empty data.table", {
  production <- res_with_structure$aggregation_results$results_production
  expect_s3_class(production, "data.table")
  expect_true(nrow(production) > 0)
})

test_that("aggregation results_feed is non-empty data.table", {
  feed <- res_with_structure$aggregation_results$results_feed
  expect_s3_class(feed, "data.table")
  expect_true(nrow(feed) > 0)
})

test_that("aggregation results_nitrogen is non-empty data.table", {
  nitrogen <- res_with_structure$aggregation_results$results_nitrogen
  expect_s3_class(nitrogen, "data.table")
  expect_true(nrow(nitrogen) > 0)
})


d_gleam_mixed_chickens <- lapply(d_gleam, function(data) {
  if ("herd_id" %in% names(data)) data[herd_id %in% c(14, 15)] else data.table::copy(data)
})
d_gleam_mixed_chickens$herd <- data.table::fread(file.path(
  run_gleam_examples_path, "master_hrd_lvl_mixed_data.csv"
))[herd_id %in% c(14, 15)]

test_that("missing herd coverage names the input table and herd ID", {
  tables <- c(feed_rations = "feed_rations", manure_management_system_fraction = "mms_fraction")
  for (argument in names(tables)) {
    table <- tables[[argument]]
    inputs <- d_gleam_mixed_chickens
    inputs[[table]] <- inputs[[table]][herd_id != 14]
    error <- expect_error(run_gleam_no_structure(inputs), "same.*herd_id")
    expect_match(conditionMessage(error), argument, fixed = TRUE)
    expect_match(conditionMessage(error), "14", fixed = TRUE)

    inputs[[table]] <- inputs[[table]][0L]
    empty_error <- expect_error(run_gleam_no_structure(inputs), "same.*herd_id")
    expect_match(conditionMessage(empty_error), argument, fixed = TRUE)
    expect_match(conditionMessage(empty_error), "14", fixed = TRUE)
    expect_match(conditionMessage(empty_error), "15", fixed = TRUE)
  }
})

test_that("missing manure fractions name the affected herd and cohort", {
  fractions <- d_gleam_mixed_chickens$mms_fraction[!(herd_id == 14 & cohort_short == "FA")]
  error <- expect_error(
    run_gleam_no_structure(d_gleam_mixed_chickens, manure_management_system_fraction = fractions),
    "Missing required rows"
  )
  expect_match(conditionMessage(error), "manure_management_system_fraction", fixed = TRUE)
  expect_match(conditionMessage(error), "herd=14, cohort=FA", fixed = TRUE)
  expect_false(grepl("non_demographic_phase=", conditionMessage(error), fixed = TRUE))
})

test_that("missing manure phases identify every affected combination", {
  fractions <- d_gleam_mixed_chickens$mms_fraction[
    !(nondemo_productive_phase_id %in% 2 &
        ((herd_id == 14 & cohort_short == "FN") | (herd_id == 15 & cohort_short == "MN")))
  ]
  error <- expect_error(
    run_gleam_no_structure(d_gleam_mixed_chickens, manure_management_system_fraction = fractions),
    "Missing herd/cohort combinations"
  )
  message <- gsub("[[:space:]]+", " ", conditionMessage(error))
  expect_match(message, "herd=14, cohort=FN, non_demographic_phase=2", fixed = TRUE)
  expect_match(message, "herd=15, cohort=MN, non_demographic_phase=2", fixed = TRUE)
})

test_that("run_gleam rejects missing demographic rations instead of dropping cohorts", {
  missing_demographic <- d_gleam_mixed_chickens$feed_rations[
    !cohort_short %in% demographic_cohorts
  ]
  error <- expect_error(
    suppressMessages(run_gleam_no_structure(d_gleam_mixed_chickens,
      feed_rations = missing_demographic
    )),
    "Missing feed rations"
  )
  expect_match(conditionMessage(error), "herd=14, cohort=FA", fixed = TRUE)
  expect_match(conditionMessage(error), "herd=15, cohort=MS", fixed = TRUE)
  expect_false(grepl("non_demographic_phase=", conditionMessage(error), fixed = TRUE))
})

test_that("run_gleam requires ration coverage for each non-demographic phase", {
  missing_phase <- d_gleam_mixed_chickens$feed_rations[
    !(herd_id == 14 & cohort_short == "FN" & nondemo_productive_phase_id == 2)
  ]
  for (has_structure in c(FALSE, TRUE)) {
    error <- expect_error(
      suppressMessages(run_gleam_default(d_gleam_mixed_chickens,
        has_herd_structure = has_structure, feed_rations = missing_phase
      )),
      "Missing feed rations"
    )
    message <- gsub("[[:space:]]+", " ", conditionMessage(error))
    expect_match(message, "herd=14, cohort=FN, non_demographic_phase=2", fixed = TRUE)
  }
})

test_that("shipped mixed chickens retain all cohorts and stock without weaning weights", {
  herd <- d_gleam_mixed_chickens$herd[, !"live_weight_at_weaning"]
  result <- suppressMessages(run_gleam_no_structure(d_gleam_mixed_chickens, herd_level_data = herd))
  output <- result$cohort_level_results
  key_cols <- c("herd_id", "species_short", "cohort_short", "nondemo_productive_phase_id")
  actual_keys <- output[, ..key_cols]
  expected_keys <- d_gleam_mixed_chickens$cohort_no_structure[, ..key_cols]
  data.table::setorderv(actual_keys, key_cols)
  data.table::setorderv(expected_keys, key_cols)
  expect_equal(as.data.frame(actual_keys), as.data.frame(expected_keys))

  phase1_chicks <- output[cohort_short %in% c("FN", "MN") & nondemo_productive_phase_id == 1]
  expect_equal(
    phase1_chicks$live_weight_cohort_initial,
    herd$live_weight_at_birth[match(phase1_chicks$herd_id, herd$herd_id)]
  )

  for (id in c(14, 15)) {
    expect_equal(
      sum(output[herd_id == id, cohort_stock_size]),
      d_gleam_mixed_chickens$herd[herd_id == id, herd_size_total]
    )
  }
  expect_true(all(output$ration_intake > 0))
  expect_true(all(output$ch4_manure_other > 0))
  expect_equal(
    sum(result$aggregation_results$results_feed[variable_name == "ration_intake", value_total]),
    sum(output$ration_intake * output$cohort_stock_size) * 365
  )

  herd[, live_weight_at_weaning := 0.08]
  legacy <- suppressMessages(run_gleam_no_structure(d_gleam_mixed_chickens, herd_level_data = herd))
  expect_equal(legacy$cohort_level_results, output)
})

test_that("non-demographic fraction examples match the cohort phases", {
  key_cols <- c("herd_id", "cohort_short", "nondemo_productive_phase_id")
  expected <- unique(d_gleam_chk_industrial$cohort_no_structure[, ..key_cols])
  data.table::setorderv(expected, key_cols)
  fractions <- list(
    feed_ration_fraction = d_gleam_chk_industrial$feed_rations,
    manure_management_system_fraction = d_gleam_chk_industrial$mms_fraction
  )
  for (fraction_col in names(fractions)) {
    data <- fractions[[fraction_col]]
    actual <- unique(data[, ..key_cols])
    data.table::setorderv(actual, key_cols)
    expect_equal(actual, expected)
    totals <- data[, lapply(.SD, sum), by = key_cols, .SDcols = fraction_col]
    expect_equal(totals[[fraction_col]], rep(1, nrow(totals)))
  }
})

test_that("industrial chickens complete the non-demographic-only pipeline", {
  input <- data.table::fread(file.path(
    run_gleam_examples_path, "master_chrt_lvl_no_structure_nondemo_data.csv"
  ))
  expect_equal(nrow(input), 6L)
  expect_true(all(input$cohort_short %in% c("FN", "MN")))
  expect_setequal(input$herd_id, c(14L, 15L))
  expect_equal(
    d_gleam_chk_industrial$mms_factors,
    d_gleam$mms_factors[herd_id %in% input$herd_id]
  )

  expect_no_warning(
    result <- suppressMessages(run_gleam_no_structure(d_gleam_chk_industrial))
  )
  output <- result$cohort_level_results

  expect_equal(nrow(output), nrow(d_gleam_chk_industrial$cohort_no_structure))
  expect_true(all(output$species_short == "CHK"))
  expect_true(all(output$cohort_short %in% c("FN", "MN")))
  expect_true(all(output$cohort_stock_size > 0))
  expect_true(all(is.finite(output$ration_intake)))
  expect_true(all(output$ration_intake > 0))
  expect_equal(output$ch4_enteric, rep(0, nrow(output)))
  expect_gt(sum(output$meat_production_live_weight_cohort), 0)
  expect_equal(
    sum(result$aggregation_results$results_feed[variable_name == "ration_intake", value_total]),
    sum(output$ration_intake * output$cohort_stock_size) * 365
  )
  expect_true(all(vapply(result$aggregation_results, nrow, integer(1)) > 0L))
})

test_that("the non-demographic pipeline allows omitted demographic production inputs", {
  optional_cols <- c(
    "live_weight_female_adult", "live_weight_male_adult", "live_weight_at_weaning",
    "live_weight_female_at_slaughter", "live_weight_male_at_slaughter",
    "milk_yield_day", "lactating_females_fraction",
    "milk_protein_fraction", "milk_fat_fraction", "milk_lactose_fraction",
    "milk_protein_fraction_standard", "milk_fat_fraction_standard", "milk_lactose_fraction_standard",
    "fibre_yield_year"
  )
  legacy_herd <- data.table::copy(d_gleam_chk_industrial$herd)
  missing_cols <- setdiff(optional_cols, names(legacy_herd))
  if (length(missing_cols) > 0L) {
    legacy_herd[, (missing_cols) := NA_real_]
  }
  legacy <- suppressMessages(run_gleam_no_structure(
    d_gleam_chk_industrial, herd_level_data = legacy_herd
  ))

  reduced_herd <- data.table::copy(legacy_herd)
  reduced_herd[, (optional_cols) := NULL]
  expect_no_warning(result <- suppressMessages(run_gleam_no_structure(
    d_gleam_chk_industrial, herd_level_data = reduced_herd
  )))
  expect_false(any(optional_cols %in% names(reduced_herd)))
  expect_equal(result$cohort_level_results, legacy$cohort_level_results)
  expect_equal(result$allocation_long, legacy$allocation_long)
  expect_equal(result$aggregation_results, legacy$aggregation_results)
})

# Simulated-herd pipeline integration tests

d_gleam_diversion <- lapply(d_gleam, function(data) {
  if ("herd_id" %in% names(data)) data[data$herd_id == 9] else data.table::copy(data)
})
d_gleam_diversion$cohort_no_structure <- data.table::fread(system.file(
  "extdata/run_gleam_examples/master_chrt_lvl_no_structure_mixed_data.csv", package = "gleam"
))[herd_id == 9]
d_gleam_diversion$herd <- data.table::fread(system.file(
  "extdata/run_gleam_examples/master_hrd_lvl_mixed_data.csv", package = "gleam"
))[herd_id == 9]

test_that("the full pipeline simulates a demographic herd without supplied population sizes", {
  data <- data.table::copy(d_gleam_diversion)
  data$cohort_no_structure[cohort_short %in% c("FN", "MN"), cohort_duration_days := NA_real_]
  data$herd[, `:=`(prop_nondemo_fem_juv = 0, prop_nondemo_mal_juv = 0)]
  expect_false("cohort_stock_size" %in% names(data$cohort_no_structure))

  expect_warning(
    result <- suppressMessages(run_gleam_no_structure(data,
      run_demographic = TRUE,
      run_nondemographic = FALSE, show_indicator = FALSE
    )),
    "are ignored because"
  )

  expect_equal(nrow(result$cohort_level_results), 6L)
  expect_equal(sum(result$cohort_level_results$cohort_stock_size), data$herd$herd_size_total)
  expect_true(all(result$cohort_level_results$ration_intake > 0))
  expect_true(all(vapply(result$aggregation_results, nrow, integer(1)) > 0L))
})

test_that("the full pipeline simulates diversion and retains both non-demographic phases downstream", {
  data <- data.table::copy(d_gleam_diversion)
  expect_false("cohort_stock_size" %in% names(data$cohort_no_structure))
  expect_gt(data$herd$prop_nondemo_fem_juv, 0)
  expect_gt(data$herd$prop_nondemo_mal_juv, 0)

  result <- suppressMessages(run_gleam_no_structure(data,
    run_demographic = TRUE,
    run_nondemographic = TRUE, show_indicator = FALSE
  ))
  output <- result$cohort_level_results
  nondemo <- output[cohort_short %in% c("FN", "MN")]
  key_cols <- c("herd_id", "cohort_short", "nondemo_productive_phase_id")

  actual_keys <- output[, ..key_cols]
  expected_keys <- data$cohort_no_structure[, ..key_cols]
  data.table::setorderv(actual_keys, key_cols)
  data.table::setorderv(expected_keys, key_cols)
  expect_equal(as.data.frame(actual_keys), as.data.frame(expected_keys))
  expect_equal(nrow(nondemo), 4L)
  expect_true(all(nondemo$cohort_stock_size > 0))
  expect_equal(
    nondemo[nondemo_productive_phase_id == 1, live_weight_cohort_initial],
    rep(data$herd$live_weight_at_weaning, 2)
  )
  expect_equal(sum(output$cohort_stock_size), data$herd$herd_size_total)
  expect_equal(
    result$herd_level_results$cohort_stock_fem_annual_nondemo,
    output[cohort_short == "FJ", cohort_stock_annual_nondemographic]
  )
  expect_equal(
    result$herd_level_results$cohort_stock_mal_annual_nondemo,
    output[cohort_short == "MJ", cohort_stock_annual_nondemographic]
  )

  downstream <- c(
    "live_weight_cohort_average", "ration_gross_energy", "ration_intake",
    "metabolic_energy_req_total", "ch4_enteric", "nitrogen_excretion",
    "volatile_solids", "ch4_manure_other", "n2o_manure_other_total",
    "co2_ration_fertilizer", "meat_production_live_weight_cohort", "meat_allocation_energy"
  )
  expect_true(all(downstream %in% names(nondemo)))
  expect_true(all(is.finite(as.matrix(nondemo[, ..downstream]))))
  expect_true(all(nondemo$ration_intake > 0))
  expect_true(all(nondemo$nitrogen_excretion > 0))
  expect_gt(sum(nondemo$meat_production_live_weight_cohort), 0)
  expect_equal(
    result$aggregation_results$results_feed[variable_name == "ration_intake", value_total],
    sum(output$ration_intake * output$cohort_stock_size) * 365
  )
  expect_true(all(vapply(result$aggregation_results, nrow, integer(1)) > 0L))
})

test_that("long non-demographic phases retain stock, offtake and downstream production", {
  data <- data.table::copy(d_gleam_diversion)
  data$cohort_no_structure[
    cohort_short %in% c("FN", "MN"),
    cohort_duration_days := ifelse(nondemo_productive_phase_id == 1, 400, 50)
  ]
  result <- suppressMessages(run_gleam_no_structure(data,
    run_demographic = TRUE, run_nondemographic = TRUE, show_indicator = FALSE
  ))
  output <- result$cohort_level_results
  phase2 <- output[cohort_short %in% c("FN", "MN") & nondemo_productive_phase_id == 2]
  expect_equal(nrow(phase2), 2L)
  expect_equal(sum(output$cohort_stock_size), data$herd$herd_size_total)
  expect_true(all(phase2$cohort_stock_size > 0))
  expect_true(all(phase2$offtake_heads_assessment > 0))
  expect_true(all(phase2$meat_production_live_weight_cohort > 0))
  fields <- c("ration_intake", "nitrogen_excretion", "ch4_manure_other")
  expect_true(all(is.finite(as.matrix(phase2[, ..fields]))))
  expect_true(all(phase2$ration_intake > 0))
})

# ---- run_gleam: non-demographic input fixes ----------------------------------
subset_gleam_herds <- function(data, herds) {
  lapply(data, function(table) {
    if ("herd_id" %in% names(table)) table[herd_id %in% herds] else data.table::copy(table)
  })
}

test_that("herd 3 avoids the male share warning with a 1650-day adult male cohort", {
  data <- subset_gleam_herds(d_gleam_mixed, 3)
  cohort <- data$cohort_no_structure
  expect_equal(cohort[cohort_short == "MA", cohort_duration_days], 1650)
  expect_no_warning(
    run_demographic_herd_module(cohort, data$herd, show_indicator = FALSE)
  )

  # The previous duration lets adult males outlast the shrinking breeding herd.
  cohort[cohort_short == "MA", cohort_duration_days := 2090L]
  expect_warning(
    run_demographic_herd_module(cohort, data$herd, show_indicator = FALSE),
    "Herd 3: .*male cohort shares may continue to change"
  )
})

test_that("common range errors identify the herd after joining herd inputs to cohorts", {
  data <- subset_gleam_herds(d_gleam, c(1L, 2L))
  data$herd <- data$herd[2:1]
  invalid <- c(milk_yield_day = 101, live_weight_female_adult = -1, carcass_dressing_fraction = Inf)
  for (parameter in names(invalid)) {
    herd <- data.table::copy(data$herd)
    herd[herd_id == 1L, (parameter) := invalid[[parameter]]]
    expect_error(
      run_gleam_with_structure(data, herd_level_data = herd),
      paste0("(?s)", parameter, ".*out of range.*herd=1"), perl = TRUE
    )
  }
})

test_that("a zero-energy ration identifies the affected cohort before intake calculations", {
  data <- subset_gleam_herds(d_gleam, 1L)
  data$feed_rations <- data$feed_rations[cohort_short != "FA" | feed_id == "F221"]
  data$feed_rations[cohort_short == "FA", feed_ration_fraction := 1]
  energy_columns <- grep("^feed_(gross|digestible|metabolizable)_energy", names(data$feed_params), value = TRUE)
  data$feed_params[feed_id == "F221", (energy_columns) := 0]
  for (mode in c(FALSE, TRUE)) {
    expect_warning(
      expect_error(
        run_gleam_default(data, has_herd_structure = mode),
        "ration_gross_energy.*herd=1, cohort=FA"
      ),
      "(?s)Zero energy.*F221.*Largest share 100%", perl = TRUE
    )
  }
})

test_that("the pipeline warns once for a zero-energy feed shared across cohorts and continues", {
  data <- subset_gleam_herds(d_gleam, 1L)
  energy_columns <- grep("^feed_(gross|digestible|metabolizable)_energy", names(data$feed_params), value = TRUE)
  data$feed_params[feed_id == "F221", (energy_columns) := 0]
  for (mode in c(FALSE, TRUE)) {
    warnings <- capture_warnings(result <- run_gleam_default(data, has_herd_structure = mode))
    expect_length(warnings, 1L)
    expect_match(warnings, "(?s)Zero energy.*F221.*Cake of Cottonseed.*herd=1", perl = TRUE)
    expect_true(all(is.finite(result$cohort_level_results$ration_intake)))
  }
})

test_that("herds with zero production still report emissions", {
  data <- subset_gleam_herds(d_gleam, c(1L, 9L))
  data$cohort_structure[, offtake_heads_assessment := 0]
  data$herd[herd_id == 1L, `:=`(milk_yield_day = 0, lactating_females_fraction = 0)]

  result <- run_gleam_with_structure(data)
  results <- result$aggregation_results
  expect_true(all(results$results_production$value_total == 0))
  expect_true(all(results$results_emissions$commodity_name == "Other"))
  expect_equal(results$results_emissions$allocation_share, rep(1, nrow(results$results_emissions)))
  enteric_co2eq <- result$cohort_level_results[
    , .(value = sum(ch4_enteric * cohort_stock_size) * 365 * 27), by = herd_id
  ]
  expect_equal(
    results$results_emissions[variable_name == "ch4_enteric", value_total_allocated_co2eq],
    enteric_co2eq[order(herd_id), value]
  )
  expect_true(all(results$results_emissions[variable_name == "ch4_manure_other", value_total_allocated_co2eq] > 0))
})

test_that("sheep herds can carry MN cohorts", {
  data <- subset_gleam_herds(d_gleam_mixed, 3)
  add_mn <- function(table) {
    mn <- data.table::rbindlist(lapply(1:2, function(phase) {
      data.table::copy(table[cohort_short == "MS"])[, `:=`(
        cohort_short = "MN", nondemo_productive_phase_id = phase
      )]
    }))
    rbind(table, mn, fill = TRUE)
  }
  data$cohort_no_structure <- add_mn(data$cohort_no_structure)
  data$cohort_no_structure[cohort_short == "MN", `:=`(
    cohort_duration_days = ifelse(nondemo_productive_phase_id == 1, 90, 60),
    offtake_rate = NA, death_rate = 0.03
  )]
  data$feed_rations <- add_mn(data$feed_rations)
  data$mms_fraction <- add_mn(data$mms_fraction)
  data$herd[, `:=`(
    prop_nondemo_mal_juv = 0.6,
    rest_between_nondemo_cycles_duration = 14
  )]
  expect_no_warning(
    result <- suppressMessages(run_gleam_no_structure(data,
      run_demographic = TRUE, run_nondemographic = TRUE
    ))
  )
  mn <- result$cohort_level_results[cohort_short == "MN"]
  expect_equal(nrow(mn), 2L)
  expect_true(all(mn$offtake_rate == 1))
  expect_true(all(is.finite(mn$metabolic_energy_req_maintenance)))
})

test_that("unchecked cattle runs handle an omitted is_egg_producing column", {
  cattle_herds <- d_gleam_mixed$herd[species_short == "CTL", herd_id]
  data <- subset_gleam_herds(d_gleam_mixed, cattle_herds)
  data$cohort_no_structure[, is_egg_producing := NULL]

  expected <- suppressMessages(run_gleam_no_structure(data))
  expect_warning(
    result <- suppressMessages(run_gleam_no_structure(data, validate_inputs = FALSE)),
    "Input validation has been turned off"
  )
  expect_equal(result, expected, ignore_attr = TRUE)
})

test_that("unchecked runs skip egg input validation", {
  data <- d_gleam_chk_industrial
  data$herd <- data.table::copy(data$herd)
  data$herd[herd_id == 14, egg_human_consumption_yield := -1]

  expect_error(
    suppressMessages(run_gleam_no_structure(data)),
    "(?s)egg_human_consumption_yield.*out of range.*herd=14", perl = TRUE
  )
  expect_warning(
    result <- suppressMessages(run_gleam_no_structure(data, validate_inputs = FALSE)),
    "Input validation has been turned off"
  )
  expect_equal(nrow(result$cohort_level_results), nrow(data$cohort_no_structure))
})

test_that("names is_egg_producing when it is missing for CHK herds", {
  cohort <- d_gleam_mixed_chickens$cohort_no_structure[, !"is_egg_producing"]
  expect_error(
    suppressMessages(run_gleam_no_structure(d_gleam_mixed_chickens,
      cohort_level_data = cohort
    )),
    "Missing required columns.*is_egg_producing"
  )
})

test_that("a one-phase cycle passes its resolved duration to downstream modules", {
  data <- subset_gleam_herds(d_gleam_mixed, 1)
  drop_phase2 <- function(table) {
    table[!(cohort_short == "MN" & nondemo_productive_phase_id %in% 2)]
  }
  data$cohort_no_structure <- drop_phase2(data$cohort_no_structure)
  data$feed_rations <- drop_phase2(data$feed_rations)
  data$mms_fraction <- drop_phase2(data$mms_fraction)
  data$cohort_no_structure[cohort_short == "MN", cohort_duration_days := 10]
  data$herd[, `:=`(
    phase1_nondemo_mal_duration_days = 180, phase2_nondemo_mal_duration_days = 0
  )]
  expect_warning(
    result <- suppressMessages(run_gleam_no_structure(data,
      run_demographic = TRUE, run_nondemographic = TRUE
    )),
    "herd=1, cohort=MN, non_demographic_phase=1"
  )
  mn <- result$cohort_level_results[cohort_short == "MN"]
  expect_equal(nrow(mn), 1L)
  expect_equal(mn$nondemo_productive_phase_id, 1)
  expect_equal(mn$cohort_duration_days, 180)
})

test_that("run_gleam requires cohort timing for supplied herd structures", {
  data <- subset_gleam_herds(d_gleam_mixed, 1)
  baseline <- suppressMessages(run_gleam_with_structure(data))
  data$herd[, `:=`(
    phase1_nondemo_mal_duration_days = 120, phase2_nondemo_mal_duration_days = 60
  )]
  result <- suppressMessages(run_gleam_with_structure(data))
  expect_equal(result$cohort_level_results, baseline$cohort_level_results)
  data$cohort_structure[cohort_short == "MN", cohort_duration_days := NA_real_]
  expect_error(
    suppressMessages(run_gleam_with_structure(data)),
    "cohort_duration_days.*missing values"
  )
})

# Preserve structural/calculated fields while removing unused matrix inputs.
matrix_inputs_for_cohort <- function(data, context, table_filter, module = NULL) {
  required <- unique(get_required_parameter_rules(context, module, table_filter, TRUE)$variable)
  external <- parameter_rules[requirement %in% c("R", "O") & input_table == table_filter, variable]
  structural <- c("herd_id", "species_short", "cohort_short", "feed_id", "feed_name", "manure_management_system")
  # Current pig/camel equations use these fractions despite their matrix rows.
  code_required <- c("low_activity_fraction", "high_activity_fraction")
  remove <- setdiff(external, c(required, structural, code_required))
  data[, setdiff(names(data), remove), with = FALSE]
}

test_that("the pipeline supports each species/cohort with only applicable external inputs", {
  for (hid in c(1, 3, 5, 7, 9, 11)) for (cohort in gleam_cohorts_demographic) {
    context <- d_gleam$cohort_structure[herd_id == hid & cohort_short == cohort]
    feed <- d_gleam$feed_rations[herd_id == hid & cohort_short == cohort]
    args <- list(
      cohort_level_data = context,
      herd_level_data = d_gleam$herd[herd_id == hid],
      feed_rations = feed,
      feed_params = d_gleam$feed_params[feed_id %in% feed$feed_id],
      feed_emissions = d_gleam$feed_emissions[feed_id %in% feed$feed_id],
      manure_management_system_fraction = d_gleam$mms_fraction[herd_id == hid & cohort_short == cohort],
      manure_management_system_factors = d_gleam$mms_factors[herd_id == hid]
    )
    for (nm in names(args)) args[[nm]] <- matrix_inputs_for_cohort(args[[nm]], context, nm)
    before <- lapply(args, data.table::copy)
    result <- do.call(run_gleam, c(args, list(has_herd_structure = TRUE, show_indicator = FALSE)))
    actual <- result$cohort_level_results
    expected <- res_with_structure$cohort_level_results[herd_id == hid & cohort_short == cohort]
    compare <- c("live_weight_cohort_average", "daily_weight_gain", "metabolic_energy_req_total",
                 "ration_intake", "nitrogen_retention", "ch4_enteric", "milk_production_fpcm_cohort")
    expect_equal(actual[, ..compare], expected[, ..compare], ignore_attr = TRUE,
                 info = paste(context$species_short, cohort))
    # Pipeline/modules must not add unused input columns to callers' tables.
    expect_equal(lapply(args, names), lapply(before, names))
  }
})

test_that("standalone modules accept separate cohorts and omit unrelated external inputs", {
  modules <- list(
    weights = run_weights_module, metabolic_energy = run_metabolic_energy_req_module,
    nitrogen = run_nitrogen_balance_module, production = run_production_module,
    allocation = run_allocation_module, manure = run_emissions_manure_module,
    enteric = run_emissions_enteric_module, aggregation = run_aggregation_module,
    ration_quality = run_ration_quality_module, feed_emissions = run_emissions_ration_module
  )
  for (i in seq_along(gleam_cohorts_demographic)) {
    hid <- c(1, 3, 5, 7, 9, 11)[i]
    cohort <- gleam_cohorts_demographic[i]
    context <- res_with_structure$cohort_level_results[herd_id == hid & cohort_short == cohort]
    feed <- d_gleam$feed_rations[herd_id == hid & cohort_short == cohort]
    for (module in names(modules)) {
      args <- list(
        cohort_level_data = context, herd_level_data = d_gleam$herd[herd_id == hid],
        feed_rations = feed, feed_params = d_gleam$feed_params[feed_id %in% feed$feed_id],
        feed_emissions = d_gleam$feed_emissions[feed_id %in% feed$feed_id],
        manure_management_system_fraction = d_gleam$mms_fraction[herd_id == hid & cohort_short == cohort],
        manure_management_system_factors = d_gleam$mms_factors[herd_id == hid],
        allocation_herd_long = res_with_structure$allocation_long[herd_id == hid]
      )
      for (nm in names(args)) args[[nm]] <- matrix_inputs_for_cohort(args[[nm]], context, nm, module)
      names(args)[names(args) == "feed_rations"] <- "rations_share"
      args <- args[intersect(names(args), names(formals(modules[[module]])))]
      expect_no_error(do.call(modules[[module]], c(args, list(show_indicator = FALSE))))
    }
  }
})

test_that("pipeline catches missing applicable inputs before calculation", {
  bad <- data.table::copy(d_gleam$herd)
  bad[herd_id == 1, milk_yield_day := NA_real_]
  expect_error(run_gleam_with_structure(d_gleam, herd_level_data = bad),
               "(?s)milk_yield_day.*missing values.*herd=1", perl = TRUE)
  demographic_only <- subset_gleam_herds(d_gleam, 2)
  expect_error(run_gleam_no_structure(demographic_only,
    cohort_level_data = demographic_only$cohort_no_structure[cohort_short == "FA"]), "exactly 6 rows")
})

test_that("both pipeline modes use comparison operators from the shared matrix", {
  ranges <- data.table::copy(parameter_rules)
  ranges[nzchar(comparison_operator) & cohort_short == "FJ" &
           validation_function == "calc_cohort_weights;run_weights_module", comparison_operator := ">"]
  testthat::local_mocked_bindings(parameter_rules = ranges, .package = "gleam")
  for (mode in c(FALSE, TRUE)) {
    expect_error(run_gleam_default(d_gleam, has_herd_structure = mode),
                 "live_weight_at_birth.*must be greater than.*live_weight_at_weaning")
  }
})


test_that("both pipeline modes enforce milk consistency and allow coherent zero milk inputs", {
  small <- lapply(d_gleam, function(data) {
    if ("herd_id" %in% names(data)) data[herd_id == 1L] else data.table::copy(data)
  })
  for (mode in c(FALSE, TRUE)) {
    for (variable in c("milk_yield_day", "milk_fat_fraction", "milk_protein_fraction")) {
      invalid <- data.table::copy(small$herd)
      data.table::set(invalid, j = variable, value = 0)
      expect_error(run_gleam_default(small, has_herd_structure = mode, herd_level_data = invalid),
                   paste0("(?s)", variable, ".*greater than 0.*herd 1"), perl = TRUE)
    }
    expect_warning(
      run_gleam_default(small, has_herd_structure = mode, herd_level_data = invalid,
                        validate_inputs = FALSE),
      "Input validation has been turned off"
    )
    zero_milk <- data.table::copy(small$herd)
    zero_milk[, `:=`(lactating_females_fraction = 0, milk_yield_day = 0,
                     milk_fat_fraction = 0, milk_protein_fraction = 0)]
    result <- run_gleam_default(small, has_herd_structure = mode, herd_level_data = zero_milk)
    expect_equal(result$cohort_level_results[cohort_short == "FA", milk_production_mass_cohort], 0)
  }
})
