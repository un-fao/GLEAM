test_that("non-demographic production allows missing milk and fibre columns", {
  path <- system.file("extdata/run_modules_examples", package = "gleam")
  all_cohorts <- data.table::fread(file.path(path, "production_input_chrt_data.csv"))
  cohort <- all_cohorts[cohort_short %in% c("FN", "MN")]
  herd <- data.table::fread(file.path(path, "production_input_hrd_data.csv"))[
    herd_id %in% cohort$herd_id
  ]
  expected <- run_production_module(cohort, herd, show_indicator = FALSE)
  optional_cols <- c(
    "milk_yield_day", "lactating_females_fraction",
    "milk_protein_fraction", "milk_fat_fraction", "milk_lactose_fraction",
    "milk_protein_fraction_standard", "milk_fat_fraction_standard", "milk_lactose_fraction_standard",
    "fibre_yield_year"
  )
  herd[, (optional_cols) := NULL]

  expect_no_warning(actual <- run_production_module(cohort, herd, show_indicator = FALSE))
  expect_equal(actual, expected)
  expect_true(all(actual$milk_production_fpcm_cohort == 0))
  expect_true(all(actual$fibre_production_cohort == 0))
  expect_false(any(optional_cols %in% names(herd)))
  expect_error(
    run_production_module(all_cohorts[herd_id %in% herd$herd_id], herd, show_indicator = FALSE),
    "milk_yield_day"
  )
})

# ---- test calc_milk_production ----
test_that("calc_milk_production returns expected output structure", {
  result <- calc_milk_production(
    species_short = "CTL",
    cohort_short = "FA",
    milk_yield_day = 10,
    simulation_duration = 365,
    cohort_stock_size = 100,
    lactating_females_fraction = 0.8,
    milk_protein_fraction = 0.033,
    milk_fat_fraction = 0.04,
    milk_lactose_fraction = 0.048,
    milk_protein_fraction_standard = 0.033,
    milk_fat_fraction_standard = 0.04,
    milk_lactose_fraction_standard = 0.048
  )

  expect_type(result, "list")
  expect_named(result, c(
    "milk_production_mass_cohort",
    "milk_production_protein_cohort",
    "milk_production_fpcm_cohort"
  ))
})

test_that("calc_milk_production calculates milk mass production correctly", {
  result <- calc_milk_production(
    species_short = "BFL",
    cohort_short = "FA",
    milk_yield_day = 20,
    simulation_duration = 365,
    cohort_stock_size = 50,
    lactating_females_fraction = 0.75,
    milk_protein_fraction = 0.032,
    milk_fat_fraction = 0.038,
    milk_lactose_fraction = 0.047,
    milk_protein_fraction_standard = 0.033,
    milk_fat_fraction_standard = 0.04,
    milk_lactose_fraction_standard = 0.048
  )

  expected_mass <- 20 * 365 * 50 * 0.75
  expect_equal(result$milk_production_mass_cohort, expected_mass)
})

test_that("calc_milk_production calculates milk protein production correctly", {
  result <- calc_milk_production(
    species_short = "SHP",
    cohort_short = "FA",
    milk_yield_day = 15,
    simulation_duration = 365,
    cohort_stock_size = 80,
    lactating_females_fraction = 0.9,
    milk_protein_fraction = 0.035,
    milk_fat_fraction = 0.042,
    milk_lactose_fraction = 0.049,
    milk_protein_fraction_standard = 0.033,
    milk_fat_fraction_standard = 0.04,
    milk_lactose_fraction_standard = 0.048
  )

  expected_mass <- 15 * 365 * 80 * 0.9
  expected_protein <- expected_mass * 0.035
  expect_equal(result$milk_production_protein_cohort, expected_protein)
})

test_that("calc_milk_production calculates FPCM using energy ratio", {
  result <- calc_milk_production(
    species_short = "SHP",
    cohort_short = "FA",
    milk_yield_day = 12,
    simulation_duration = 365,
    cohort_stock_size = 60,
    lactating_females_fraction = 0.85,
    milk_protein_fraction = 0.033,
    milk_fat_fraction = 0.04,
    milk_lactose_fraction = 0.048,
    milk_protein_fraction_standard = 0.033,
    milk_fat_fraction_standard = 0.04,
    milk_lactose_fraction_standard = 0.048
  )

  # When milk composition equals standard, energy ratio should be 1 and FPCM equals milk production
  expected_mass <- 12 * 365 * 60 * 0.85
  expect_equal(result$milk_production_fpcm_cohort, expected_mass, tolerance = 1e-10)
})

test_that("calc_milk_production calculates FPCM correctly with different composition", {
  result <- calc_milk_production(
    species_short = "GTS",
    cohort_short = "FA",
    milk_yield_day = 12,
    simulation_duration = 365,
    cohort_stock_size = 60,
    lactating_females_fraction = 0.85,
    milk_protein_fraction = 0.034,
    milk_fat_fraction = 0.041,
    milk_lactose_fraction = 0.048,
    milk_protein_fraction_standard = 0.033,
    milk_fat_fraction_standard = 0.04,
    milk_lactose_fraction_standard = 0.048
  )

  # Calculate expected FPCM using energy ratio
  expected_mass <- 12 * 365 * 60 * 0.85
  energy_standard <- 0.0929 * 0.04 + 0.0547 * 0.033 + 0.0395 * 0.048
  energy_milk <- 0.0929 * 0.041 + 0.0547 * 0.034 + 0.0395 * 0.048
  energy_ratio <- energy_milk / energy_standard
  expected_fpcm <- energy_ratio * expected_mass

  expect_equal(result$milk_production_fpcm_cohort, expected_fpcm, tolerance = 1e-6)
})

test_that("calc_milk_production handles higher fat content correctly", {
  # Higher fat should result in higher FPCM (energy ratio > 1)
  standard_result <- calc_milk_production(
    species_short = "GTS",
    cohort_short = "FA",
    milk_yield_day = 10,
    simulation_duration = 365,
    cohort_stock_size = 100,
    lactating_females_fraction = 0.8,
    milk_protein_fraction = 0.033,
    milk_fat_fraction = 0.04,
    milk_lactose_fraction = 0.048,
    milk_protein_fraction_standard = 0.033,
    milk_fat_fraction_standard = 0.04,
    milk_lactose_fraction_standard = 0.048
  )

  high_fat_result <- calc_milk_production(
    species_short = "GTS",
    cohort_short = "FA",
    milk_yield_day = 10,
    simulation_duration = 365,
    cohort_stock_size = 100,
    lactating_females_fraction = 0.8,
    milk_protein_fraction = 0.033,
    milk_fat_fraction = 0.05,
    milk_lactose_fraction = 0.048,
    milk_protein_fraction_standard = 0.033,
    milk_fat_fraction_standard = 0.04,
    milk_lactose_fraction_standard = 0.048
  )

  expect_gt(high_fat_result$milk_production_fpcm_cohort, standard_result$milk_production_fpcm_cohort)
})

test_that("calc_milk_production handles zero size", {
  result <- calc_milk_production(
    species_short = "CTL",
    cohort_short = "FA",
    milk_yield_day = 10,
    simulation_duration = 365,
    cohort_stock_size = 0,
    lactating_females_fraction = 0.8,
    milk_protein_fraction = 0.033,
    milk_fat_fraction = 0.04,
    milk_lactose_fraction = 0.048,
    milk_protein_fraction_standard = 0.033,
    milk_fat_fraction_standard = 0.04,
    milk_lactose_fraction_standard = 0.048
  )

  expect_equal(result$milk_production_mass_cohort, 0)
  expect_equal(result$milk_production_protein_cohort, 0)
  expect_equal(result$milk_production_fpcm_cohort, 0)
})

test_that("calc_milk_production handles zero milking fraction", {
  result <- calc_milk_production(
    species_short = "CTL",
    cohort_short = "FA",
    milk_yield_day = 10,
    simulation_duration = 365,
    cohort_stock_size = 100,
    lactating_females_fraction = 0,
    milk_protein_fraction = 0.033,
    milk_fat_fraction = 0.04,
    milk_lactose_fraction = 0.048,
    milk_protein_fraction_standard = 0.033,
    milk_fat_fraction_standard = 0.04,
    milk_lactose_fraction_standard = 0.048
  )

  expect_equal(result$milk_production_mass_cohort, 0)
  expect_equal(result$milk_production_protein_cohort, 0)
  expect_equal(result$milk_production_fpcm_cohort, 0)
})

test_that("calc_milk_production handles validation errors", {
  expect_error(
    calc_milk_production(
      species_short = "CTL",
      cohort_short = "FA",
      milk_yield_day = -10, simulation_duration = 365, cohort_stock_size = 100,
      lactating_females_fraction = 0.8, milk_protein_fraction = 0.033, milk_fat_fraction = 0.04,
      milk_lactose_fraction = 0.048, milk_protein_fraction_standard = 0.033, milk_fat_fraction_standard = 0.04,
      milk_lactose_fraction_standard = 0.048
    ),
    "milk_yield_day"
  )

  expect_error(
    calc_milk_production(
      species_short = "CTL",
      cohort_short = "FA",
      milk_yield_day = 10, simulation_duration = 365, cohort_stock_size = 100,
      lactating_females_fraction = 1.5, milk_protein_fraction = 0.033, milk_fat_fraction = 0.04,
      milk_lactose_fraction = 0.048, milk_protein_fraction_standard = 0.033, milk_fat_fraction_standard = 0.04,
      milk_lactose_fraction_standard = 0.048
    ),
    "lactating_females_fraction"
  )

  expect_error(
    calc_milk_production(
      species_short = "CTL",
      cohort_short = "FA",
      milk_yield_day = 10, simulation_duration = 365, cohort_stock_size = 100,
      lactating_females_fraction = 0.8, milk_protein_fraction = 0.033, milk_fat_fraction = 1.5,
      milk_lactose_fraction = 0.048, milk_protein_fraction_standard = 0.033, milk_fat_fraction_standard = 0.04,
      milk_lactose_fraction_standard = 0.048
    ),
    "milk_fat_fraction"
  )
})

test_that("calc_milk_production returns zeros for PGS", {
  result <- calc_milk_production(
    species_short = "PGS",
    cohort_short = "FA",
    milk_yield_day = 10,
    simulation_duration = 365,
    cohort_stock_size = 100,
    lactating_females_fraction = 0.8,
    milk_protein_fraction = 0.033,
    milk_fat_fraction = 0.04,
    milk_lactose_fraction = 0.048,
    milk_protein_fraction_standard = 0.033,
    milk_fat_fraction_standard = 0.04,
    milk_lactose_fraction_standard = 0.048
  )

  expect_named(result, c(
    "milk_production_mass_cohort",
    "milk_production_protein_cohort",
    "milk_production_fpcm_cohort"
  ))
  expect_equal(result$milk_production_mass_cohort, 0)
  expect_equal(result$milk_production_protein_cohort, 0)
  expect_equal(result$milk_production_fpcm_cohort, 0)
})

test_that("calc_egg_production returns expected chicken outputs", {
  result <- calc_egg_production(
    species_short = "CHK",
    cohort_short = "FA",
    egg_human_consumption_yield = 365,
    cohort_stock_size = 100,
    egg_average_weight = 0.06,
    simulation_duration = 365,
    is_egg_producing = TRUE
  )

  expect_equal(result$egg_production_number_cohort, 36500)
  expect_equal(result$egg_production_mass_cohort, 36500 * 0.06)
  expect_equal(result$egg_production_protein_cohort, 36500 * 0.06 * 0.125)
})

test_that("calc_egg_production returns expected outputs for egg-producing chicken FN", {
  result <- calc_egg_production(
    species_short = "CHK",
    cohort_short = "FN",
    nondemo_productive_phase_id = 2,
    egg_human_consumption_yield = 365,
    cohort_stock_size = 100,
    egg_average_weight = 0.06,
    simulation_duration = 365,
    is_egg_producing = TRUE
  )

  expect_equal(result$egg_production_number_cohort, 36500)
  expect_equal(result$egg_production_mass_cohort, 36500 * 0.06)
  expect_equal(result$egg_production_protein_cohort, 36500 * 0.06 * 0.125)
})

test_that("calc_egg_production validates egg-producing flag placement", {
  expect_error(
    calc_egg_production(
      species_short = "CHK",
      cohort_short = "FS",
      egg_human_consumption_yield = 365,
      cohort_stock_size = 100,
      egg_average_weight = 0.06,
      simulation_duration = 365,
      is_egg_producing = TRUE
    ),
    "can be TRUE only for CHK cohorts.*FA.*FN"
  )

  expect_error(
    calc_egg_production(
      species_short = "CHK",
      cohort_short = "FN",
      nondemo_productive_phase_id = 1,
      egg_human_consumption_yield = 365,
      cohort_stock_size = 100,
      egg_average_weight = 0.06,
      simulation_duration = 365,
      is_egg_producing = TRUE
    ),
    "can be TRUE for.*FN.*only when.*2"
  )
})

test_that("egg calculations enforce the shared weight limits in kilograms", {
  calculations <- list(
    function(weight) calc_egg_production(
      species_short = "CHK", cohort_short = "FN", egg_average_weight = weight,
      egg_human_consumption_yield = 365, simulation_duration = 365, cohort_stock_size = 100,
      nondemo_productive_phase_id = 2, is_egg_producing = TRUE
    ),
    function(weight) calc_metabolic_energy_req_eggs(
      species_short = "CHK", cohort_short = "FA", egg_average_weight = weight,
      reproductive_rate = 120
    ),
    function(weight) calc_nitrogen_retention(
      species_short = "CHK", cohort_short = "FA", egg_average_weight = weight,
      reproductive_rate = 120, daily_weight_gain = 0
    )
  )
  for (calculate in calculations) {
    expect_no_error(calculate(0.002))
    expect_no_error(calculate(0.454))
    expect_error(calculate(0.0019), "egg_average_weight.*out of range")
    expect_error(calculate(0.4541), "egg_average_weight.*out of range")
  }
})

test_that("egg calculations enforce the shared yield limits only when the flag is true", {
  calculations <- list(
    function(yield, flag) calc_egg_production(
      species_short = "CHK", cohort_short = "FN", egg_human_consumption_yield = yield,
      egg_average_weight = 0.06, simulation_duration = 365, cohort_stock_size = 100,
      nondemo_productive_phase_id = 2, is_egg_producing = flag
    ),
    function(yield, flag) calc_metabolic_energy_req_eggs(
      species_short = "CHK", cohort_short = "FA", egg_human_consumption_yield = yield,
      egg_average_weight = 0.06, reproductive_rate = 120, is_egg_producing = flag
    ),
    function(yield, flag) calc_nitrogen_retention(
      species_short = "CHK", cohort_short = "FA", egg_human_consumption_yield = yield,
      egg_average_weight = 0.06, reproductive_rate = 120, daily_weight_gain = 0,
      is_egg_producing = flag
    )
  )
  for (calculate in calculations) {
    expect_no_error(calculate(0, FALSE))
    expect_error(calculate(0, TRUE), "egg_human_consumption_yield.*out of range")
    expect_no_error(calculate(365, TRUE))
    expect_error(calculate(366, TRUE), "egg_human_consumption_yield.*out of range")
  }
})

test_that("per-hen egg yield gives consistent energy, nitrogen and population totals", {
  # One food egg per hen per day, plus reproductive eggs for adult females.
  cohort <- c("FA", "FN")
  phase <- c(NA_real_, 2)
  stock <- c(40, 60)
  eggs <- numeric(2)
  for (i in seq_along(cohort)) {
    reproductive_rate <- if (cohort[i] == "FA") 120 else NA_real_
    eggs_per_day <- 1 + if (cohort[i] == "FA") reproductive_rate / 365 else 0
    expect_equal(calc_metabolic_energy_req_eggs(
      species_short = "CHK", cohort_short = cohort[i],
      egg_human_consumption_yield = 365, egg_average_weight = 0.06,
      reproductive_rate = reproductive_rate, nondemo_productive_phase_id = phase[i],
      is_egg_producing = TRUE
    ), 0.6024 * eggs_per_day)
    expect_equal(calc_nitrogen_retention(
      species_short = "CHK", cohort_short = cohort[i], daily_weight_gain = 0,
      egg_human_consumption_yield = 365, egg_average_weight = 0.06,
      reproductive_rate = reproductive_rate, nondemo_productive_phase_id = phase[i],
      is_egg_producing = TRUE
    ), 0.0012 * eggs_per_day)
    eggs[i] <- calc_egg_production(
      species_short = "CHK", cohort_short = cohort[i],
      egg_human_consumption_yield = 365, cohort_stock_size = stock[i],
      egg_average_weight = 0.06, simulation_duration = 365,
      nondemo_productive_phase_id = phase[i], is_egg_producing = TRUE
    )$egg_production_number_cohort
  }
  expect_equal(eggs, c(14600, 21900))
  expect_equal(sum(eggs), 36500)
  expect_equal(calc_egg_production(
    species_short = "CHK", cohort_short = "FA",
    egg_human_consumption_yield = 365, cohort_stock_size = 100,
    egg_average_weight = 0.06, simulation_duration = 365,
    is_egg_producing = FALSE
  )$egg_production_number_cohort, 0)
  expect_equal(calc_egg_production(
    species_short = "CHK", cohort_short = "FA",
    egg_human_consumption_yield = 365, cohort_stock_size = 100,
    egg_average_weight = 0.06, simulation_duration = 182.5,
    is_egg_producing = TRUE
  )$egg_production_number_cohort, 18250)
  expect_error(calc_egg_production(
    species_short = "CHK", cohort_short = "FA",
    egg_human_consumption_yield = -1, cohort_stock_size = 100,
    egg_average_weight = 0.06, simulation_duration = 365,
    is_egg_producing = TRUE
  ), "egg_human_consumption_yield")
})


# ---- test calc_fibre_production ----
test_that("calc_fibre_production returns expected value", {
  result <- calc_fibre_production(
    species_short = "SHP",
    cohort_short = "FS",
    fibre_yield_year = 0.1,
    simulation_duration = 365,
    cohort_stock_size = 100
  )

  expected <- 0.1 / 365 * 365 * 100
  expect_equal(result, expected)
})

test_that("calc_fibre_production handles zero fibre yield", {
  result <- calc_fibre_production(
    species_short = "SHP",
    cohort_short = "FS",
    fibre_yield_year = 0,
    simulation_duration = 365,
    cohort_stock_size = 100
  )

  expect_equal(result, 0)
})

test_that("calc_fibre_production handles zero size", {
  result <- calc_fibre_production(
    species_short = "SHP",
    cohort_short = "FA",
    fibre_yield_year = 0.1,
    simulation_duration = 365,
    cohort_stock_size = 0
  )

  expect_equal(result, 0)
})

test_that("calc_fibre_production handles different assessment durations", {
  result_365 <- calc_fibre_production(
    species_short = "GTS",
    cohort_short = "MA",
    fibre_yield_year = 0.1,
    simulation_duration = 365,
    cohort_stock_size = 100
  )

  result_180 <- calc_fibre_production(
    species_short = "CML",
    cohort_short = "MA",
    fibre_yield_year = 0.1,
    simulation_duration = 180,
    cohort_stock_size = 100
  )

  expect_equal(result_365 / result_180, 365 / 180)
})

test_that("calc_fibre_production handles large values", {
  result <- calc_fibre_production(
    species_short = "CML",
    cohort_short = "MS",
    fibre_yield_year = 5.0,
    simulation_duration = 365,
    cohort_stock_size = 1000
  )

  expected <- 5.0 / 365 * 365 * 1000
  expect_equal(result, expected)
})

test_that("calc_fibre_production returns zero for non-fibre animals", {
  result <- calc_fibre_production(
    species_short = "PGS",
    cohort_short = "MS",
    fibre_yield_year = 1,
    simulation_duration = 365,
    cohort_stock_size = 1000
  )

  expected <- 0
  expect_equal(result, expected)
})


test_that("calc_fibre_production returns zero for non-fibre animals", {
  result <- calc_fibre_production(
    species_short = "CTL",
    cohort_short = "MS",
    fibre_yield_year = 1,
    simulation_duration = 365,
    cohort_stock_size = 1000
  )

  expected <- 0
  expect_equal(result, expected)
})


test_that("calc_fibre_production handles validation errors", {
  expect_error(
    calc_fibre_production(
      species_short = "SHP",
      cohort_short = "MA",
      fibre_yield_year = -0.1,
      simulation_duration = 365,
      cohort_stock_size = 100
    ),
    "fibre_yield_year"
  )
})

# ---- test calc_meat_production ----
test_that("calc_meat_production returns expected output structure", {
  result <- calc_meat_production(
    offtake_heads_assessment = 10,
    live_weight_cohort_at_slaughter = 400,
    carcass_dressing_fraction = 0.55,
    bone_free_meat_fraction = 0.75,
    meat_protein_fraction = 0.20
  )

  expect_type(result, "list")
  expect_named(result, c(
    "meat_production_live_weight_cohort",
    "meat_production_carcass_weight_cohort",
    "meat_production_bone_free_meat_cohort",
    "meat_production_protein_cohort"
  ))
})

test_that("calc_meat_production calculates liveweight correctly", {
  result <- calc_meat_production(
    offtake_heads_assessment = 50,
    live_weight_cohort_at_slaughter = 300,
    carcass_dressing_fraction = 0.60,
    bone_free_meat_fraction = 0.80,
    meat_protein_fraction = 0.22
  )

  expected_liveweight <- 50 * 300
  expect_equal(result$meat_production_live_weight_cohort, expected_liveweight)
})

test_that("calc_meat_production calculates carcass weight correctly", {
  result <- calc_meat_production(
    offtake_heads_assessment = 25,
    live_weight_cohort_at_slaughter = 450,
    carcass_dressing_fraction = 0.58,
    bone_free_meat_fraction = 0.78,
    meat_protein_fraction = 0.21
  )

  expected_liveweight <- 25 * 450
  expected_carcass <- expected_liveweight * 0.58
  expect_equal(result$meat_production_carcass_weight_cohort, expected_carcass)
})

test_that("calc_meat_production calculates boneless meat correctly", {
  result <- calc_meat_production(
    offtake_heads_assessment = 30,
    live_weight_cohort_at_slaughter = 350,
    carcass_dressing_fraction = 0.55,
    bone_free_meat_fraction = 0.70,
    meat_protein_fraction = 0.20
  )

  expected_liveweight <- 30 * 350
  expected_carcass <- expected_liveweight * 0.55
  expected_meat <- expected_carcass * 0.70
  expect_equal(result$meat_production_bone_free_meat_cohort, expected_meat)
})

test_that("calc_meat_production calculates meat protein correctly", {
  result <- calc_meat_production(
    offtake_heads_assessment = 20,
    live_weight_cohort_at_slaughter = 400,
    carcass_dressing_fraction = 0.56,
    bone_free_meat_fraction = 0.75,
    meat_protein_fraction = 0.23
  )

  expected_liveweight <- 20 * 400
  expected_carcass <- expected_liveweight * 0.56
  expected_meat <- expected_carcass * 0.75
  expected_protein <- expected_meat * 0.23
  expect_equal(result$meat_production_protein_cohort, expected_protein)
})

test_that("calc_meat_production handles zero offtake", {
  result <- calc_meat_production(
    offtake_heads_assessment = 0,
    live_weight_cohort_at_slaughter = 400,
    carcass_dressing_fraction = 0.55,
    bone_free_meat_fraction = 0.75,
    meat_protein_fraction = 0.20
  )

  expect_equal(result$meat_production_live_weight_cohort, 0)
  expect_equal(result$meat_production_carcass_weight_cohort, 0)
  expect_equal(result$meat_production_bone_free_meat_cohort, 0)
  expect_equal(result$meat_production_protein_cohort, 0)
})

test_that("calc_meat_production handles zero slaughter weight", {
  result <- calc_meat_production(
    offtake_heads_assessment = 10,
    live_weight_cohort_at_slaughter = 0,
    carcass_dressing_fraction = 0.55,
    bone_free_meat_fraction = 0.75,
    meat_protein_fraction = 0.20
  )

  expect_equal(result$meat_production_live_weight_cohort, 0)
  expect_equal(result$meat_production_carcass_weight_cohort, 0)
  expect_equal(result$meat_production_bone_free_meat_cohort, 0)
  expect_equal(result$meat_production_protein_cohort, 0)
})

test_that("calc_meat_production verifies sequential calculation chain", {
  result <- calc_meat_production(
    offtake_heads_assessment = 100,
    live_weight_cohort_at_slaughter = 300,
    carcass_dressing_fraction = 0.50,
    bone_free_meat_fraction = 0.80,
    meat_protein_fraction = 0.25
  )

  # Verify the chain: liveweight -> carcass -> meat -> protein
  liveweight <- result$meat_production_live_weight_cohort
  carcass <- result$meat_production_carcass_weight_cohort
  meat <- result$meat_production_bone_free_meat_cohort
  protein <- result$meat_production_protein_cohort

  expect_equal(carcass, liveweight * 0.50)
  expect_equal(meat, carcass * 0.80)
  expect_equal(protein, meat * 0.25)
})

test_that("calc_meat_production handles validation errors", {
  expect_error(
    calc_meat_production(
      offtake_heads_assessment = -10, live_weight_cohort_at_slaughter = 400,
      carcass_dressing_fraction = 0.55, bone_free_meat_fraction = 0.75,
      meat_protein_fraction = 0.20
    ),
    "offtake_heads_assessment"
  )

  expect_error(
    calc_meat_production(
      offtake_heads_assessment = 10, live_weight_cohort_at_slaughter = -400,
      carcass_dressing_fraction = 0.55, bone_free_meat_fraction = 0.75,
      meat_protein_fraction = 0.20
    ),
    "live_weight_cohort_at_slaughter"
  )

  expect_error(
    calc_meat_production(
      offtake_heads_assessment = 10, live_weight_cohort_at_slaughter = 400,
      carcass_dressing_fraction = 1.5, bone_free_meat_fraction = 0.75,
      meat_protein_fraction = 0.20
    ),
    "carcass_dressing_fraction"
  )

  expect_error(
    calc_meat_production(
      offtake_heads_assessment = 10, live_weight_cohort_at_slaughter = 400,
      carcass_dressing_fraction = 0.55, bone_free_meat_fraction = -0.1,
      meat_protein_fraction = 0.20
    ),
    "bone_free_meat_fraction"
  )

  expect_error(
    calc_meat_production(
      offtake_heads_assessment = 10, live_weight_cohort_at_slaughter = 400,
      carcass_dressing_fraction = 0.55, bone_free_meat_fraction = 0.75,
      meat_protein_fraction = 1.5
    ),
    "meat_protein_fraction"
  )
})
