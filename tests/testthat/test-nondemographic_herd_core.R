test_that("phase-duration assignment uses herd values and row-specific cohort fallbacks", {
  durations <- assign_nondemographic_phase_durations(
    cohort_short = c("FN", "FN", "MN", "MN", "FA"),
    nondemo_productive_phase_id = c(1, 2, 1, 2, NA_real_),
    cohort_duration_days = c(15, 35, 16, 24, 90),
    phase1_nondemo_fem_duration_days = 30.5,
    phase1_nondemo_mal_duration_days = 0,
    phase2_nondemo_mal_duration_days = 60
  )

  expect_equal(durations, c(30.5, 35, 0, 60, 90))
})

test_that("annual stock uses cycle starts calculated by the model", {
  geometry <- calc_nondemo_cycle_geometry(400, 50, 0)
  full <- calc_nondemo_phase(100, 400, 0, 400)
  annual <- calc_nondemo_avg_stock_phase_horizon(
    full, geometry$total_nondemo_cycle_starts_to_distribute
  )
  expect_equal(annual$cohort_stock_size_unscaled, 100 * 400 / 365)
  expect_equal(
    calc_nondemo_avg_stock_phase_horizon(full, 0)$cohort_stock_size_unscaled,
    0
  )
  expect_error(calc_nondemo_avg_stock_phase_horizon(
    full, total_nondemo_cycle_starts_to_distribute = -1
  ), "total_nondemo_cycle_starts_to_distribute")
})

test_that("annual non-demographic stock and offtake retain phases across year boundaries", {
  cohort <- data.table::data.table(
    herd_id = 1L, cohort_short = "FN", nondemo_productive_phase_id = c(1, 2),
    cohort_duration_days = c(30, 50), death_rate = 0
  )
  herd <- data.table::data.table(
    herd_id = 1L, cohort_stock_fem_annual_nondemo = 100,
    cohort_stock_mal_annual_nondemo = 0, rest_between_nondemo_cycles_duration = 0
  )
  for (duration in c(30, 364, 365, 400)) {
    cohort[nondemo_productive_phase_id == 1, cohort_duration_days := duration]
    result <- suppressMessages(run_nondemographic_herd_module(
      cohort, herd, simulation_duration = 182.5
    ))$cohort_level_results
    expect_equal(result$nondemo_productive_phase_id, c(1, 2))
    expect_equal(result$cohort_stock_size_unscaled, 100 * c(duration, 50) / 365)
    expect_equal(result$offtake_heads_unscaled, c(0, 100))
    expect_equal(result$offtake_heads_assessment_unscaled, c(0, 50))
  }

  cohort[, death_rate := c(0.2, 0.25)]
  result <- suppressMessages(run_nondemographic_herd_module(cohort, herd))$cohort_level_results
  expect_equal(result$cohort_stock_size_unscaled, c(90 * 400, 70 * 50) / 365)
  expect_equal(result$offtake_heads_unscaled, c(0, 60))

  without_phase2 <- run_nondemographic_herd_module(
    cohort[nondemo_productive_phase_id == 1], herd, show_indicator = FALSE
  )$cohort_level_results
  expect_equal(without_phase2$nondemo_productive_phase_id, 1)
  expect_equal(without_phase2$offtake_heads_unscaled, 80)
})

test_that("non-demographic annual entrant counts accept zero and reject negatives", {
  cohort_level_data <- data.table::data.table(
    herd_id = c(1L, 1L, 1L, 1L),
    cohort_short = c("FN", "FN", "MN", "MN"),
    nondemo_productive_phase_id = c(1, 2, 1, 2),
    cohort_duration_days = c(30, 50, 30, 50),
    death_rate = c(0.1, 0.1, 0.1, 0.1)
  )

  herd_level_data <- data.table::data.table(
    herd_id = 1L,
    cohort_stock_fem_annual_nondemo = 100,
    cohort_stock_mal_annual_nondemo = 120,
    rest_between_nondemo_cycles_duration = 20
  )

  expect_no_warning(
    validate_run_nondemographic_herd_module_inputs(
      cohort_level_data,
      herd_level_data
    )
  )

  for (parameter in c("cohort_stock_fem_annual_nondemo", "cohort_stock_mal_annual_nondemo",
                      "rest_between_nondemo_cycles_duration")) {
    herd_level_data[, (parameter) := 0]
    expect_no_error(validate_run_nondemographic_herd_module_inputs(cohort_level_data, herd_level_data))
    herd_level_data[, (parameter) := -1]
    expect_error(
      run_nondemographic_herd_module(cohort_level_data, herd_level_data, show_indicator = FALSE),
      paste0(parameter, ".*herd=1.*out of range")
    )
    herd_level_data[, (parameter) := 100]
  }
})

test_that("herd simulation and weights use the same fractional and long cohort durations", {
  cohorts <- data.table::data.table(
    herd_id = 1L, cohort_short = c("FN", "FN", "MN", "MN"),
    nondemo_productive_phase_id = c(1, 2, 1, 2),
    cohort_duration_days = c(1.5, 8001, 8002, 2), death_rate = 0.1
  )
  herds <- data.table::data.table(
    herd_id = 1L, species_short = "CTL",
    cohort_stock_fem_annual_nondemo = 100, cohort_stock_mal_annual_nondemo = 120,
    rest_between_nondemo_cycles_duration = 20,
    live_weight_female_nondemographic_start = 100, live_weight_female_nondemographic_end = 200,
    live_weight_male_nondemographic_start = 100, live_weight_male_nondemographic_end = 200
  )
  result <- run_nondemographic_herd_module(cohorts, herds, show_indicator = FALSE)
  expect_equal(result$cohort_level_results$cohort_duration_days, cohorts$cohort_duration_days)
  weights <- run_weights_module(
    result$cohort_level_results, result$herd_level_results, show_indicator = FALSE
  )
  expect_equal(weights$cohort_level_results$daily_weight_gain,
               rep(100 / c(8002.5, 8004), each = 2))
})

test_that("cohort-level productive durations must be finite and exceed one day", {
  cohort <- data.table::data.table(
    herd_id = 1L, cohort_short = c("FN", "MN"),
    nondemo_productive_phase_id = 1, cohort_duration_days = c(2, 8001),
    death_rate = 0
  )
  herd <- data.table::data.table(
    herd_id = 1L, cohort_stock_fem_annual_nondemo = 100,
    cohort_stock_mal_annual_nondemo = 100, rest_between_nondemo_cycles_duration = 0
  )
  result <- run_nondemographic_herd_module(cohort, herd, show_indicator = FALSE)
  expect_equal(result$cohort_level_results$cohort_duration_days, c(2, 8001))

  for (cohort_code in c("FN", "MN")) {
    for (duration in c(0, -1, 0.5, 1, Inf)) {
      invalid <- data.table::copy(cohort)
      invalid[cohort_short == cohort_code, cohort_duration_days := duration]
      expect_error(
        run_nondemographic_herd_module(invalid, herd, show_indicator = FALSE),
        "cohort_duration_days.*out of range"
      )
    }
  }
})

test_that("the herd module resolves herd-level timing into cohort durations", {
  cohort <- data.table::data.table(
    herd_id = 1L, cohort_short = "FN", nondemo_productive_phase_id = 1, death_rate = 0.1
  )
  herd <- data.table::data.table(
    herd_id = 1L, cohort_stock_fem_annual_nondemo = 100, cohort_stock_mal_annual_nondemo = 0,
    rest_between_nondemo_cycles_duration = 0
  )
  expect_error(
    run_nondemographic_herd_module(cohort, herd, show_indicator = FALSE),
    "Missing required columns.*cohort_duration_days"
  )
  herd[, phase1_nondemo_fem_duration_days := 30.5]
  expect_no_warning(output <- run_nondemographic_herd_module(cohort, herd, show_indicator = FALSE))
  expect_equal(output$cohort_level_results$cohort_duration_days, 30.5)

  cohort[, cohort_duration_days := 10L]
  herd[, phase1_nondemo_fem_duration_days := 10]
  expect_no_warning(run_nondemographic_herd_module(cohort, herd, show_indicator = FALSE))

  herd[, phase1_nondemo_fem_duration_days := 30.5]
  expect_warning(
    output <- run_nondemographic_herd_module(cohort, herd, show_indicator = FALSE),
    "herd=1, cohort=FN, non_demographic_phase=1.*herd-level 30.5 days, cohort-level 10 days"
  )
  expect_equal(output$cohort_level_results$cohort_duration_days, 30.5)
  expect_equal(output$herd_level_results$total_nondemo_fem_duration_days, 30.5)
  expect_identical(cohort$cohort_duration_days, 10L)

  expect_warning(
    unchecked <- run_nondemographic_herd_module(
      cohort, herd, show_indicator = FALSE, validate_inputs = FALSE
    ),
    "Input validation has been turned off"
  )
  expect_equal(unchecked$cohort_level_results$cohort_duration_days, 30.5)

  herd[, phase2_nondemo_fem_duration_days := 20]
  expect_error(
    run_nondemographic_herd_module(cohort, herd, show_indicator = FALSE),
    "herd=1, cohort=FN, non_demographic_phase=2"
  )

  herd[, phase2_nondemo_fem_duration_days := 0]
  two_rows <- rbind(cohort, data.table::copy(cohort)[, nondemo_productive_phase_id := 2])
  expect_warning(
    output <- run_nondemographic_herd_module(two_rows, herd, show_indicator = FALSE),
    "(?s)non_demographic_phase=1.*non_demographic_phase=2.*herd-level 0 days, cohort-level 10 days",
    perl = TRUE
  )
  expect_equal(output$cohort_level_results$cohort_duration_days, 30.5)
})

test_that("active herd-level phase durations must exceed one day", {
  cohorts <- data.table::data.table(
    herd_id = 1L, cohort_short = c("FN", "FN", "MN"),
    nondemo_productive_phase_id = c(1, 2, 1),
    cohort_duration_days = c(30, 20, 45), death_rate = 0
  )
  herd <- data.table::data.table(
    herd_id = 1L, cohort_stock_fem_annual_nondemo = 100, cohort_stock_mal_annual_nondemo = 100,
    rest_between_nondemo_cycles_duration = 0
  )
  for (sex in c("fem", "mal")) {
    column <- paste0("phase1_nondemo_", sex, "_duration_days")
    for (duration in c(0, 0.5, 1)) {
      invalid <- data.table::copy(herd)[, (column) := duration]
      expect_error(
        run_nondemographic_herd_module(cohorts, invalid, show_indicator = FALSE),
        "cohort_duration_days.*out of range"
      )
    }
  }
  herd[, phase2_nondemo_fem_duration_days := 1]
  expect_error(
    run_nondemographic_herd_module(cohorts, herd, show_indicator = FALSE),
    "cohort_duration_days.*out of range"
  )
})

test_that("validate_run_nondemographic_herd_module_inputs rejects invalid non-demo cohorts", {
  cohort_level_data <- data.table::data.table(
    herd_id = 1L,
    cohort_short = "FA",
    nondemo_productive_phase_id = 1,
    cohort_duration_days = 30,
    death_rate = 0.1
  )

  herd_level_data <- data.table::data.table(
    herd_id = 1L,
    cohort_stock_fem_annual_nondemo = 100,
    cohort_stock_mal_annual_nondemo = 120,
    rest_between_nondemo_cycles_duration = 20
  )

  expect_error(
    validate_run_nondemographic_herd_module_inputs(
      cohort_level_data,
      herd_level_data
    ),
    "cohort_short"
  )
})

test_that("validate_run_nondemographic_herd_module_inputs rejects missing phase 1", {
  cohort_level_data <- data.table::data.table(
    herd_id = c(1L, 1L),
    cohort_short = c("FN", "MN"),
    nondemo_productive_phase_id = c(2, 1),
    cohort_duration_days = c(50, 30),
    death_rate = c(0.1, 0.1)
  )

  herd_level_data <- data.table::data.table(
    herd_id = 1L,
    cohort_stock_fem_annual_nondemo = 100,
    cohort_stock_mal_annual_nondemo = 120,
    rest_between_nondemo_cycles_duration = 20
  )

  expect_error(
    validate_run_nondemographic_herd_module_inputs(
      cohort_level_data,
      herd_level_data
    ),
    "phase 1 row"
  )
})

test_that("calc_nondemo_cycle_geometry returns expected cycle structure", {
  res <- calc_nondemo_cycle_geometry(
    phase1_nondemo_duration = 30,
    phase2_nondemo_duration = 50,
    rest_between_nondemo_cycles_duration = 20
  )

  expect_equal(res$cycle_length, 100)
  expect_equal(res$number_full_nondemo_cycles, 3)
  expect_equal(res$partial_phase1_nondemo_duration, 30)
  expect_equal(res$partial_phase2_nondemo_duration, 35)
  expect_equal(res$total_nondemo_cycle_starts_to_distribute, 4)
})

test_that("cycle geometry checks active phases and allows zero rest", {
  expect_equal(calc_nondemo_cycle_geometry(2, 0, 0)$cycle_length, 2)
  expect_error(calc_nondemo_cycle_geometry(0, 0, 0), "phase1_nondemo_duration.*out of range")
  expect_error(calc_nondemo_cycle_geometry(0.5, 0, 0), "phase1_nondemo_duration.*out of range")
  expect_error(calc_nondemo_cycle_geometry(1, 0, 0), "phase1_nondemo_duration.*out of range")
  expect_error(calc_nondemo_cycle_geometry(30, 1, 0), "phase2_nondemo_duration.*out of range")
  expect_equal(calc_nondemo_cycle_geometry(30, 0, 0)$cycle_length, 30)
  expect_equal(calc_nondemo_cycle_geometry(30, 0, 5001)$cycle_length, 5031)
  expect_error(calc_nondemo_cycle_geometry(30, 0, -1), "rest_between_nondemo_cycles_duration.*out of range")
  expect_error(calc_nondemo_cycle_geometry(30, 0, Inf), "rest_between_nondemo_cycles_duration.*out of range")
})

test_that("calc_nondemo_start_sizes returns expected entrants per cycle", {
  res <- calc_nondemo_start_sizes(
    cohort_stock_nondemo_annual_entrants = 120,
    total_nondemo_cycle_starts_to_distribute = 4
  )

  expect_type(res, "list")
  expect_equal(res$cohort_stock_nondemo_start_cycle, 30)
  expect_equal(calc_nondemo_start_sizes(0, 4)$cohort_stock_nondemo_start_cycle, 0)
  expect_error(calc_nondemo_start_sizes(120, 0), "total_nondemo_cycle_starts_to_distribute.*at least 1")
  expect_error(calc_nondemo_start_sizes(0, 0), "total_nondemo_cycle_starts_to_distribute.*at least 1")

  long_cycle <- calc_nondemo_cycle_geometry(400, 0, 0)
  expect_equal(long_cycle$total_nondemo_cycle_starts_to_distribute, 1)
  expect_equal(
    calc_nondemo_start_sizes(120, long_cycle$total_nondemo_cycle_starts_to_distribute)$cohort_stock_nondemo_start_cycle,
    120
  )
})

test_that("calc_nondemo_offtake_total_horizon follows assessment-year cycle starts", {
  res <- calc_nondemo_offtake_total_horizon(
    cohort_stock_nondemo_end_phase1 = 90,
    cohort_stock_nondemo_end_phase2 = 80,
    cohort_stock_nondemo_annual_entrants = 120,
    cohort_stock_nondemo_start_cycle = 30,
    number_full_nondemo_cycles = 3,
    partial_phase1_nondemo_duration = 30,
    partial_phase2_nondemo_duration = 50,
    phase1_nondemo_duration = 30,
    phase2_nondemo_duration = 50,
    simulation_duration = 365
  )

  expect_equal(res$offtake_heads_nondemo_phase1, 0)
  expect_equal(res$offtake_heads_nondemo_phase2, 120 * (80 / 30))
  expect_equal(res$offtake_heads_assessment_nondemo_phase2, 120 * (80 / 30))
})

test_that("calc_nondemo_offtake_total_horizon keeps annual offtake when cycle exceeds 365 days", {
  res <- calc_nondemo_offtake_total_horizon(
    cohort_stock_nondemo_end_phase1 = 90,
    cohort_stock_nondemo_end_phase2 = 75,
    cohort_stock_nondemo_annual_entrants = 120,
    cohort_stock_nondemo_start_cycle = 120,
    number_full_nondemo_cycles = 0,
    partial_phase1_nondemo_duration = 200,
    partial_phase2_nondemo_duration = 0,
    phase1_nondemo_duration = 200,
    phase2_nondemo_duration = 150,
    simulation_duration = 365
  )

  expect_equal(res$offtake_heads_nondemo_phase1, 0)
  expect_equal(res$offtake_heads_nondemo_phase2, 75)
  expect_equal(res$offtake_heads_assessment_nondemo_phase2, 75)
})

test_that("calc_nondemo_phase returns zero stock for zero-duration phases", {
  res <- calc_nondemo_phase(
    cohort_stock_nondemo_start_by_phase = 25,
    productive_phase_nondemo_duration = 0,
    death_rate_nondemo_phase = 0,
    max_simulation_days_nondemo_phase = 0
  )

  expect_equal(res$time_simulated_nondemographic, 0)
  expect_equal(res$cohort_stock_nondemo$start, 0)
  expect_equal(res$cohort_stock_nondemo$end, 0)
})

test_that("run_nondemographic_herd_module returns expected output columns", {
  cohort_level_data <- data.table::data.table(
    herd_id = c(1L, 1L, 1L, 1L),
    cohort_short = c("FN", "FN", "MN", "MN"),
    nondemo_productive_phase_id = c(1, 2, 1, 2),
    cohort_duration_days = c(30, 50, 30, 50),
    death_rate = c(0.1, 0.1, 0.1, 0.1)
  )

  herd_level_data <- data.table::data.table(
    herd_id = 1L,
    cohort_stock_fem_annual_nondemo = 100,
    cohort_stock_mal_annual_nondemo = 120,
    rest_between_nondemo_cycles_duration = 20
  )

  res <- run_nondemographic_herd_module(
    cohort_level_data = cohort_level_data,
    herd_level_data = herd_level_data,
    simulation_duration = 365
  )

  expect_type(res, "list")
  expect_named(res, c("cohort_level_results", "herd_level_results"))
  expect_s3_class(res$cohort_level_results, "data.table")
  expect_s3_class(res$herd_level_results, "data.table")
  expect_equal(nrow(res$cohort_level_results), 4)
  expect_true("cohort_stock_size_unscaled" %in% names(res$cohort_level_results))
  expect_true("partial_nondemo_phase_duration" %in% names(res$cohort_level_results))
  expect_true("offtake_heads_unscaled" %in% names(res$cohort_level_results))
  expect_true("offtake_heads_assessment_unscaled" %in% names(res$cohort_level_results))
  expect_true("offtake_rate" %in% names(res$cohort_level_results))
  expect_true(all(res$cohort_level_results$offtake_rate == 1))
  expect_true("total_nondemo_fem_duration_days" %in% names(res$herd_level_results))
  expect_true("total_nondemo_mal_duration_days" %in% names(res$herd_level_results))
  expect_equal(res$herd_level_results$total_nondemo_fem_duration_days, 80)
  expect_equal(res$herd_level_results$total_nondemo_mal_duration_days, 80)
})

test_that("run_nondemographic_herd_module drops zero-stock rows without phase 2 or rest", {
  cohort_level_data <- data.table::data.table(
    herd_id = c(1L, 1L),
    cohort_short = c("FN", "MN"),
    nondemo_productive_phase_id = c(1, 1),
    cohort_duration_days = 20,
    death_rate = c(0.1, 0.1)
  )

  herd_level_data <- data.table::data.table(
    herd_id = 1L,
    cohort_stock_fem_annual_nondemo = 0,
    cohort_stock_mal_annual_nondemo = 100,
    rest_between_nondemo_cycles_duration = 0
  )

  res <- run_nondemographic_herd_module(
    cohort_level_data = cohort_level_data,
    herd_level_data = herd_level_data,
    simulation_duration = 365
  )

  expect_false(any(
    res$cohort_level_results$cohort_short == "FN"
  ))
  expect_true(any(
    res$cohort_level_results$cohort_short == "MN"
  ))
  expect_true(all(res$cohort_level_results$cohort_stock_size_unscaled > 0))
})
