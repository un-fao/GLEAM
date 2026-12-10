# ---- test calc_cohort_weights ----
test_that("calc_cohort_weights returns valid weights for juvenile non-pig", {
  result <- calc_cohort_weights(
    cohort_short = "FJ",
    live_weight_female_adult = 500, live_weight_male_adult = 600,
    live_weight_at_birth = 35, live_weight_female_at_slaughter = 480,
    live_weight_male_at_slaughter = 550, live_weight_at_weaning = 90
  )

  expect_named(
    result,
    c(
      "live_weight_mature_stage",
      "live_weight_cohort_initial",
      "live_weight_cohort_potential_final",
      "live_weight_cohort_at_slaughter"
    )
  )
  expect_type(result$live_weight_cohort_initial, "double")
  expect_true(result$live_weight_cohort_initial == 35)
  expect_gt(result$live_weight_cohort_potential_final, result$live_weight_cohort_initial)
  expect_equal(result$live_weight_cohort_potential_final, result$live_weight_cohort_at_slaughter)
})

test_that("calc_cohort_weights returns correct weights for adult female", {
  result <- calc_cohort_weights(
    cohort_short = "FA",
    live_weight_female_adult = 70, live_weight_male_adult = 90,
    live_weight_at_birth = 4, live_weight_female_at_slaughter = 65,
    live_weight_male_at_slaughter = 85, live_weight_at_weaning = 18
  )

  expect_equal(result$live_weight_cohort_initial, 70)
  expect_equal(result$live_weight_cohort_potential_final, 70)
  expect_equal(result$live_weight_cohort_at_slaughter, 70)
})

test_that("calc_cohort_weights handles pig juvenile with weaning weight", {
  result <- calc_cohort_weights(
    cohort_short = "FJ",
    live_weight_female_adult = 180, live_weight_male_adult = 220,
    live_weight_at_birth = 1.5, live_weight_female_at_slaughter = 160,
    live_weight_male_at_slaughter = 200, live_weight_at_weaning = 10
  )

  expect_equal(result$live_weight_cohort_initial, 1.5)
  expect_equal(result$live_weight_cohort_potential_final, 10)
  expect_equal(result$live_weight_cohort_at_slaughter, 10)
})

test_that("calc_cohort_weights uses hatch weight as weaning weight for chickens", {
  result <- calc_cohort_weights(
    species_short = "CHK",
    cohort_short = "FJ",
    live_weight_female_adult = 2.2, live_weight_male_adult = 2.8,
    live_weight_at_birth = 0.04, live_weight_female_at_slaughter = 1.8,
    live_weight_male_at_slaughter = 2.1, live_weight_at_weaning = 0.2
  )

  expect_equal(result$live_weight_cohort_initial, 0.04)
  expect_equal(result$live_weight_cohort_potential_final, 0.04)
  expect_equal(result$live_weight_cohort_at_slaughter, 0.04)
})

test_that("calc_cohort_weights interpolates non-demo female weights across two phases", {
  phase1 <- calc_cohort_weights(
    cohort_short = "FN",
    nondemo_productive_phase_id = 1,
    live_weight_female_nondemographic_start = 20,
    live_weight_female_nondemographic_end = 100,
    phase1_nondemo_fem_duration_days = 30,
    phase2_nondemo_fem_duration_days = 50
  )
  phase2 <- calc_cohort_weights(
    cohort_short = "FN",
    nondemo_productive_phase_id = 2,
    live_weight_female_nondemographic_start = 20,
    live_weight_female_nondemographic_end = 100,
    phase1_nondemo_fem_duration_days = 30,
    phase2_nondemo_fem_duration_days = 50
  )

  expect_equal(phase1$live_weight_cohort_initial, 20)
  expect_equal(phase1$live_weight_cohort_potential_final, 50)
  expect_equal(phase2$live_weight_cohort_initial, 50)
  expect_equal(phase2$live_weight_cohort_potential_final, 100)
})

test_that("non-demographic weights must be non-negative and strictly increasing", {
  weights <- function(cohort, start, end) calc_cohort_weights(
    cohort_short = cohort, nondemo_productive_phase_id = 1,
    live_weight_female_nondemographic_start = start,
    live_weight_female_nondemographic_end = end,
    phase1_nondemo_fem_duration_days = 30, phase2_nondemo_fem_duration_days = 0,
    live_weight_male_nondemographic_start = start,
    live_weight_male_nondemographic_end = end,
    phase1_nondemo_mal_duration_days = 30, phase2_nondemo_mal_duration_days = 0
  )
  for (cohort in c("FN", "MN")) {
    result <- weights(cohort, 0, 20)
    expect_equal(result$live_weight_cohort_initial, 0)
    expect_equal(result$live_weight_cohort_potential_final, 20)
    for (end in c(0, 10, 20)) {
      expect_error(weights(cohort, 20, end), "nondemographic_end.*must be greater than.*nondemographic_start")
    }
    for (invalid in c(-1, Inf)) {
      expect_error(weights(cohort, invalid, 20), "nondemographic_start.*out of range")
      expect_error(weights(cohort, 20, invalid), "nondemographic_end.*out of range")
    }
  }
})

test_that("calc_cohort_weights uses full non-demo range when only phase 1 is present", {
  phase1 <- calc_cohort_weights(
    cohort_short = "MN",
    nondemo_productive_phase_id = 1,
    live_weight_male_nondemographic_start = 30,
    live_weight_male_nondemographic_end = 90,
    phase1_nondemo_mal_duration_days = 20,
    phase2_nondemo_mal_duration_days = 0
  )

  expect_equal(phase1$live_weight_cohort_initial, 30)
  expect_equal(phase1$live_weight_cohort_potential_final, 90)
  expect_equal(phase1$live_weight_cohort_at_slaughter, 90)
})

test_that("calc_cohort_weights allows NA inputs for the unused non-demo sex", {
  mn <- calc_cohort_weights(
    cohort_short = "MN",
    nondemo_productive_phase_id = 1,
    live_weight_female_nondemographic_start = NA_real_,
    live_weight_female_nondemographic_end = NA_real_,
    live_weight_male_nondemographic_start = 30,
    live_weight_male_nondemographic_end = 90,
    phase1_nondemo_fem_duration_days = NA_real_,
    phase2_nondemo_fem_duration_days = NA_real_,
    phase1_nondemo_mal_duration_days = 20,
    phase2_nondemo_mal_duration_days = 0
  )
  fn <- calc_cohort_weights(
    cohort_short = "FN",
    nondemo_productive_phase_id = 1,
    live_weight_female_nondemographic_start = 20,
    live_weight_female_nondemographic_end = 100,
    live_weight_male_nondemographic_start = NA_real_,
    live_weight_male_nondemographic_end = NA_real_,
    phase1_nondemo_fem_duration_days = 30,
    phase2_nondemo_fem_duration_days = 50,
    phase1_nondemo_mal_duration_days = NA_real_,
    phase2_nondemo_mal_duration_days = NA_real_
  )

  expect_equal(mn$live_weight_cohort_initial, 30)
  expect_equal(fn$live_weight_cohort_initial, 20)
})

test_that("non-demographic weights allow missing demographic weight columns", {
  path <- system.file("extdata/run_modules_examples", package = "gleam")
  all_cohorts <- data.table::fread(file.path(path, "weights_input_chrt_data.csv"))
  cohort <- all_cohorts[cohort_short %in% c("FN", "MN")]
  herd <- data.table::fread(file.path(path, "weights_input_hrd_data.csv"))[
    herd_id %in% cohort$herd_id
  ]
  weight_cols <- grep("^live_weight_.*_nondemographic_", names(herd), value = TRUE)
  herd[, (weight_cols) := lapply(.SD, as.numeric), .SDcols = weight_cols]
  expected <- run_weights_module(cohort, herd, show_indicator = FALSE)
  demographic_cols <- c(
    "live_weight_female_adult", "live_weight_male_adult",
    "live_weight_at_birth", "live_weight_at_weaning",
    "live_weight_female_at_slaughter", "live_weight_male_at_slaughter"
  )
  herd[, (demographic_cols) := NULL]

  expect_no_warning(actual <- run_weights_module(cohort, herd, show_indicator = FALSE))
  expect_equal(actual$cohort_level_results, expected$cohort_level_results)
  expect_false(any(demographic_cols %in% names(herd)))
  expect_error(
    run_weights_module(all_cohorts[herd_id %in% herd$herd_id], herd, show_indicator = FALSE),
    "live_weight_female_adult"
  )
})

test_that("demographic weights allow missing non-demographic herd columns, including CHK", {
  example_path <- system.file("extdata/run_modules_examples", package = "gleam")
  cohort <- data.table::fread(file.path(example_path, "weights_input_chrt_data.csv"))[
    herd_id %in% c(2L, 13L)
  ]
  herd <- data.table::fread(file.path(example_path, "weights_input_hrd_data.csv"))[
    herd_id %in% cohort$herd_id
  ]
  expect_setequal(herd$species_short, c("CTL", "CHK"))
  expected <- run_weights_module(cohort, herd, show_indicator = FALSE)

  optional_cols <- c(
    "live_weight_female_nondemographic_start",
    "live_weight_male_nondemographic_start",
    "live_weight_female_nondemographic_end",
    "live_weight_male_nondemographic_end"
  )
  herd[, (optional_cols) := NULL]
  cohort[, nondemo_productive_phase_id := NULL]
  expect_no_warning(
    actual <- run_weights_module(cohort, herd, show_indicator = FALSE)
  )
  data.table::setcolorder(actual$cohort_level_results, names(expected$cohort_level_results))
  expect_equal(actual$cohort_level_results, expected$cohort_level_results)
  expect_false(any(optional_cols %in% names(herd)))
  expect_false("nondemo_productive_phase_id" %in% names(cohort))
})

test_that("weights use species_short from either input table", {
  example_path <- system.file("extdata/run_modules_examples", package = "gleam")
  cohort <- data.table::fread(file.path(example_path, "weights_input_chrt_data.csv"))[
    herd_id %in% c(2L, 13L)
  ]
  herd <- data.table::fread(file.path(example_path, "weights_input_hrd_data.csv"))[
    herd_id %in% cohort$herd_id
  ]
  cohort[herd, species_short := i.species_short, on = "herd_id"]
  expected <- run_weights_module(cohort, herd, show_indicator = FALSE)

  missing_species <- data.table::copy(herd)
  missing_species[, species_short := NULL]
  alternative <- run_weights_module(cohort, missing_species, show_indicator = FALSE)
  expect_equal(alternative$cohort_level_results, expected$cohort_level_results)

  cohort[, species_short := NULL]
  actual <- run_weights_module(cohort, herd, show_indicator = FALSE)
  expected$cohort_level_results[, species_short := NULL]
  expect_equal(actual, expected)
})

# ---- test calc_avg_weights ----
test_that("calc_avg_weights returns correct average and final weights", {
  result <- calc_avg_weights(
    cohort_short = "FS",
    live_weight_cohort_initial = 100,
    live_weight_cohort_potential_final = 300,
    live_weight_cohort_at_slaughter = 200,
    offtake_rate = 0.4
  )

  expect_equal(result$live_weight_cohort_final, 260)
  expect_equal(result$live_weight_cohort_average, 180)
})

test_that("calc_avg_weights handles zero offtake", {
  result <- calc_avg_weights("FS", 100, 300, 200, 0)
  expect_equal(result$live_weight_cohort_final, 300)
  expect_equal(result$live_weight_cohort_average, 200)
})

test_that("calc_avg_weights ignores offtake for FN and MN", {
  result_fn <- calc_avg_weights("FN", 30, 80, 60, 0.9)
  result_mn <- calc_avg_weights("MN", 35, 90, 55, 0.8)

  expect_equal(result_fn$live_weight_cohort_final, 80)
  expect_equal(result_fn$live_weight_cohort_average, 55)
  expect_equal(result_mn$live_weight_cohort_final, 90)
  expect_equal(result_mn$live_weight_cohort_average, 62.5)
})

test_that("calc_avg_weights allows offtake_rate equal to 1 for FN and MN", {
  expect_no_error(calc_avg_weights("FN", 30, 80, 60, 1))
  expect_no_error(calc_avg_weights("MN", 35, 90, 55, 1))
})

# ---- test calc_daily_weight_gain ----
test_that("calc_daily_weight_gain computes correct value", {
  gain <- calc_daily_weight_gain(300, 100, 100)
  expect_equal(gain, 2)
})

test_that("non-demographic weights require more than one day in each active phase", {
  for (cohort in c("FN", "MN")) {
    expect_error(
      calc_cohort_weights(
        cohort_short = cohort, nondemo_productive_phase_id = 1,
        live_weight_female_nondemographic_start = 20, live_weight_female_nondemographic_end = 30,
        live_weight_male_nondemographic_start = 20, live_weight_male_nondemographic_end = 30,
        phase1_nondemo_fem_duration_days = 0, phase2_nondemo_fem_duration_days = 0,
        phase1_nondemo_mal_duration_days = 0, phase2_nondemo_mal_duration_days = 0
      ),
      "phase1_nondemo_.*duration_days.*out of range"
    )
    expect_error(
      calc_cohort_weights(
        cohort_short = cohort, nondemo_productive_phase_id = 2,
        live_weight_female_nondemographic_start = 20, live_weight_female_nondemographic_end = 30,
        live_weight_male_nondemographic_start = 20, live_weight_male_nondemographic_end = 30,
        phase1_nondemo_fem_duration_days = 20, phase2_nondemo_fem_duration_days = 1,
        phase1_nondemo_mal_duration_days = 20, phase2_nondemo_mal_duration_days = 1
      ),
      "phase2_nondemo_.*duration_days.*out of range"
    )
  }
})

test_that("calc_daily_weight_gain rejects zero duration", {
  expect_error(calc_daily_weight_gain(20, 20, 0), "cohort_duration_days.*out of range")
})

test_that("calc_daily_weight_gain returns 0 when weights are equal", {
  expect_equal(calc_daily_weight_gain(200, 200, 100), 0)
})

test_that("calc_daily_weight_gain handles negative gain", {
  expect_equal(calc_daily_weight_gain(100, 200, 100), -1)
})

# ---- test cohort-specific validation ----
test_that("calc_cohort_weights rejects missing live_weight_female_adult for FJ", {
  expect_error(
    calc_cohort_weights(
      cohort_short = "FJ",
      live_weight_female_adult = NA_real_,
      live_weight_male_adult = 600,
      live_weight_at_birth = 35,
      live_weight_female_at_slaughter = 480,
      live_weight_male_at_slaughter = 550,
      live_weight_at_weaning = 90
    ),
    "Missing required weight inputs"
  )
})

test_that("calc_cohort_weights rejects missing live_weight_female_at_slaughter for FS", {
  expect_error(
    calc_cohort_weights(
      cohort_short = "FS",
      live_weight_female_adult = 500,
      live_weight_male_adult = 600,
      live_weight_at_birth = 35,
      live_weight_female_at_slaughter = NA_real_,
      live_weight_male_at_slaughter = 550,
      live_weight_at_weaning = 90
    ),
    "Missing required weight inputs"
  )
})

test_that("calc_cohort_weights rejects missing live_weight_male_adult for MA", {
  expect_error(
    calc_cohort_weights(
      cohort_short = "MA",
      live_weight_female_adult = 500,
      live_weight_male_adult = NA_real_,
      live_weight_at_birth = 35,
      live_weight_female_at_slaughter = 480,
      live_weight_male_at_slaughter = 550,
      live_weight_at_weaning = 90
    ),
    "Missing required weight inputs"
  )
})

test_that("invalid scalar weights get validation errors", {
  expect_error(calc_cohort_weights(cohort_short = "FA", live_weight_female_adult = c(500, 600)), "single numeric")
  expect_error(calc_cohort_weights(cohort_short = "FA", live_weight_female_adult = numeric()), "single numeric")
  expect_error(calc_cohort_weights(cohort_short = "FA", live_weight_female_adult = "500"), "single numeric")
})
