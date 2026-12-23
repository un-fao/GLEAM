# Fixtures for direct emissions with supplied or calculated ration quality.
d_direct <- local({
  path <- system.file("extdata/run_gleam_examples", package = "gleam")
  module_path <- system.file("extdata/run_modules_examples", package = "gleam")
  read_input <- function(name) data.table::fread(file.path(path, name))
  read_direct_input <- function(name) data.table::fread(file.path(module_path, name))
  herd <- read_direct_input("emissions_direct_input_hrd_data.csv")
  ids <- herd$herd_id
  list(
    cohort_no_structure = read_direct_input("emissions_direct_input_chrt_no_structure_data.csv"),
    cohort_structure = read_direct_input("emissions_direct_input_chrt_structure_data.csv"),
    herd = herd,
    feed_rations = read_input("feed_rations_share_chrt.csv")[herd_id %in% ids],
    feed_params = read_input("feed_quality.csv"),
    feed_emissions = read_input("feed_emission_factors.csv"),
    mms_fraction = read_input("manure_management_system_fraction.csv")[herd_id %in% ids],
    mms_factors = read_input("manure_management_system_factors.csv")[herd_id %in% ids]
  )
})

direct_quality <- run_ration_quality_module(
  d_direct$feed_rations, d_direct$feed_params, show_indicator = FALSE
)[is.na(nondemo_productive_phase_id)]
direct_quality[, nondemo_productive_phase_id := NULL]
data.table::setkeyv(direct_quality, c("herd_id", "species_short", "cohort_short"))
direct_quality_cols <- setdiff(
  names(direct_quality), c("herd_id", "species_short", "cohort_short")
)

production_only_cols <- c(
  "milk_protein_fraction_standard", "milk_fat_fraction_standard",
  "milk_lactose_fraction_standard", "carcass_dressing_fraction",
  "bone_free_meat_fraction", "meat_protein_fraction"
)

direct_inputs <- function(has_herd_structure = TRUE, primary = FALSE) {
  cohort <- if (has_herd_structure) {
    d_direct$cohort_structure
  } else {
    d_direct$cohort_no_structure
  }
  if (primary) {
    cohort <- merge(
      cohort, direct_quality, by = c("herd_id", "species_short", "cohort_short")
    )
  }
  args <- list(
    has_herd_structure = has_herd_structure,
    run_nondemographic = FALSE,
    emissions_scope = "direct",
    cohort_level_data = cohort,
    herd_level_data = d_direct$herd,
    manure_management_system_fraction = d_direct$mms_fraction,
    manure_management_system_factors = d_direct$mms_factors,
    show_indicator = FALSE
  )
  if (!primary) {
    args$feed_rations <- d_direct$feed_rations
    args$feed_params <- d_direct$feed_params
  }
  data.table::copy(args)
}

test_that("run_gleam validates the scope and requires feed inputs by default", {
  expect_identical(formals(run_gleam)$emissions_scope, "all")
  args <- direct_inputs()
  args$emissions_scope <- NULL
  expect_error(do.call(run_gleam, args), "feed_emissions")
  args$emissions_scope <- "invalid"
  expect_error(do.call(run_gleam, args), "all.*direct")
  args <- direct_inputs(primary = TRUE)
  args$emissions_scope <- "all"
  expect_error(do.call(run_gleam, args), "feed_rations")
})

test_that("the direct scope skips feed emissions even when factors are supplied", {
  testthat::local_mocked_bindings(
    run_emissions_ration_module = function(...) stop("Feed emissions must be skipped"),
    .package = "gleam"
  )
  args <- direct_inputs()
  expected <- do.call(run_gleam, args)
  args$feed_emissions <- d_direct$feed_emissions
  expect_equal(do.call(run_gleam, args), expected)
})

test_that("demographic rations can omit the phase column in both emission scopes", {
  for (scope in c("all", "direct")) {
    args <- direct_inputs()
    args$emissions_scope <- scope
    if (scope == "all") args$feed_emissions <- d_direct$feed_emissions
    args <- lapply(args, function(x) if ("herd_id" %in% names(x)) x[herd_id == 1L] else x)
    args$feed_rations <- args$feed_rations[is.na(nondemo_productive_phase_id)]
    expected <- do.call(run_gleam, args)
    args$feed_rations[, nondemo_productive_phase_id := NULL]
    expect_equal(do.call(run_gleam, args), expected)
    expect_false("nondemo_productive_phase_id" %in% names(args$feed_rations))
  }
})

test_that("the all scope can stop after calculating all emission factors", {
  args <- direct_inputs()
  args$feed_emissions <- d_direct$feed_emissions
  args$emissions_scope <- "all"
  args$emission_factors_only <- TRUE
  args$herd_level_data[, (production_only_cols) := NULL]
  result <- do.call(run_gleam, args)
  cols <- names(result$cohort_level_results)
  expect_true(all(c("ch4_enteric", "ch4_manure_other", "co2_ration_fertilizer") %in% cols))
  expect_false(any(grepl("_production_|_allocation_", cols)))
  expect_null(result$allocation_long)
  expect_null(result$aggregation_results)
})

test_that("factors require the milk inputs used for energy and nitrogen in both scopes", {
  for (scope in c("all", "direct")) {
    args <- direct_inputs(primary = scope == "direct")
    args$emissions_scope <- scope
    if (scope == "all") args$feed_emissions <- d_direct$feed_emissions
    args$emission_factors_only <- TRUE
    args$herd_level_data[, (production_only_cols) := NULL]
    for (field in c("milk_yield_day", "milk_fat_fraction", "milk_protein_fraction")) {
      missing <- data.table::copy(args)
      missing$herd_level_data[, (field) := NULL]
      expect_error(do.call(run_gleam, missing), paste0("(?s)", field, ".*herd=1"), perl = TRUE)
    }

    # Sheep, goats and camels use fixed lactation energy coefficients.
    subset_args <- lapply(args, function(x) {
      if ("herd_id" %in% names(x)) x[herd_id %in% c(3L, 5L, 11L)] else x
    })
    expected <- do.call(run_gleam, subset_args)
    subset_args$herd_level_data[, milk_fat_fraction := NULL]
    actual <- do.call(run_gleam, subset_args)
    expect_equal(actual$cohort_level_results, expected$cohort_level_results)
    subset_args$emission_factors_only <- FALSE
    subset_args$herd_level_data <- d_direct$herd[herd_id %in% c(3L, 5L, 11L), !"milk_fat_fraction"]
    expect_error(do.call(run_gleam, subset_args), "milk_fat_fraction")
  }
})

test_that("run_gleam accepts both nutritional input modes for direct emissions", {
  for (has_structure in c(TRUE, FALSE)) {
    for (primary in c(TRUE, FALSE)) {
      for (factors_only in c(TRUE, FALSE)) {
        args <- direct_inputs(has_structure, primary = primary)
        args[c("show_indicator", "run_nondemographic")] <- NULL
        args$emission_factors_only <- factors_only
        expect_invisible(do.call(validate_run_gleam_inputs, args))
      }
    }
  }
})

test_that("run_gleam checks direct emissions inputs in both nutritional modes", {
  invalid_inputs <- list(
    has_herd_structure = NA,
    simulation_duration = 0,
    global_warming_potential_set = "unknown",
    cohort_level_data = NULL,
    herd_level_data = NULL,
    manure_management_system_fraction = NULL,
    manure_management_system_factors = NULL
  )
  for (primary in c(TRUE, FALSE)) {
    for (field in names(invalid_inputs)) {
      args <- direct_inputs(primary = primary)
      args[c("show_indicator", "run_nondemographic")] <- NULL
      args[field] <- invalid_inputs[field]
      expect_error(do.call(validate_run_gleam_inputs, args), field)
    }
  }
})

test_that("primary nutrition matches feed-derived results with either herd path", {
  # The example herds trigger the same convergence warnings in both nutrition modes.
  run_example <- function(args) {
    warnings <- capture_warnings(result <- do.call(run_gleam, args))
    if (args$has_herd_structure) {
      expect_length(warnings, 0L)
    } else {
      expect_length(warnings, 2L)
      expect_match(warnings[1], "Herd 3: .*male cohort shares may continue to change")
      expect_match(warnings[2], "Herd 9: .*did not stabilise after 100 simulated years")
    }
    result
  }

  for (has_structure in c(TRUE, FALSE)) {
    feed_result <- run_example(direct_inputs(has_structure))
    primary_args <- direct_inputs(has_structure, primary = TRUE)
    primary_result <- run_example(primary_args)

    # Normalize keys and column order because the primary values enter earlier.
    data.table::setkeyv(
      primary_result$cohort_level_results, c("herd_id", "species_short", "cohort_short")
    )
    data.table::setkeyv(
      feed_result$cohort_level_results, c("herd_id", "species_short", "cohort_short")
    )
    data.table::setcolorder(
      primary_result$cohort_level_results, names(feed_result$cohort_level_results)
    )
    expect_equal(primary_result, feed_result)
    expect_equal(
      primary_result$cohort_level_results[, ..direct_quality_cols],
      direct_quality[, ..direct_quality_cols]
    )
    expect_false(any(grepl("_ration_", names(feed_result$cohort_level_results))))
    emissions <- feed_result$aggregation_results$results_emissions
    expect_gt(nrow(emissions), 0)
    expect_true(all(grepl("^(ch4|n2o)_(enteric|manure)", emissions$variable_name)))
    expect_setequal(feed_result$allocation_long$variable_name, emissions$variable_name)
    expect_true(all(is.finite(emissions$value_total_allocated_co2eq)))

    for (primary in c(FALSE, TRUE)) {
      factors <- local({
        # Fail if any skipped module is invoked, even if its output is discarded.
        testthat::local_mocked_bindings(
          run_production_module = function(...) stop("Production must be skipped"),
          run_allocation_module = function(...) stop("Allocation must be skipped"),
          run_aggregation_module = function(...) stop("Aggregation must be skipped"),
          .package = "gleam"
        )
        args <- direct_inputs(has_structure, primary = primary)
        args$emission_factors_only <- TRUE
        args$herd_level_data[, (production_only_cols) := NULL]
        run_example(args)
      })
      expect_named(factors, names(feed_result))
      expect_null(factors$allocation_long)
      expect_null(factors$aggregation_results)
      factor_cols <- names(factors$cohort_level_results)
      expect_false(any(grepl("_production_|_allocation_", factor_cols)))
      data.table::setkeyv(
        factors$cohort_level_results, c("herd_id", "species_short", "cohort_short")
      )
      expect_equal(
        factors$cohort_level_results,
        feed_result$cohort_level_results[, factor_cols, with = FALSE]
      )
    }
  }
})

test_that("emission_factors_only requires a single non-missing logical value", {
  for (bad_value in list(NULL, NA, 1, "TRUE", logical(), c(TRUE, FALSE))) {
    args <- direct_inputs()
    args["emission_factors_only"] <- list(bad_value)
    for (scope in c("all", "direct")) {
      args$emissions_scope <- scope
      expect_error(
        do.call(run_gleam, args),
        "emission_factors_only.*single logical value"
      )
    }
  }
})

test_that("direct emissions match the same sources in the full pipeline", {
  args <- direct_inputs()
  direct <- do.call(run_gleam, args)
  args$emissions_scope <- NULL
  args$feed_emissions <- d_direct$feed_emissions
  args$run_demographic <- TRUE
  full <- do.call(run_gleam, args)

  expect_true(any(grepl("_ration_", full$allocation_long$variable_name)))
  expect_equal(
    direct$allocation_long,
    full$allocation_long[!grepl("_ration_", variable_name)]
  )
  full_emissions <- full$aggregation_results$results_emissions
  expect_equal(
    direct$aggregation_results$results_emissions,
    full_emissions[grepl("^(ch4|n2o)_(enteric|manure)", variable_name)]
  )
})

test_that("user-supplied nitrogen changes nitrogen intake and manure emissions", {
  args <- direct_inputs(primary = TRUE)
  baseline <- do.call(run_gleam, args)
  args$cohort_level_data[, ration_nitrogen := ration_nitrogen * 1.1]
  changed <- do.call(run_gleam, args)
  before <- baseline$cohort_level_results
  after <- changed$cohort_level_results

  expect_equal(after$ration_nitrogen, before$ration_nitrogen * 1.1)
  expect_equal(after$nitrogen_intake, before$nitrogen_intake * 1.1)
  expect_equal(after$ch4_enteric, before$ch4_enteric)
  expect_true(any(after$n2o_manure_other_direct > before$n2o_manure_other_direct))
})

test_that("omitted feed tables require every primary nutritional quality column", {
  args <- direct_inputs()
  args$feed_rations <- NULL
  args$feed_params <- NULL
  expect_error(do.call(run_gleam, args), "primary nutritional quality")

  for (col in direct_quality_cols) {
    args <- direct_inputs(primary = TRUE)
    args$cohort_level_data[, (col) := NULL]
    expect_error(do.call(run_gleam, args), col)
  }
})

test_that("feed tables must be supplied together, including with primary quality", {
  for (primary in c(TRUE, FALSE)) {
    for (field in c("feed_rations", "feed_params")) {
      args <- direct_inputs(primary = primary)
      args$feed_rations <- d_direct$feed_rations
      args$feed_params <- d_direct$feed_params
      args[[field]] <- NULL
      expect_error(do.call(run_gleam, args), "together, or omit both")
    }
  }
})

test_that("primary quality cannot be combined with feed-derived quality", {
  args <- direct_inputs(primary = TRUE)
  args$feed_rations <- d_direct$feed_rations
  args$feed_params <- d_direct$feed_params
  expect_error(do.call(run_gleam, args), "Do not provide.*ration_gross_energy")
})

test_that("primary quality uses the model's numeric and range validation", {
  for (col in direct_quality_cols) {
    for (bad_value in list(NA_real_, "unknown", -1, Inf)) {
      args <- direct_inputs(primary = TRUE)
      row <- with(args$cohort_level_data, herd_id == 9 & cohort_short == "FA")
      args$cohort_level_data[[col]][row] <- bad_value
      expect_error(do.call(run_gleam, args), paste0("(?s)", col, ".*\\[herd=9\\]"), perl = TRUE)
    }
  }
})

test_that("a text ration column still fails when every value looks numeric", {
  args <- direct_inputs(primary = TRUE)
  args$cohort_level_data[, ration_nitrogen := as.character(ration_nitrogen)]
  expect_error(do.call(run_gleam, args), "ration_nitrogen.*must be numeric")
})

test_that("supplied metabolizable energy cannot exceed gross energy for the same cohort", {
  for (has_structure in c(TRUE, FALSE)) {
    args <- direct_inputs(has_structure, primary = TRUE)
    args[c("show_indicator", "run_nondemographic")] <- NULL
    args$cohort_level_data[herd_id == 9 & cohort_short == "FA",
                           ration_metabolizable_energy := ration_gross_energy]
    expect_invisible(do.call(validate_run_gleam_inputs, args))
    args$cohort_level_data[herd_id == 9 & cohort_short == "FA", ration_metabolizable_energy := 30]
    for (factors in c(FALSE, TRUE)) {
      args$emission_factors_only <- factors
      expect_error(
        do.call(validate_run_gleam_inputs, args),
        "(?s)ration_metabolizable_energy.*less than or equal to.*ration_gross_energy.*herd 9.*PGS/FA",
        perl = TRUE
      )
    }
  }
})

test_that("supplied ration quality errors identify the affected herd", {
  args <- direct_inputs(primary = TRUE)
  for (id in c(1L, 9L, 11L)) {
    bad <- data.table::copy(args)
    bad$cohort_level_data[herd_id == id & cohort_short == "FA", ration_digestibility_fraction := 0]
    expect_error(
      do.call(run_gleam, bad),
      paste0("ration_digestibility_fraction.*herd=", id, ".*out of range")
    )
  }
  args$cohort_level_data[herd_id == 9 & cohort_short == "FA", ration_nitrogen := -1]
  expect_error(do.call(run_gleam, args), "ration_nitrogen.*herd=9.*out of range")
})

test_that("primary mode retains other pipeline input checks", {
  args <- direct_inputs(primary = TRUE)
  args$cohort_level_data[, daily_weight_gain := 0.5]
  expect_error(do.call(run_gleam, args), "Do not provide.*daily_weight_gain")

  args <- direct_inputs(primary = TRUE)
  args$herd_level_data[, herd_id := paste0(herd_id, "_bad")]
  expect_error(do.call(run_gleam, args), "same.*herd_id")

  args <- direct_inputs(primary = TRUE)
  args$manure_management_system_factors <- NULL
  expect_error(do.call(run_gleam, args), "manure_management_system_factors")
})

test_that("direct emissions require all six demographic cohorts only for herd simulation", {
  for (has_structure in c(FALSE, TRUE)) {
    for (primary in c(FALSE, TRUE)) {
      for (factors_only in c(FALSE, TRUE)) {
        args <- direct_inputs(has_herd_structure = has_structure, primary = primary)
        args$cohort_level_data <- args$cohort_level_data[cohort_short == "FA"]
        args$emission_factors_only <- factors_only
        if (has_structure) {
          result <- do.call(run_gleam, args)$cohort_level_results
          expect_setequal(result$herd_id, args$herd_level_data$herd_id)
          expect_true(all(result$cohort_short == "FA"))
          expect_true(all(is.finite(result$ch4_enteric)))
        } else {
          expect_error(do.call(run_gleam, args), "exactly 6 rows")
        }
      }
    }
  }
})

test_that("direct emissions require a matching cohort for diverted juveniles", {
  for (cohort in c("FN", "MN")) {
    args <- direct_inputs(has_herd_structure = FALSE)
    args$run_nondemographic <- TRUE
    column <- if (cohort == "FN") "prop_nondemo_fem_juv" else "prop_nondemo_mal_juv"
    args$herd_level_data[[column]][1L] <- 0.5
    expect_error(do.call(run_gleam, args), paste0("Missing .*", cohort, ".* rows"))
  }
})

test_that("non-demographic phases produce the same direct emissions in both scopes", {
  path <- system.file("extdata/run_gleam_examples", package = "gleam")
  read_input <- function(name) data.table::fread(file.path(path, name))
  keys <- c("herd_id", "species_short", "cohort_short", "nondemo_productive_phase_id")
  workflows <- list(
    list(cohort = "master_chrt_lvl_no_structure_mixed_data.csv",
         herd = "master_hrd_lvl_mixed_data.csv", ids = 1L, suffix = "",
         supplied = FALSE, demographic = TRUE, nondemographic = TRUE),
    list(cohort = "master_chrt_lvl_no_structure_nondemo_data.csv",
         herd = "master_hrd_lvl_nondemo_data.csv", ids = 14:15, suffix = "_nondemo",
         supplied = FALSE, demographic = FALSE, nondemographic = TRUE),
    list(cohort = "master_chrt_lvl_structure_data.csv",
         herd = "master_hrd_lvl_structure_data.csv", ids = 1L, suffix = "",
         supplied = TRUE, demographic = FALSE, nondemographic = FALSE)
  )

  for (workflow in workflows) {
    ids <- workflow$ids
    args <- list(
      has_herd_structure = workflow$supplied,
      run_demographic = workflow$demographic,
      run_nondemographic = workflow$nondemographic,
      cohort_level_data = read_input(workflow$cohort)[herd_id %in% ids],
      herd_level_data = read_input(workflow$herd)[herd_id %in% ids],
      feed_rations = read_input(paste0("feed_rations_share_chrt", workflow$suffix, ".csv"))[
        herd_id %in% ids
      ],
      feed_params = d_direct$feed_params,
      manure_management_system_fraction = read_input(paste0(
        "manure_management_system_fraction", workflow$suffix, ".csv"
      ))[herd_id %in% ids],
      manure_management_system_factors = read_input(paste0(
        "manure_management_system_factors", workflow$suffix, ".csv"
      ))[herd_id %in% ids],
      show_indicator = FALSE
    )
    direct_args <- args
    if (workflow$demographic) {
      direct_args[c("run_demographic", "run_nondemographic")] <- NULL
    }
    direct_args$emissions_scope <- "direct"
    direct <- do.call(run_gleam, direct_args)
    full <- do.call(run_gleam, c(args, list(feed_emissions = d_direct$feed_emissions)))

    phase_rows <- direct$cohort_level_results[cohort_short %in% c("FN", "MN")]
    expect_setequal(phase_rows$nondemo_productive_phase_id, 1:2)
    expect_equal(nrow(phase_rows), sum(args$cohort_level_data$cohort_short %in% c("FN", "MN")))
    expect_equal(
      direct$allocation_long,
      full$allocation_long[!grepl("_ration_", variable_name)]
    )
    full_emissions <- full$aggregation_results$results_emissions
    expect_equal(
      direct$aggregation_results$results_emissions,
      full_emissions[grepl("^(ch4|n2o)_(enteric|manure)", variable_name)]
    )

    if (workflow$suffix == "_nondemo") {
      no_phase <- direct_args
      no_phase$feed_rations <- args$feed_rations[, !"nondemo_productive_phase_id"]
      for (scope in c("direct", "all")) {
        no_phase$emissions_scope <- scope
        if (scope == "all") no_phase$feed_emissions <- d_direct$feed_emissions
        expect_error(do.call(run_gleam, no_phase), "feed_rations.*nondemo_productive_phase_id.*herd=14")
      }

      missing_rations <- direct_args
      missing_rations$feed_rations <- args$feed_rations[
        !(herd_id == 14L & cohort_short == "FN" & nondemo_productive_phase_id == 2L)
      ]
      expect_error(do.call(run_gleam, missing_rations), "herd=14, cohort=FN, non_demographic_phase=2, species_short=CHK", fixed = TRUE)

      quality <- run_ration_quality_module(args$feed_rations, args$feed_params, show_indicator = FALSE)
      args$cohort_level_data <- merge(args$cohort_level_data, quality, by = keys)
      args$feed_rations <- args$feed_params <- NULL
      args$emissions_scope <- "direct"
      args$emission_factors_only <- TRUE
      bad <- data.table::copy(args)
      bad$cohort_level_data[herd_id == 14L & nondemo_productive_phase_id == 2L,
                            ration_digestibility_fraction := 0]
      expect_error(do.call(run_gleam, bad), "ration_digestibility_fraction.*herd=14.*out of range")
      factors <- do.call(run_gleam, args)
      expect_null(factors$aggregation_results)
      factor_cols <- c(keys, "ch4_enteric", "ch4_manure_other", "n2o_manure_other_total")
      data.table::setkeyv(factors$cohort_level_results, keys)
      data.table::setkeyv(direct$cohort_level_results, keys)
      expect_equal(
        factors$cohort_level_results[, factor_cols, with = FALSE],
        direct$cohort_level_results[, factor_cols, with = FALSE]
      )
    }
  }
})
