# ---- test calc_nitrogen_intake ----
test_that("calc_nitrogen_intake produces expected results", {
  expect_equal(calc_nitrogen_intake(10, 0.03), 0.3)
  expect_equal(calc_nitrogen_intake(0, 0.03), 0)
  expect_equal(calc_nitrogen_intake(5, 0), 0)
  expect_equal(calc_nitrogen_intake(2.5, 0.04), 0.1)
  expect_equal(calc_nitrogen_intake(8, 0.1), 0.8) # upper bound
})

test_that("nitrogen calculations reject infinite intake", {
  expect_error(calc_nitrogen_intake(Inf, 0), "ration_intake.*out of range")
  expect_error(calc_nitrogen_excretion("CTL", Inf, 0), "nitrogen_intake.*out of range")
})

# ---- test calc_nitrogen_retention (cattle) ----
test_that("retention for cattle: milk + growth add up correctly", {
  # milk_protein_fraction is kg protein/kg milk (0-1); 0.032 = 3.2%
  base <- calc_nitrogen_retention(
    "CTL", "FA",
    milk_protein_fraction = 0.032, milk_yield_day = 20,
    daily_weight_gain = 0, fibre_yield_year = 0,
    offspring_per_reproductive_event = 1, reproductive_rate = 1,
    lactating_females_fraction = 1
  )
  with_growth <- calc_nitrogen_retention(
    "CTL", "FA",
    milk_protein_fraction = 0.032, milk_yield_day = 20,
    daily_weight_gain = 0.5, fibre_yield_year = 0,
    offspring_per_reproductive_event = 1, reproductive_rate = 1,
    lactating_females_fraction = 1
  )
  expect_equal(with_growth - base, 0.5 * 0.0326, tolerance = 1e-12)

  none <- calc_nitrogen_retention(
    "CTL", "FA",
    milk_protein_fraction = 0.032, milk_yield_day = 0,
    daily_weight_gain = 0, fibre_yield_year = 0,
    offspring_per_reproductive_event = 1, reproductive_rate = 1,
    lactating_females_fraction = 0
  )
  expect_equal(base - none, 20 * (0.032 / 6.25), tolerance = 1e-12)
  expect_gt(base, 0)
})

test_that("nitrogen retained in milk matches the milk produced by the cohort", {
  for (species in gleam_species_milk_producers) {
    for (lactating in c(0, 0.4, 1)) {
      milk_yield <- if (lactating > 0) 10 else 0
      retention <- calc_nitrogen_retention(
        species, "FA",
        milk_protein_fraction = 0.032, milk_yield_day = milk_yield,
        daily_weight_gain = 0, fibre_yield_year = 0,
        lactating_females_fraction = lactating
      )
      milk_protein <- calc_milk_production(
        species, "FA",
        milk_yield_day = milk_yield, simulation_duration = 365, cohort_stock_size = 50,
        lactating_females_fraction = lactating, milk_protein_fraction = 0.032,
        milk_fat_fraction = 0.04, milk_lactose_fraction = 0.048,
        milk_protein_fraction_standard = 0.033, milk_fat_fraction_standard = 0.04,
        milk_lactose_fraction_standard = 0.048
      )$milk_production_protein_cohort
      expect_equal(retention * 365 * 50, milk_protein / 6.25)
    }
  }
  expect_error(calc_nitrogen_retention(
    "CTL", "FA", milk_protein_fraction = 0.032, milk_yield_day = 20, daily_weight_gain = 0
  ), "lactating_females_fraction")
})

test_that("the lactating fraction scales only milk nitrogen in the example herds", {
  path <- system.file("extdata/run_modules_examples", package = "gleam")
  cohorts <- data.table::fread(file.path(path, "nitrogen_balance_input_chrt_data.csv"))
  herds <- data.table::fread(file.path(path, "nitrogen_balance_input_hrd_data.csv"))
  result <- run_nitrogen_balance_module(cohorts, herds, show_indicator = FALSE)
  adults <- merge(result[cohort_short == "FA"], herds, by = "herd_id")
  adults <- adults[species_short %in% gleam_species_milk_producers]
  expect_setequal(
    adults[lactating_females_fraction > 0, species_short],
    gleam_species_milk_producers
  )

  # Adult females in these herds retain nitrogen in milk and fibre only.
  milk_n <- with(adults,
    milk_yield_day * lactating_females_fraction * milk_protein_fraction / 6.25
  )
  fibre_n <- adults$fibre_yield_year * 0.134 / 365
  expect_equal(adults$nitrogen_retention, milk_n + fibre_n)
})

# ---- test calc_nitrogen_retention (goats) ----
test_that("retention for goats includes fibre component", {
  base <- calc_nitrogen_retention(
    "GTS", "FA",
    milk_protein_fraction = 0.032, milk_yield_day = 0,
    daily_weight_gain = 0, fibre_yield_year = 0,
    offspring_per_reproductive_event = 1, reproductive_rate = 1,
    lactating_females_fraction = 0
  )
  with_fibre <- calc_nitrogen_retention(
    "GTS", "FA",
    milk_protein_fraction = 0.032, milk_yield_day = 0,
    daily_weight_gain = 0, fibre_yield_year = 10,
    offspring_per_reproductive_event = 1, reproductive_rate = 1,
    lactating_females_fraction = 0
  )
  expect_equal(with_fibre - base, (10 / 365) * 0.134, tolerance = 1e-12)
})

# ---- test calc_nitrogen_retention (sheep) ----
test_that("retention for sheep with only fibre is positive", {
  val <- calc_nitrogen_retention(
    "SHP", "FA",
    milk_protein_fraction = 0.032, milk_yield_day = 0,
    daily_weight_gain = NA_real_, fibre_yield_year = 20,
    offspring_per_reproductive_event = 1, reproductive_rate = 1,
    lactating_females_fraction = 0
  )
  expect_gt(val, 0)
})

# ---- test calc_nitrogen_retention (pigs FA) ----
test_that("retention for pigs FA cohort matches reproductive formula", {
  val <- calc_nitrogen_retention(
    "PGS", "FA",
    offspring_per_reproductive_event = 10, reproductive_rate = 2,
    live_weight_at_weaning = 30, live_weight_at_birth = 1
  )

  expected <- (
    (0.025 * 10 * 2 * (30 - 1) / 0.98) +
      (0.025 * 10 * 2 * 1)
  ) / 365

  expect_equal(val, expected, tolerance = 1e-12)
})

# ---- test calc_nitrogen_retention (pigs FS) ----
test_that("retention for pigs FS cohort matches reproductive formula", {
  val <- calc_nitrogen_retention(
    "PGS", "FS",
    daily_weight_gain = 0.5,
    offspring_per_reproductive_event = 12, reproductive_rate = 2.2,
    live_weight_at_weaning = 20, live_weight_at_birth = 1,
    pregnancy_duration = 115, cohort_duration_days = 200
  )

  expected <- 0.025 * 0.5 +
    (0.025 * 12 * (115 / 200) * 1 / 0.806) / 365

  expect_equal(val, expected, tolerance = 1e-12)
})

# ---- test calc_nitrogen_retention (pigs growers) ----
test_that("retention for pigs growers matches 0.025*daily_weight_gain", {
  val <- calc_nitrogen_retention(
    "PGS", "MS",
    daily_weight_gain = 0.8
  )
  expect_equal(val, 0.025 * 0.8, tolerance = 1e-12)
})

test_that("retention for chickens includes growth and egg deposition", {
  val <- calc_nitrogen_retention(
    "CHK", "FA",
    daily_weight_gain = 0.01,
    reproductive_rate = 120,
    egg_human_consumption_yield = 365,
    egg_average_weight = 0.06,
    is_egg_producing = TRUE
  )

  egg_mass <- ((365 / 365) + (120 / 365)) * 0.06
  expected <- 0.01 * 0.032 + egg_mass * 0.02
  expect_equal(val, expected, tolerance = 1e-12)
})

test_that("retention for egg-producing chicken FN includes food eggs only", {
  val <- calc_nitrogen_retention(
    "CHK", "FN",
    nondemo_productive_phase_id = 2,
    daily_weight_gain = 0.01,
    reproductive_rate = 120,
    egg_human_consumption_yield = 365,
    egg_average_weight = 0.06,
    is_egg_producing = TRUE
  )

  egg_mass <- (365 / 365) * 0.06
  expected <- 0.01 * 0.032 + egg_mass * 0.02
  expect_equal(val, expected, tolerance = 1e-12)
})

test_that("chicken FA retains nitrogen in reproductive eggs without food eggs", {
  args <- list(
    species_short = "CHK", cohort_short = "FA", daily_weight_gain = 0,
    egg_average_weight = 0.06, reproductive_rate = 365,
    is_egg_producing = FALSE
  )
  expect_equal(do.call(calc_nitrogen_retention, args), 0.0012)
  expect_equal(do.call(calc_nitrogen_retention,
    c(args, list(egg_human_consumption_yield = 365))
  ), 0.0012)
  expect_error(do.call(calc_nitrogen_retention,
    modifyList(args, list(reproductive_rate = NA_real_))
  ), "reproductive_rate")
  expect_error(do.call(calc_nitrogen_retention,
    modifyList(args, list(egg_average_weight = 0))
  ), "egg_average_weight")
})

test_that("chicken FN nitrogen retention does not need reproductive egg inputs", {
  expect_equal(calc_nitrogen_retention(
    species_short = "CHK", cohort_short = "FN", daily_weight_gain = 0,
    nondemo_productive_phase_id = 2, is_egg_producing = TRUE,
    egg_human_consumption_yield = 365, egg_average_weight = 0.06
  ), 0.0012)
  expect_equal(calc_nitrogen_retention(
    species_short = "CHK", cohort_short = "FN", daily_weight_gain = 0.01,
    nondemo_productive_phase_id = 1, is_egg_producing = FALSE
  ), 0.00032)
})

# ---- test calc_nitrogen_excretion ----
test_that("excretion subtracts intake and retention", {
  expect_equal(calc_nitrogen_excretion("CTL", 0.5, 0.2), 0.3)
  expect_equal(calc_nitrogen_excretion("PGS", 0.4, 0.1), 0.3)
})

test_that("excretion handles zero retention and errors when intake < retention", {
  expect_equal(calc_nitrogen_excretion("CTL", 0.5, 0), 0.5)
  expect_error(
    calc_nitrogen_excretion("CTL", 0, 0.2),
    "nitrogen_intake.*must be greater than or equal to.*nitrogen_retention"
  )
})
