# ---- calc_ration_digestibility -------------------------------------------------
test_that("calc_ration_digestibility selects ruminant digestibility", {
  value <- calc_ration_digestibility(
    species_short = "CTL",
    feed_ration_fraction = 0.6,
    feed_digestibility_fraction_ruminant = 0.7,
    feed_digestibility_fraction_pigs = 0.5
  )
  expect_equal(value, 0.42)
})

test_that("calc_ration_digestibility selects pig digestibility", {
  value <- calc_ration_digestibility(
    species_short = "PGS",
    feed_ration_fraction = 0.6,
    feed_digestibility_fraction_ruminant = 0.7,
    feed_digestibility_fraction_pigs = 0.5
  )
  expect_equal(value, 0.3)
})

# ---- calc_ration_metabolizable_energy ------------------------------------------
test_that("calc_ration_metabolizable_energy selects ruminant ME", {
  value <- calc_ration_metabolizable_energy(
    species_short = "CTL",
    feed_ration_fraction = 0.6,
    feed_metabolizable_energy_ruminant = 10,
    feed_metabolizable_energy_pigs = 12
  )
  expect_equal(value, 6)
})

test_that("calc_ration_metabolizable_energy selects pig ME", {
  value <- calc_ration_metabolizable_energy(
    species_short = "PGS",
    feed_ration_fraction = 0.6,
    feed_metabolizable_energy_ruminant = 10,
    feed_metabolizable_energy_pigs = 12
  )
  expect_equal(value, 7.2)
})

test_that("calc_ration_metabolizable_energy rejects invalid species_short", {
  expect_error(
    calc_ration_metabolizable_energy(
      species_short = "DOG",
      feed_ration_fraction = 0.6,
      feed_metabolizable_energy_ruminant = 10,
      feed_metabolizable_energy_pigs = 12
    ),
    "`species_short` must be one of"
  )
})

test_that("calc_ration_digestibility rejects NA inputs", {
  expect_error(
    calc_ration_digestibility(
      species_short = "CTL",
      feed_ration_fraction = NA_real_,
      feed_digestibility_fraction_ruminant = 0.7,
      feed_digestibility_fraction_pigs = 0.5
    ),
    "must be a single numeric value"
  )
})

test_that("calc_ration_metabolizable_energy rejects NA inputs", {
  expect_error(
    calc_ration_metabolizable_energy(
      species_short = "CTL",
      feed_ration_fraction = 0.6,
      feed_metabolizable_energy_ruminant = NA_real_,
      feed_metabolizable_energy_pigs = 12
    ),
    "Missing required metabolizable energy inputs"
  )
})

test_that("calc_ration_digestibility allows NA for unused animals", {
  value <- calc_ration_digestibility(
    species_short = "PGS",
    feed_ration_fraction = 0.6,
    feed_digestibility_fraction_ruminant = NA_real_,
    feed_digestibility_fraction_pigs = 0.5
  )
  expect_equal(value, 0.3)
})

test_that("calc_ration_digestibility rejects missing required inputs by species_short", {
  expect_error(
    calc_ration_digestibility(
      species_short = "PGS",
      feed_ration_fraction = 0.6,
      feed_digestibility_fraction_ruminant = 0.7,
      feed_digestibility_fraction_pigs = NA_real_
    ),
    "Missing required digestibility inputs"
  )
})

# ---- calc_feed_digestibility_fraction -----------------------------------------
test_that("calc_feed_digestibility_fraction computes ratios", {
  results <- calc_feed_digestibility_fraction(
    feed_digestible_energy_ruminant = 8,
    feed_digestible_energy_pigs = 7,
    feed_gross_energy = 16,
    feed_metabolizable_energy_chicken = 6
  )

  expect_equal(
    results,
    list(
      feed_digestibility_fraction_ruminant = 0.5,
      feed_digestibility_fraction_pigs = 0.4375,
      feed_digestibility_fraction_chicken = 0.375
    )
  )
})

test_that("calc_feed_digestibility_fraction treats NA numerator as zero", {
  results <- calc_feed_digestibility_fraction(
    feed_digestible_energy_ruminant = NA_real_,
    feed_digestible_energy_pigs = 7,
    feed_gross_energy = 16
  )

  expect_equal(
    results,
    list(
      feed_digestibility_fraction_ruminant = 0,
      feed_digestibility_fraction_pigs = 0.4375,
      feed_digestibility_fraction_chicken = 0
    )
  )
})

test_that("usable feed energy cannot exceed the corresponding gross energy", {
  result <- calc_feed_digestibility_fraction(
    c(10, 0, NA_real_), c(NA_real_, 10, 0), 10, c(0, NA_real_, 10)
  )
  expect_equal(result$feed_digestibility_fraction_ruminant, c(1, 0, 0))
  expect_equal(result$feed_digestibility_fraction_pigs, c(0, 1, 0))
  expect_equal(result$feed_digestibility_fraction_chicken, c(0, 0, 1))

  for (parameter in c(
    "feed_digestible_energy_ruminant", "feed_digestible_energy_pigs", "feed_metabolizable_energy_chicken"
  )) {
    args <- list(feed_gross_energy = c(20, 10))
    args[[parameter]] <- c(NA_real_, 11)
    expect_error(
      do.call(calc_feed_digestibility_fraction, args),
      paste0(parameter, ".*must be less than or equal to.*feed_gross_energy")
    )
  }
})

test_that("feed digestible energy accepts oils within gross energy and the configured bounds", {
  result <- calc_feed_digestibility_fraction(
    feed_digestible_energy_ruminant = c(0, 39.5), feed_digestible_energy_pigs = c(0, 39.5),
    feed_gross_energy = c(18, 40),
    feed_metabolizable_energy_chicken = c(0, 36)
  )
  expect_equal(result$feed_digestibility_fraction_ruminant, c(0, 39.5 / 40))
  expect_equal(result$feed_digestibility_fraction_pigs, c(0, 39.5 / 40))
  expect_equal(result$feed_digestibility_fraction_chicken, c(0, 36 / 40))

  for (parameter in c("feed_digestible_energy_ruminant", "feed_digestible_energy_pigs")) {
    args <- list(feed_gross_energy = 45)
    for (invalid_energy in c(-0.01, 45.01)) {
      args[[parameter]] <- invalid_energy
      expect_error(do.call(calc_feed_digestibility_fraction, args), paste0(parameter, ".*out of range"))
    }
  }
})

test_that("zero-energy feeds contribute zero digestibility", {
  expect_equal(unname(unlist(calc_feed_digestibility_fraction(0, 0, 0, 0))), rep(0, 3))
  expect_no_error(calc_feed_digestibility_fraction(0, 0, c(0.01, 45), 0))
  for (gross_energy in c(-1, 45.01)) {
    expect_error(
      calc_feed_digestibility_fraction(0, 0, gross_energy, 0),
      "feed_gross_energy.*out of range"
    )
  }
})

test_that("ration quality accepts oils and minerals and ignores unused feed values", {
  feed <- data.table::data.table(
    feed_id = c("oil", "mineral", "unused"),
    feed_gross_energy = c(40, 0, -1),
    feed_digestible_energy_ruminant = c(39.5, 0, 20),
    feed_metabolizable_energy_ruminant = c(37, 0, 20),
    feed_nitrogen_content = 0, feed_urinary_energy_ruminant = 0, feed_ash = 0
  )
  rations <- data.table::data.table(
    herd_id = 1, species_short = "CTL", cohort_short = "FA",
    feed_id = c("oil", "mineral"), feed_ration_fraction = 0.5
  )
  expect_warning(
    result <- run_ration_quality_module(rations, feed, show_indicator = FALSE),
    "(?s)Zero energy.*mineral.*feed_gross_energy", perl = TRUE
  )
  expect_equal(result$ration_gross_energy, 20)
  expect_equal(result$ration_digestibility_fraction, 0.5 * 39.5 / 40)
})

test_that("zero energy warns once even for a small share and identifies the largest share", {
  feed <- data.table::data.table(
    feed_id = c("F7", "F2", "F9"), feed_name = c("Premix", "Grass", "Salt"),
    feed_gross_energy = c(0, 18, 0), feed_digestible_energy_ruminant = c(0, 12, 0),
    feed_metabolizable_energy_ruminant = c(0, 10, 0),
    feed_nitrogen_content = 0, feed_urinary_energy_ruminant = 0, feed_ash = 0
  )
  rations <- data.table::data.table(
    herd_id = "west", species_short = "CTL", cohort_short = "FN",
    nondemo_productive_phase_id = rep(1:2, each = 3),
    feed_id = feed$feed_id, feed_name = feed$feed_name,
    feed_ration_fraction = c(0.01, 0.99, 0, 0.9, 0.1, 0)
  )
  expect_warning(
    run_ration_quality_module(rations[nondemo_productive_phase_id == 1], feed, FALSE),
    "(?s)F7.*Largest share 1%", perl = TRUE
  )
  warnings <- capture_warnings(result <- run_ration_quality_module(rations, feed, FALSE))
  expect_length(warnings, 1L)
  expect_match(warnings, "F7.*Premix")
  expect_match(warnings, "Largest share 90%")
  expect_match(warnings, "herd=west, cohort=FN, non_demographic_phase=2")
  expect_false(grepl("F9|Salt", warnings))
  expect_warning(
    unchecked <- run_ration_quality_module(rations, feed, FALSE, validate_inputs = FALSE),
    "validation has been turned off"
  )
  expect_equal(result, unchecked)
  expect_equal(result$ration_gross_energy, c(0.99, 0.1) * 18)
})

test_that("all-zero feed energy warns and the ration module returns zero", {
  feed <- data.table::data.table(
    feed_id = "mix", feed_gross_energy = 0,
    feed_digestible_energy_ruminant = 0, feed_digestible_energy_pigs = 0,
    feed_metabolizable_energy_ruminant = 0, feed_metabolizable_energy_pigs = 0,
    feed_metabolizable_energy_chicken = 0, feed_nitrogen_content = 0,
    feed_urinary_energy_ruminant = 0, feed_urinary_energy_pigs = 0, feed_ash = 0
  )
  for (species in c("PGS", "CML", "CHK")) {
    rations <- data.table::data.table(
      herd_id = 17, species_short = species, cohort_short = "FA",
      feed_id = "mix", feed_ration_fraction = 1
    )
    expect_warning(
      result <- run_ration_quality_module(rations, feed, FALSE),
      "(?s)Zero energy.*mix.*feed_metabolizable_energy.*herd=17", perl = TRUE
    )
    expect_equal(result$ration_metabolizable_energy, 0)
    expect_equal(result$ration_digestibility_fraction, 0)
  }
})

test_that("warnings only cover energy inputs used by the species and feeds in the ration", {
  feed <- data.table::data.table(
    feed_id = c("A", "B", "unused"), feed_gross_energy = c(18, 19, 0),
    feed_digestible_energy_ruminant = 0, feed_metabolizable_energy_ruminant = 0,
    feed_digestible_energy_pigs = c(13, 14, 0), feed_metabolizable_energy_pigs = c(10, 11, 0),
    feed_nitrogen_content = 0, feed_urinary_energy_pigs = 0, feed_ash = 0
  )
  rations <- data.table::data.table(
    herd_id = 17, species_short = "PGS", cohort_short = "FA",
    feed_id = c("B", "A"), feed_name = c("Barley", "Maize"), feed_ration_fraction = c(0.4, 0.6)
  )
  expect_no_warning(run_ration_quality_module(rations, feed, FALSE))
  feed[feed_id == "A", feed_digestible_energy_pigs := 0]
  feed[feed_id == "B", feed_metabolizable_energy_pigs := 0]
  warnings <- capture_warnings(run_ration_quality_module(rations, feed, FALSE))
  expect_length(warnings, 1L)
  expect_match(warnings, "Maize.*feed_digestible_energy_pigs")
  expect_match(warnings, "Barley.*feed_metabolizable_energy_pigs")
  expect_false(grepl("ruminant|unused|feed_gross_energy", warnings))
})

# ---- calc_ration_gross_energy --------------------------------------------------
test_that("calc_ration_gross_energy computes contribution", {
  expect_equal(calc_ration_gross_energy(0.6, 18), 10.8)
})

test_that("calc_ration_gross_energy rejects NA inputs", {
  expect_error(
    calc_ration_gross_energy(NA_real_, 18),
    "must be a single numeric value"
  )
})

# ---- calc_ration_nitrogen_content ----------------------------------------------
test_that("calc_ration_nitrogen_content computes contribution", {
  expect_equal(calc_ration_nitrogen_content(0.6, 0.02), 0.012)
})

test_that("calc_ration_nitrogen_content rejects NA inputs", {
  expect_error(
    calc_ration_nitrogen_content(0.6, NA_real_),
    "must be a single numeric value"
  )
})

# ---- calc_ration_urinary_energy_fraction --------------------------------------------
test_that("calc_ration_urinary_energy_fraction selects ruminant urinary energy", {
  value <- calc_ration_urinary_energy_fraction(
    species_short = "CTL",
    feed_ration_fraction = 0.6,
    feed_urinary_energy_ruminant = 0.12,
    feed_urinary_energy_pigs = 0.02
  )
  expect_equal(value, 0.072)
})

test_that("calc_ration_urinary_energy_fraction selects pig urinary energy", {
  value <- calc_ration_urinary_energy_fraction(
    species_short = "PGS",
    feed_ration_fraction = 0.6,
    feed_urinary_energy_ruminant = 0.12,
    feed_urinary_energy_pigs = 0.02
  )
  expect_equal(value, 0.012)
})

test_that("calc_ration_urinary_energy_fraction rejects invalid species_short", {
  expect_error(
    calc_ration_urinary_energy_fraction(
      species_short = "DOG",
      feed_ration_fraction = 0.6,
      feed_urinary_energy_ruminant = 0.12,
      feed_urinary_energy_pigs = 0.02
    ),
    "`species_short` must be one of"
  )
})

test_that("calc_ration_urinary_energy_fraction allows NA for unused animals", {
  value <- calc_ration_urinary_energy_fraction(
    species_short = "PGS",
    feed_ration_fraction = 0.6,
    feed_urinary_energy_ruminant = NA_real_,
    feed_urinary_energy_pigs = 0.02
  )
  expect_equal(value, 0.012)
})

test_that("calc_ration_urinary_energy_fraction rejects missing required inputs", {
  expect_error(
    calc_ration_urinary_energy_fraction(
      species_short = "PGS",
      feed_ration_fraction = 0.6,
      feed_urinary_energy_ruminant = 0.12,
      feed_urinary_energy_pigs = NA_real_
    ),
    "Missing required urinary energy inputs"
  )
})

# ---- calc_ration_ash ----------------------------------------------------------
test_that("calc_ration_ash computes contribution", {
  expect_equal(calc_ration_ash(0.6, 10), 0.06)
})

test_that("calc_ration_ash rejects NA inputs", {
  expect_error(
    calc_ration_ash(NA_real_, 10),
    "must be a single numeric value"
  )
})
