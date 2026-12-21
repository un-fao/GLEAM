
cohorts <- c("FB", "FJ", "FS", "FA", "FC", "MB", "MJ", "MS", "MA", "MC")
share_cohorts <- c("FJ", "FS", "FA", "MJ", "MS", "MA")
prop_nondemo_zero <- c(FJ = 0, FS = 0, FA = 0, MJ = 0, MS = 0, MA = 0)

test_that("herd simulation checks its complete inputs and herd-level bounds", {
  cohort <- data.table::data.table(
    herd_id = 1, cohort_short = gleam_cohorts_demographic,
    cohort_duration_days = 365, offtake_rate = 0.1, death_rate = 0.05
  )
  herd <- data.table::data.table(
    herd_id = 1, reproductive_rate = 0.8, offspring_per_reproductive_event = 1,
    birth_fraction_female = 0.5, herd_size_total = 1000,
    prop_nondemo_fem_juv = 0, prop_nondemo_mal_juv = 0
  )
  expect_no_error(validate_run_demographic_herd_module_inputs(cohort, herd))
  for (parameter in c("cohort_duration_days", "offtake_rate", "death_rate")) {
    missing <- cohort[, setdiff(names(cohort), parameter), with = FALSE]
    expect_error(validate_run_demographic_herd_module_inputs(missing, herd), parameter)
  }
  for (parameter in setdiff(names(herd), "herd_id")) {
    missing <- herd[, setdiff(names(herd), parameter), with = FALSE]
    expect_error(validate_run_demographic_herd_module_inputs(cohort, missing), parameter)
  }
  expect_error(run_demographic_herd_module(cohort[cohort_short == "FA"], herd, show_indicator = FALSE), "exactly 6 rows")

  herd[, `:=`(species_short = "CTL", reproductive_rate = 3)]
  expect_no_error(validate_run_demographic_herd_module_inputs(cohort, herd))
  herd[, reproductive_rate := 3.01]
  expect_error(validate_run_demographic_herd_module_inputs(cohort, herd), "reproductive_rate.*out of range")
  herd[, species_short := "PGS"]
  expect_error(validate_run_demographic_herd_module_inputs(cohort, herd), "reproductive_rate.*out of range")
  herd[, reproductive_rate := 3]
  expect_no_error(validate_run_demographic_herd_module_inputs(cohort, herd))

  offspring_caps <- c(BFL = 2, CHK = 1, CML = 2, CTL = 2)
  for (species in names(offspring_caps)) {
    upper_bound <- offspring_caps[[species]]
    herd[, `:=`(species_short = species, offspring_per_reproductive_event = 0.01)]
    expect_no_error(validate_run_demographic_herd_module_inputs(cohort, herd))
    herd[, offspring_per_reproductive_event := upper_bound]
    expect_no_error(validate_run_demographic_herd_module_inputs(cohort, herd))
    herd[, offspring_per_reproductive_event := upper_bound + 0.01]
    expect_error(
      run_demographic_herd_module(cohort, herd, show_indicator = FALSE),
      "offspring_per_reproductive_event.*out of range"
    )
  }
  herd[, `:=`(species_short = "PGS", offspring_per_reproductive_event = 25)]
  expect_no_error(validate_run_demographic_herd_module_inputs(cohort, herd))

  for (parameter in c("prop_nondemo_fem_juv", "prop_nondemo_mal_juv")) {
    herd[, (parameter) := 0.99]
    expect_no_error(validate_run_demographic_herd_module_inputs(cohort, herd))
    herd[, (parameter) := 1]
    expect_error(
      run_demographic_herd_module(cohort, herd, show_indicator = FALSE),
      paste0(parameter, ".*out of range")
    )
    herd[, (parameter) := 0]
  }
})

test_that("herd-wide range checks use the herd ID even when herds are out of order", {
  cohort <- data.table::CJ(herd_id = c("east", "west"), cohort_short = gleam_cohorts_demographic)
  cohort[, `:=`(cohort_duration_days = 365, offtake_rate = 0.1, death_rate = 0.05)]
  herd <- data.table::data.table(
    herd_id = c("west", "east"), reproductive_rate = 0.8, offspring_per_reproductive_event = 1,
    birth_fraction_female = 0.5, herd_size_total = 1000,
    prop_nondemo_fem_juv = c(1, 0), prop_nondemo_mal_juv = 0
  )
  expect_error(
    validate_run_demographic_herd_module_inputs(cohort, herd),
    "prop_nondemo_fem_juv.*herd=west.*out of range"
  )
  herd[herd_id == "west", prop_nondemo_fem_juv := 0]
  herd[herd_id == "east", birth_fraction_female := 1.1]
  expect_error(
    validate_run_demographic_herd_module_inputs(cohort, herd),
    "birth_fraction_female.*herd=east.*out of range"
  )
  herd[herd_id == "east", birth_fraction_female := 0.5]
  herd[herd_id == "east", herd_size_total := 0]
  expect_error(
    validate_run_demographic_herd_module_inputs(cohort, herd),
    "herd_size_total.*herd=east.*out of range"
  )
  expect_error(
    validate_run_all_herd_module_inputs(cohort, herd, FALSE, TRUE),
    "herd_size_total.*herd=east.*out of range"
  )
})

# ---- test calc_fecundity_rates ----
test_that("calc_fecundity_rates returns expected output", {
  res <- calc_fecundity_rates(
    reproductive_rate = 0.8,
    offspring_per_reproductive_event = 2,
    birth_fraction_female = 0.5
  )

  expect_type(res, "list")
  expect_named(res, c("fecundity_female", "fecundity_male"))
  expect_equal(res$fecundity_female, 0.8 * 2 * 0.5 / 365)
  expect_equal(res$fecundity_male, 0.8 * 2 * 0.5 / 365)  # symmetrical case
})

# ---- test calc_transition_probabilities ----
test_that("calc_transition_probabilities returns named list with correct lengths", {
  dur <- setNames(rep(365, 6), share_cohorts)
  off <- setNames(rep(0.1, 6), share_cohorts)
  death <- setNames(rep(0.05, 6), share_cohorts)

  res <- calc_transition_probabilities(
    cohort_duration_days = dur,
    offtake_rate = off,
    death_rate = death
  )

  expect_type(res, "list")
  expect_named(res, c(
    "hazard_death", "hazard_offtake", "probability_death",
    "probability_offtake", "probability_survival", "probability_growth"
  ))
  expect_length(res$hazard_death, 6)
  expect_length(res$probability_death, 10)
})

test_that("cohort durations use the shared two-day minimum", {
  duration <- c(FJ = 2, FS = 2, FA = 8000, MJ = 2, MS = 2, MA = 365)
  offtake <- setNames(rep(0.1, 6), share_cohorts)
  death <- setNames(rep(0.05, 6), share_cohorts)

  expect_error(calc_transition_probabilities(replace(duration, "FJ", 1.5), offtake, death),
               "\\[FJ\\].*out of range")
  expect_error(calc_transition_probabilities(replace(duration, "FS", 1.5), offtake, death),
               "\\[FS\\].*out of range")
  expect_no_error(calc_transition_probabilities(duration, offtake, death))
})

# ---- test calc_steady_state_structure ----
test_that("calc_steady_state_structure converges and returns valid structure", {
  fec <- calc_fecundity_rates(0.8, 2, 0.5)
  trans <- calc_transition_probabilities(
    cohort_duration_days = setNames(rep(365, 6), share_cohorts),
    offtake_rate = setNames(rep(0.1, 6), share_cohorts),
    death_rate = setNames(rep(0.05, 6), share_cohorts)
  )

  result <- calc_steady_state_structure(
    fecundity_female = fec$fecundity_female,
    fecundity_male = fec$fecundity_male,
    probability_death = setNames(trans$probability_death, cohorts),
    probability_offtake = setNames(trans$probability_offtake, cohorts),
    probability_growth = setNames(trans$probability_growth, cohorts),
    proportion_nondemographic = prop_nondemo_zero
  )

  expect_named(
    result,
    c(
      "days_herd_simulation",
      "herd_structure",
      "cohort_share",
      "growth_rate_herd",
      "size_unscaled"
    )
  )
  expect_true(result$days_herd_simulation >= 365)
  expect_true(result$days_herd_simulation <= 30 * 365)
  expect_equal(sum(result$herd_structure), 1, tolerance = 1e-6)
})

test_that("the simulation stops when every cohort share is within the tolerance of its value a year earlier", {
  start <- c(FJ = 100, FS = 0, FA = 100, MJ = 0, MS = 0, MA = 0)
  no_outflow <- setNames(numeric(length(cohorts)), cohorts)
  deaths <- no_outflow
  deaths["FJ"] <- 0.001
  # Closed form: one newborn a day, juveniles lose 0.1% a day, adults constant.
  juvenile_stock <- 1000 - 900 * 0.999^(0:20000)
  juvenile_share <- (juvenile_stock + 1) / (juvenile_stock + 101)
  yearly_change <- abs(juvenile_share[-(1:365)] - head(juvenile_share, -365))

  for (tolerance in c(0.001, 0.0001)) {
    result <- calc_steady_state_structure(
      initial_herd_structure = start,
      cohort_share_tolerance = tolerance,
      fecundity_female = 0.01,
      fecundity_male = 0,
      probability_death = deaths,
      probability_offtake = no_outflow,
      probability_growth = no_outflow,
      proportion_nondemographic = prop_nondemo_zero
    )
    expected_day <- 365 + which(yearly_change <= tolerance)[1] - 1
    expect_equal(result$days_herd_simulation, expected_day)
    expect_equal(result$cohort_share[["FJ"]], juvenile_share[expected_day + 1])
    expect_equal(result$size_unscaled[["FJ"]], juvenile_stock[expected_day + 1] + 1)
  }
})

test_that("the simulation never stops before a full year has been simulated", {
  no_outflow <- setNames(numeric(length(cohorts)), cohorts)
  result <- calc_steady_state_structure(
    initial_herd_structure = c(FJ = 0, FS = 0, FA = 100, MJ = 0, MS = 0, MA = 0),
    fecundity_female = 0,
    fecundity_male = 0,
    probability_death = no_outflow,
    probability_offtake = no_outflow,
    probability_growth = no_outflow,
    proportion_nondemographic = prop_nondemo_zero
  )

  expect_equal(result$days_herd_simulation, 365)
  expect_equal(result$cohort_share[["FA"]], 1)
})

# Synthetic near-stable herd: round-number rates, most male calves sold young.
near_stable_herd <- function(adult_male_offtake = 0.3, adult_female_offtake = 0.2, reproductive_rate = 0.85) {
  fec <- calc_fecundity_rates(reproductive_rate, 1, 0.5)
  trans <- calc_transition_probabilities(
    cohort_duration_days = c(FJ = 365, FS = 365, FA = 2190, MJ = 365, MS = 365, MA = 1460),
    offtake_rate = c(FJ = 0.05, FS = 0.05, FA = adult_female_offtake, MJ = 0.9, MS = 0.5, MA = adult_male_offtake),
    death_rate = c(FJ = 0.08, FS = 0.03, FA = 0.03, MJ = 0.08, MS = 0.03, MA = 0.03)
  )
  list(
    fecundity_female = fec$fecundity_female,
    fecundity_male = fec$fecundity_male,
    probability_death = setNames(trans$probability_death, cohorts),
    probability_offtake = setNames(trans$probability_offtake, cohorts),
    probability_growth = setNames(trans$probability_growth, cohorts),
    proportion_nondemographic = prop_nondemo_zero
  )
}

test_that("the settled structure does not depend on the starting population", {
  inputs <- near_stable_herd()
  starts <- list(
    c(FJ = 100, FS = 50, FA = 30, MJ = 100, MS = 50, MA = 0),
    c(FJ = 100, FS = 50, FA = 30, MJ = 100, MS = 50, MA = 30),
    c(FJ = 10, FS = 10, FA = 200, MJ = 10, MS = 10, MA = 100)
  )
  results <- lapply(starts, function(start) {
    expect_no_warning(
      result <- do.call(calc_steady_state_structure, c(list(initial_herd_structure = start), inputs))
    )
    result
  })

  for (result in results[-1]) {
    expect_true(all(abs(result$cohort_share - results[[1]]$cohort_share) <= 0.01))
    expect_true(abs(result$growth_rate_herd - results[[1]]$growth_rate_herd) <= 0.003)
  }
})

test_that("the returned structure is still within the tolerance a year later", {
  inputs <- near_stable_herd()
  first <- do.call(calc_steady_state_structure, inputs)
  # Restarting from the returned stock is not the identical state (newborns are re-created
  # from the adult females), so the comparison allows the tolerance, not exact equality.
  later <- do.call(
    calc_steady_state_structure,
    c(list(initial_herd_structure = first$size_unscaled), inputs)
  )

  expect_true(later$days_herd_simulation <= 2 * 365)
  expect_true(all(abs(later$cohort_share - first$cohort_share) <= 0.001))
  expect_true(abs(later$growth_rate_herd - first$growth_rate_herd) <= 0.003)
})

test_that("a herd whose adult males outlast the breeding herd stops with a warning", {
  # The breeding herd shrinks about 30% a year while adult males leave at about 2% a year.
  inputs <- near_stable_herd(adult_male_offtake = 0, adult_female_offtake = 0.5, reproductive_rate = 0.3)
  inputs$probability_death[["MA"]] <- 0.00005
  inputs$probability_growth[["MA"]] <- 0
  start <- c(FJ = 100, FS = 50, FA = 30, MJ = 100, MS = 50, MA = 30)

  male_warning <- expect_warning(
    result <- do.call(calc_steady_state_structure, c(list(initial_herd_structure = start), inputs)),
    "male cohort shares may continue to change"
  )
  expect_match(conditionMessage(male_warning), paste("simulated day", result$days_herd_simulation))
  expect_match(conditionMessage(male_warning), "initial animal counts")
  expect_true(result$days_herd_simulation < 100 * 365)
  expect_equal(sum(result$cohort_share), 1)
  female_share <- result$cohort_share[c("FJ", "FS", "FA")] / sum(result$cohort_share[c("FJ", "FS", "FA")])
  expect_true(all(is.finite(female_share)))
})

test_that("a tighter tolerance brings the result closer to the settled structure", {
  inputs <- near_stable_herd()
  settled <- do.call(calc_steady_state_structure, c(list(cohort_share_tolerance = 1e-9), inputs))
  default <- do.call(calc_steady_state_structure, inputs)
  tighter <- do.call(calc_steady_state_structure, c(list(cohort_share_tolerance = 1e-5), inputs))

  gap <- function(result) max(abs(result$cohort_share - settled$cohort_share))
  expect_true(tighter$days_herd_simulation > default$days_herd_simulation)
  expect_true(gap(tighter) < gap(default))
  expect_true(gap(default) < 0.01)
})

test_that("the simulation stops with a warning at the 100-year limit", {
  # Rates so low that the structure is still moving after 100 years.
  rate <- 2e-5
  no_outflow <- setNames(numeric(length(cohorts)), cohorts)
  expect_warning(
    result <- calc_steady_state_structure(
      cohort_share_tolerance = 1e-12,
      fecundity_female = 2 * rate,
      fecundity_male = 2 * rate,
      probability_death = replace(no_outflow, c("FA", "MA"), rate),
      probability_offtake = no_outflow,
      probability_growth = replace(no_outflow, c("FJ", "FS", "MJ", "MS"), rate),
      proportion_nondemographic = prop_nondemo_zero
    ),
    "did not stabilise after 100 simulated years"
  )
  expect_equal(result$days_herd_simulation, 100 * 365)
  expect_equal(sum(result$cohort_share), 1)
})

test_that("small male cohorts that empty quickly do not trigger the warning", {
  inputs <- near_stable_herd()
  inputs$proportion_nondemographic[["MJ"]] <- 0.99
  expect_no_warning(result <- do.call(calc_steady_state_structure, inputs))
  expect_true(result$cohort_share[["MA"]] < 0.02)
})

test_that("empty male cohorts do not trigger the warning", {
  inputs <- near_stable_herd()
  inputs$fecundity_male <- 0
  start <- c(FJ = 100, FS = 50, FA = 30, MJ = 0, MS = 0, MA = 0)
  expect_no_warning(
    result <- do.call(calc_steady_state_structure, c(list(initial_herd_structure = start), inputs))
  )
  expect_equal(unname(result$cohort_share[c("MJ", "MS", "MA")]), c(0, 0, 0))
})

test_that("a herd without females runs to a result", {
  inputs <- near_stable_herd()
  start <- c(FJ = 0, FS = 0, FA = 0, MJ = 100, MS = 50, MA = 30)
  expect_no_warning(
    result <- do.call(calc_steady_state_structure, c(list(initial_herd_structure = start), inputs))
  )
  expect_true(result$days_herd_simulation < 100 * 365)
  expect_equal(sum(result$cohort_share), 1)
  expect_equal(unname(result$cohort_share[c("FJ", "FS", "FA")]), c(0, 0, 0))
})

test_that("daily transition errors identify the input and cohort", {
  no_outflow <- setNames(numeric(length(cohorts)), cohorts)
  inputs <- list(
    initial_herd_structure = c(FJ = 10, FS = 0, FA = 10, MJ = 0, MS = 0, MA = 0),
    fecundity_female = 0,
    fecundity_male = 0,
    probability_death = replace(no_outflow, "FJ", 0.6),
    probability_offtake = replace(no_outflow, "FJ", 0.5),
    probability_growth = no_outflow,
    proportion_nondemographic = prop_nondemo_zero
  )
  expect_error(do.call(calc_steady_state_structure, inputs), "FJ = 110%")

  inputs$probability_death[["FJ"]] <- 0.9
  inputs$probability_offtake[["FJ"]] <- 0.1
  result <- do.call(calc_steady_state_structure, inputs)
  expect_equal(result$cohort_share[["FJ"]], 0)

  inputs$probability_growth[["FJ"]] <- 1.1
  expect_error(do.call(calc_steady_state_structure, inputs), "probability_growth.*between 0 and 1.*FJ")
})

# ---- test calc_projected_population_size ----
test_that("calc_projected_population_size runs and returns list with expected elements", {
  fec <- calc_fecundity_rates(
    0.8, 2, 0.5
  )
  trans <- calc_transition_probabilities(
    cohort_duration_days = setNames(rep(365, 6), share_cohorts),
    offtake_rate = setNames(rep(0.1, 6), share_cohorts),
    death_rate = setNames(rep(0.05, 6), share_cohorts)
  )

  cohorts <- c("FB", "FJ", "FS", "FA", "FC", "MB", "MJ", "MS", "MA", "MC")

  steady <- calc_steady_state_structure(
    initial_herd_structure = c(
      FJ = 100, FS = 50, FA = 30,
      MJ = 100, MS = 50, MA = 30
    ),
    cohort_share_tolerance = 0.001,
    fecundity_female = fec$fecundity_female,
    fecundity_male = fec$fecundity_male,
    probability_death = setNames(trans$probability_death, cohorts),
    probability_offtake = setNames(trans$probability_offtake, cohorts),
    probability_growth = setNames(trans$probability_growth, cohorts),
    proportion_nondemographic = prop_nondemo_zero
  )

  res <- calc_projected_population_size(
    herd_size_total = 1000,
    fecundity_female = fec$fecundity_female,
    fecundity_male = fec$fecundity_male,
    probability_death = setNames(trans$probability_death, cohorts),
    probability_offtake = setNames(trans$probability_offtake, cohorts),
    probability_growth = setNames(trans$probability_growth, cohorts),
    growth_rate_herd = steady$growth_rate_herd,
    herd_structure = steady$herd_structure,
    cohort_share = steady$cohort_share,
    proportion_nondemographic = prop_nondemo_zero
  )

  expect_named(
    res,
    c(
      "cohort_stock_start",
      "cohort_stock_end_projected",
      "cohort_stock_end_exact_simulated",
      "cohort_stock_average",
      "cohort_stock_annual_nondemographic",
      "cohort_offtake_heads"
    )
  )
  expect_length(res$cohort_stock_start, 6)
})

# ---- test calc_summary_offtake ----
test_that("calc_summary_offtake returns all expected components", {
  res <- calc_summary_offtake(
    cohort_stock_start = setNames(rep(100, 6), share_cohorts),
    cohort_stock_end_projected = setNames(rep(105, 6), share_cohorts),
    cohort_stock_average = setNames(rep(102, 6), share_cohorts),
    cohort_offtake_heads = setNames(rep(0.01, 10), cohorts),
    simulation_duration = 200
  )

  expect_named(res, c(
    "stock_variation_heads",
    "offtake_heads",
    "offtake_heads_assessment",
    "offtake_rate_to_stock_start",
    "offtake_rate_to_stock_average",
    "offtake_stock_variation_heads",
    "offtake_stock_plus_variation_rate_to_stock_start",
    "offtake_stock_plus_variation_rate_to_stock_average"
  ))
  expect_length(res$offtake_heads, 6)
})

# Herd module and rescaling integration tests

herd_module_test_inputs <- function(herd_ids = 9L) {
  path <- system.file("extdata/run_gleam_examples", package = "gleam")
  read_example <- function(name) {
    data <- data.table::fread(file.path(path, name))
    data <- data[data$herd_id %in% herd_ids]
    data
  }

  list(
    cohort_level_data = read_example("master_chrt_lvl_no_structure_mixed_data.csv"),
    herd_level_data = read_example("master_hrd_lvl_mixed_data.csv")
  )
}

test_that("non-demographic-only long cycles rescale stock and offtake per supplied herd", {
  cohort <- data.table::data.table(
    herd_id = rep(c(1L, 2L), each = 2), cohort_short = "FN",
    nondemo_productive_phase_id = rep(c(1, 2), 2),
    cohort_duration_days = c(400, 50, 365, 50), death_rate = 0
  )
  herd <- data.table::data.table(
    herd_id = c(1L, 2L), herd_size_total = c(100, 50),
    cohort_stock_fem_annual_nondemo = c(100, 200),
    cohort_stock_mal_annual_nondemo = 0, rest_between_nondemo_cycles_duration = 0
  )
  result <- suppressMessages(run_all_herd_module(
    cohort, herd, run_demographic = FALSE, run_nondemographic = TRUE,
    simulation_duration = 182.5
  ))$cohort_level_results
  expect_equal(nrow(result), 4L)
  expect_equal(result[herd_id == 1, cohort_stock_size], 100 * c(400, 50) / 450)
  expect_equal(result[herd_id == 2, cohort_stock_size], 50 * c(365, 50) / 415)
  expect_equal(result[, sum(cohort_stock_size), by = herd_id]$V1, c(100, 50))
  expect_equal(result[herd_id == 1, offtake_heads], c(0, 100 * 365 / 450))
  expect_equal(result[herd_id == 2, offtake_heads], c(0, 50 * 365 / 415))
  expect_equal(result$offtake_heads_assessment, result$offtake_heads / 2)
  expect_true(all(is.finite(result$cohort_stock_size)))

  herd[, herd_size_total := NULL]
  unscaled <- suppressMessages(run_all_herd_module(
    cohort, herd, run_demographic = FALSE, run_nondemographic = TRUE
  ))$cohort_level_results
  expect_equal(unscaled[herd_id == 1, cohort_stock_size], 100 * c(400, 50) / 365)
  expect_equal(unscaled[herd_id == 1, offtake_heads], c(0, 100))
})

test_that("rescale_x_to_y preserves proportions and reaches the target total", {
  result <- rescale_x_to_y(c(20, 30, 50), 100, 250)

  expect_equal(result, c(50, 75, 125))
  expect_equal(sum(result), 250)
})

test_that("rescale_x_to_y keeps zero stocks finite and supports row-specific references", {
  result <- rescale_x_to_y(c(0, 4, 6), c(0, 8, 12), c(100, 80, 240))

  expect_equal(result, c(0, 40, 120))
  expect_true(all(is.finite(result)))
})

test_that("demographic simulation without diversion preserves the herd population", {
  data <- herd_module_test_inputs()
  cohort <- data$cohort_level_data[!cohort_short %in% c("FN", "MN")]
  herd <- data$herd_level_data
  herd[, `:=`(prop_nondemo_fem_juv = 0, prop_nondemo_mal_juv = 0)]

  result <- run_demographic_herd_module(cohort, herd, show_indicator = FALSE)
  output <- result$cohort_level_results

  expect_setequal(output$cohort_short, c("FA", "FJ", "FS", "MA", "MJ", "MS"))
  expect_equal(sum(output$cohort_stock_size_scaled), herd$herd_size_total)
  expect_true(all(is.finite(output$cohort_stock_size_unscaled)))
  expect_true(all(output$cohort_stock_size_unscaled > 0))
  expect_equal(output$cohort_stock_annual_nondemographic, rep(0, 6))
  expect_true(is.finite(result$herd_level_results$growth_rate_herd))
})

test_that("demographic simulation reports juvenile diversion and scales the assessment period", {
  data <- herd_module_test_inputs()
  cohort <- data$cohort_level_data[!cohort_short %in% c("FN", "MN")]

  annual <- run_demographic_herd_module(cohort, data$herd_level_data, show_indicator = FALSE)
  half_year <- run_demographic_herd_module(
    cohort, data$herd_level_data, simulation_duration = 182.5, show_indicator = FALSE
  )
  output <- annual$cohort_level_results

  expect_true(all(output[cohort_short %in% c("FJ", "MJ"), cohort_stock_annual_nondemographic] > 0))
  expect_equal(output[!cohort_short %in% c("FJ", "MJ"), cohort_stock_annual_nondemographic], rep(0, 4))
  expect_equal(half_year$cohort_level_results$cohort_stock_size_scaled, output$cohort_stock_size_scaled)
  expect_equal(half_year$cohort_level_results$offtake_heads_scaled, output$offtake_heads_scaled)
  expect_equal(
    half_year$cohort_level_results$offtake_heads_assessment_scaled,
    output$offtake_heads_assessment_scaled / 2
  )
})

test_that("demographic-only runs warn before excluding non-demographic rows", {
  data <- herd_module_test_inputs()

  expect_warning(
    result <- suppressMessages(run_all_herd_module(
      data$cohort_level_data, data$herd_level_data,
      run_demographic = TRUE, run_nondemographic = FALSE
    )),
    "are ignored because"
  )

  expect_setequal(result$cohort_level_results$cohort_short, c("FA", "FJ", "FS", "MA", "MJ", "MS"))
  expect_equal(sum(result$cohort_level_results$cohort_stock_size), data$herd_level_data$herd_size_total)
})

test_that("non-demographic-only runs use caller inputs rather than inherited workspace data", {
  cohort <- data.table::data.table(
    herd_id = 1L, cohort_short = c("FN", "MN"),
    nondemo_productive_phase_id = 1, cohort_duration_days = 365, death_rate = 0
  )
  herd <- data.table::data.table(
    herd_id = 1L, cohort_stock_fem_annual_nondemo = 100,
    cohort_stock_mal_annual_nondemo = 200, rest_between_nondemo_cycles_duration = 0
  )
  stray <- data.table::copy(herd)
  stray[, `:=`(cohort_stock_fem_annual_nondemo = 1000, cohort_stock_mal_annual_nondemo = 2000)]
  runner <- run_all_herd_module
  environment(runner) <- list2env(
    list(herd_level_data_nondemo = stray), parent = environment(run_all_herd_module)
  )

  expected <- suppressMessages(run_all_herd_module(
    cohort, herd, run_demographic = FALSE, run_nondemographic = TRUE
  ))
  actual <- suppressMessages(runner(
    cohort, herd, run_demographic = FALSE, run_nondemographic = TRUE
  ))

  expect_equal(actual, expected)
  expect_equal(actual$cohort_level_results$cohort_stock_size, c(100, 200))
  expect_equal(actual$cohort_level_results$offtake_heads_assessment, c(100, 200))
})

test_that("mixed herd runs connect juvenile diversion to non-demographic entrants", {
  data <- herd_module_test_inputs()
  demographic <- run_demographic_herd_module(
    data$cohort_level_data[!cohort_short %in% c("FN", "MN")],
    data$herd_level_data, show_indicator = FALSE
  )
  result <- suppressMessages(run_all_herd_module(
    data$cohort_level_data, data$herd_level_data,
    run_demographic = TRUE, run_nondemographic = TRUE
  ))
  output <- result$cohort_level_results

  expect_equal(nrow(output), 10L)
  expect_true(all(output[cohort_short %in% c("FN", "MN"), cohort_stock_size] > 0))
  expect_equal(sum(output$cohort_stock_size), data$herd_level_data$herd_size_total)
  expect_equal(
    result$herd_level_results$cohort_stock_fem_annual_nondemo,
    demographic$cohort_level_results[cohort_short == "FJ", cohort_stock_annual_nondemographic]
  )
  expect_equal(
    result$herd_level_results$cohort_stock_mal_annual_nondemo,
    demographic$cohort_level_results[cohort_short == "MJ", cohort_stock_annual_nondemographic]
  )
})

test_that("the combined herd validator accepts all three supported modes", {
  data <- herd_module_test_inputs()
  cohort <- data$cohort_level_data
  herd <- data$herd_level_data

  expect_no_warning(validate_run_all_herd_module_inputs(
    cohort[!cohort_short %in% c("FN", "MN")], herd, TRUE, FALSE
  ))
  expect_no_warning(validate_run_all_herd_module_inputs(
    cohort[cohort_short %in% c("FN", "MN")], herd, FALSE, TRUE
  ))
  expect_no_warning(validate_run_all_herd_module_inputs(cohort, herd, TRUE, TRUE))
})

test_that("the combined herd validator rejects invalid mode flags and missing demographic rows", {
  data <- herd_module_test_inputs()
  cohort <- data$cohort_level_data
  herd <- data$herd_level_data

  for (flag in list(NA, "TRUE", c(TRUE, FALSE))) {
    expect_error(validate_run_all_herd_module_inputs(cohort, herd, flag, TRUE), "single logical")
    expect_error(validate_run_all_herd_module_inputs(cohort, herd, TRUE, flag), "single logical")
  }
  expect_error(validate_run_all_herd_module_inputs(cohort, herd, FALSE, FALSE), "At least one")
  expect_error(validate_run_all_herd_module_inputs(
    cohort[cohort_short %in% c("FN", "MN")], herd, TRUE, TRUE
  ), "requires demographic rows")
  expect_error(validate_run_all_herd_module_inputs(NULL, herd, TRUE, FALSE), "must be provided")
})

test_that("the combined herd validator warns when selected modes omit or lack non-demographic rows", {
  data <- herd_module_test_inputs()

  expect_warning(validate_run_all_herd_module_inputs(
    data$cohort_level_data, data$herd_level_data, TRUE, FALSE
  ), "are ignored because")
  expect_warning(validate_run_all_herd_module_inputs(
    data$cohort_level_data[!cohort_short %in% c("FN", "MN")], data$herd_level_data, TRUE, TRUE
  ), "no non-demographic rows")
})
