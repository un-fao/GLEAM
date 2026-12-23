# Use IDs unrelated to row positions, including a valid herd in each input.
expect_west_error <- function(expr, pattern) {
  error <- expect_error(expr, pattern)
  message <- conditionMessage(error)
  expect_match(message, "herd=west", fixed = TRUE)
  expect_false(grepl("herd=east", message, fixed = TRUE))
  invisible(message)
}

test_that("structural and scalar weight errors identify the affected herd", {
  cohorts <- data.table::data.table(
    herd_id = c("east", "west"), species_short = "CTL", cohort_short = c("MA", "FA"),
    cohort_duration_days = 100, offtake_rate = 0.1
  )
  herds <- data.table::data.table(
    herd_id = c("west", "east"), live_weight_male_adult = c(NA_real_, 600),
    live_weight_female_adult = c(500, NA_real_)
  )
  run <- function(rows = cohorts, inputs = herds) run_weights_module(rows, inputs, FALSE)
  expect_west_error(run(cohorts[2L], herds[0L]), "at least one row")
  expect_west_error(run(cohorts[2L], herds[1L, !"herd_id"]), "Missing required columns")
  expect_west_error(run(rbind(cohorts, cohorts[2L])), "must be unique")
  expect_west_error(run(inputs = herds[, !"live_weight_female_adult"]), "Missing required columns")
  cohorts[2L, species_short := "UNKNOWN"]
  expect_west_error(run(), "Invalid.*species_short")
  cohorts[2L, `:=`(species_short = "CTL", cohort_short = "UNKNOWN")]
  expect_west_error(run(), "Invalid.*cohort_short")
  cohorts[2L, `:=`(cohort_short = "FA", offtake_rate = 1)]
  expect_west_error(run(), "offtake_rate")
  cohorts[2L, offtake_rate := 0.1]
  herds[1L, live_weight_female_adult := NA_real_]
  expect_west_error(run(), "Missing required weight inputs")
  # A standalone calculation must not inherit context from the previous failure.
  error <- expect_error(calc_avg_weights("FA", 500, 500, 500, 1), "offtake_rate")
  expect_false(grepl("herd=", conditionMessage(error), fixed = TRUE))
})

test_that("required values and species mismatches follow the matching rows", {
  cohorts <- data.table::data.table(
    herd_id = c("east", "west"), species_short = "CTL", cohort_short = c("MA", "FA")
  )
  herds <- data.table::data.table(herd_id = c("west", "east"), species_short = "CTL")
  parameters <- get_required_parameter_rules(cohorts, "production", "herd_level_data")$variable
  for (parameter in setdiff(parameters, names(herds))) data.table::set(herds, j = parameter, value = 0.5)
  herds[, milk_yield_day := NA_real_]
  expect_west_error(check_module_input_columns(
    herds, character(), "herd_level_data", "production", cohorts
  ), "milk_yield_day.*missing values")
  herds[1L, species_short := "PGS"]
  expect_west_error(get_parameter_context(cohorts, herds), "species_short must agree")
})

test_that("feed errors trace the offending feed back to the herds using it", {
  rations <- data.table::data.table(
    herd_id = c("east", "west"), species_short = "CTL", cohort_short = "FA",
    feed_id = c("grass", "grain"), feed_name = c("Grass", "Grain"), feed_ration_fraction = 1
  )
  feeds <- data.table::data.table(
    feed_id = c("grain", "grass"), feed_gross_energy = 18, feed_digestible_energy_ruminant = 12,
    feed_metabolizable_energy_ruminant = 10, feed_nitrogen_content = 0.02,
    feed_urinary_energy_ruminant = 0.1, feed_ash = 5
  )
  run <- function(rows = rations, inputs = feeds) run_ration_quality_module(rows, inputs, FALSE)
  expect_west_error(run(inputs = feeds[2L]), "unknown.*feed_id")
  expect_west_error(run(inputs = rbind(feeds, feeds[1L])), "must be unique")
  rations[2L, feed_ration_fraction := 0.5]
  expect_west_error(run(), "sum to 1")
  expect_west_error(run(rbind(rations, rations[2L])), "must be unique")
  rations[2L, feed_ration_fraction := 1]
  feeds[1L, feed_digestible_energy_ruminant := NA_real_]
  expect_west_error(run(), "feed_digestible_energy_ruminant")
  feeds[1L, feed_digestible_energy_ruminant := 19]
  expect_west_error(run(), "less than or equal")
  feeds[1L, feed_digestible_energy_ruminant := -1]
  expect_west_error(run(), "out of range")
  feeds[1L, `:=`(feed_digestible_energy_ruminant = 12, feed_gross_energy = -1)]
  shared <- rbind(rations, data.table::copy(rations[2L])[, herd_id := "south"])
  message <- expect_west_error(run(shared), "feed_gross_energy")
  expect_match(message, "herd=south", fixed = TRUE)
  expect_match(message, "grain", fixed = TRUE)
})

read_example <- function(name, ids = 1:2) {
  path <- system.file("extdata/run_modules_examples", package = "gleam")
  data <- data.table::fread(file.path(path, paste0(name, ".csv")))
  if (!"herd_id" %in% names(data)) return(data)
  data <- data[herd_id %in% ids]
  data[, herd_id := ifelse(herd_id == ids[1L], "east", "west")]
  data
}

test_that("simulation errors identify the herd and the failing productive phase", {
  cohorts <- read_example("herd_simulation_input_chrt_data")
  herds <- read_example("herd_simulation_input_hrd_data")
  cohorts[herd_id == "west" & cohort_short == "FA", death_rate := 2]
  expect_west_error(run_demographic_herd_module(cohorts, herds[2:1], show_indicator = FALSE), "death_rate")

  phases <- read_example("nondemographic_herd_input_chrt_data", c(1, 9))
  entrants <- read_example("nondemographic_herd_input_hrd_data", c(1, 9))
  phases[herd_id == "west" & cohort_short == "FN" & nondemo_productive_phase_id == 2, death_rate := 2]
  message <- expect_west_error(
    run_nondemographic_herd_module(phases, entrants[2:1], show_indicator = FALSE), "death_rate"
  )
  expect_match(message, "cohort=FN, non_demographic_phase=2", fixed = TRUE)
})

test_that("feed emissions use feed_id with optional names in either table", {
  rations <- data.table::data.table(
    herd_id = "west", species_short = "CTL", cohort_short = "FA",
    feed_id = c("b", "a"), feed_name = c("Grass", "Grain"), feed_ration_fraction = c(0.7, 0.3)
  )
  factors <- read_example("feed_emission_factors")[1:2]
  factors[, `:=`(feed_id = c("a", "b"), feed_name = c("Grain", "Grass"))]
  run <- function(rows, inputs) run_emissions_ration_module(rows, inputs, FALSE)
  expected <- run(rations, factors)
  ids <- rations[, !"feed_name"]
  values <- factors[, !"feed_name"]
  expect_equal(run(ids, values), expected)
  expect_equal(run(ids, factors), expected)
  expect_equal(run(rations, values), expected)

  expect_equal(run(data.table::copy(rations)[, feed_name := NA_character_], factors), expected)
  expect_equal(run(rations, data.table::copy(factors)[, feed_name := ""]), expected)
  expect_west_error(run(data.table::copy(rations)[, feed_name := "Grass"], values), "duplicated.*feed_name")
  expect_west_error(run(ids, data.table::copy(factors)[, feed_name := "Grass"]), "feed_name.*must be unique")

  expect_error(run(ids[, !"feed_id"], values), "Missing required columns.*feed_id")
  expect_error(run(ids, values[, !"feed_id"]), "Missing required columns.*feed_id")
  expect_west_error(run(ids, values[1L]), "unknown.*feed_id")
  expect_west_error(run(ids, rbind(values, values[1L])), "feed_id.*must be unique")
  extra <- data.table::copy(values[1L])[, feed_id := " "]
  expect_error(run(ids, rbind(values, extra)), "feed_id.*blank")
  ids[1L, feed_id := "a"]
  expect_west_error(run(ids, values), "duplicated.*feed_id")
  ids[1L, feed_id := NA_character_]
  values[2L, feed_id := NA_character_]
  expect_west_error(run(ids, values), "feed_id.*missing")
})

test_that("manure, feed emissions and aggregation report the failing herd after joins", {
  cohorts <- read_example("emissions_manure_input_chrt_data")
  fractions <- read_example("manure_management_system_fraction")
  factors <- read_example("manure_management_system_factors")
  manure <- function(rows = fractions) run_emissions_manure_module(cohorts, rows, factors, FALSE)
  expect_west_error(manure(rbind(fractions, fractions[herd_id == "west"][1L])), "Duplicate")
  factors[herd_id == "west", n2o_ef3 := 2]
  expect_west_error(manure(), "n2o_ef3")
  fractions[herd_id == "west", manure_management_system_fraction := 0]
  expect_west_error(manure(), "must equal 1")
  enteric <- read_example("emissions_enteric_input_chrt_data")
  enteric[herd_id == "west", ration_intake := -1]
  expect_west_error(run_emissions_enteric_module(enteric, FALSE), "ration_intake")

  rations <- read_example("feed_rations_share_chrt")
  emissions <- read_example("feed_emission_factors")
  rations[herd_id == "west", feed_ration_fraction := 0]
  expect_west_error(run_emissions_ration_module(rations, emissions, FALSE), "sum to 1")
  rations <- rations[, .SD[1L], by = herd_id]
  rations[, `:=`(feed_id = c("b", "a"), feed_name = c("Grass", "Grain"), feed_ration_fraction = 1)]
  emissions <- emissions[1:2]
  emissions[, `:=`(feed_id = c("a", "b"), feed_name = c("Grain", "Grass"))]
  run <- function(inputs) run_emissions_ration_module(rations, inputs, FALSE)
  expect_west_error(run(rbind(emissions, emissions[1L])), "must be unique")
  emissions[1L, feed_name := "Maize"]
  expect_west_error(run(emissions), "mismatched feed_name")
  emissions[1L, `:=`(feed_name = "Grain", co2_feed_fertilizer = Inf)]
  expect_west_error(run(emissions), "co2_feed_fertilizer")

  input <- read_example("aggregation_input_chrt_data")
  allocation <- read_example("aggregation_allocation_input_data")
  allocation[herd_id == "west", allocation_share := 2]
  expect_west_error(run_aggregation_module(input, allocation, show_indicator = FALSE), "allocation_share")
})
