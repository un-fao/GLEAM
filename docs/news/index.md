# Changelog

## gleam (development version)

- [`run_gleam()`](https://un-fao.github.io/GLEAM/reference/run_gleam.md)
  now accepts `emissions_scope = "direct"` to estimate emissions from
  enteric fermentation and manure management only. The default (`"all"`)
  also includes feed production.
- Set `emission_factors_only = TRUE` to return emission factors in
  `cohort_level_results` and skip production, allocation and
  aggregation.
- Added `validate_inputs` to
  [`run_gleam()`](https://un-fao.github.io/GLEAM/reference/run_gleam.md)
  and the run modules. Set it to `FALSE` to skip input validation when
  the inputs have already been checked.
- Added
  [`check_required_parameter()`](https://un-fao.github.io/GLEAM/reference/check_required_parameter.md)
  to list inputs by module, species, cohort, and herd workflow,
  including inputs required by a cohort flag.
- Replaced `data-raw/parameter_ranges.csv` with
  `data-raw/parameter_rules.csv`. The internal `parameter_ranges` table
  has also been removed. The internal `parameter_rules` table now
  combines required inputs, bounds, and comparisons.
- The upper limit for gross, digestible, and metabolizable energy in
  feeds and for gross and metabolizable energy in rations is now 45
  MJ/kg dry matter.
- Feed quality checks now apply only to feeds listed in the rations.
- `feed_name` is now optional in
  [`run_gleam()`](https://un-fao.github.io/GLEAM/reference/run_gleam.md)
  and
  [`run_emissions_ration_module()`](https://un-fao.github.io/GLEAM/reference/run_emissions_ration_module.md).
  Both functions match rations to emission factors by `feed_id`. If both
  tables supply a name for the same ID, the names must match.
- A feed with a positive ration share can have zero gross, digestible,
  or metabolizable energy. Validation warns once per run, listing the
  affected feeds, the zero values used by each species, and each feed’s
  largest share.
- Ration intake requires positive gross energy and digestibility for
  ruminants and positive metabolizable energy for pigs, camels, and
  chickens. If a required value is zero, the error identifies the herd,
  cohort, and phase when applicable.
- Validation errors in
  [`run_gleam()`](https://un-fao.github.io/GLEAM/reference/run_gleam.md)
  and individual modules now identify the affected herd by `herd_id`
  whenever the input can be linked to a herd. Messages include the
  cohort, phase, or feed where relevant. Feed table checks use the
  rations to identify the herds using a shared feed.
- [`check_required_parameter()`](https://un-fao.github.io/GLEAM/reference/check_required_parameter.md)
  no longer lists weaning weight for chickens. Chicks diverted to
  fattening start at hatch weight (`live_weight_at_birth`).
- Validation now applies species- and cohort-specific limits. For
  example, cattle pregnancy duration must be at least 260 days and
  juvenile diversion must be below 100%. A positive lactating fraction
  requires a positive milk yield.
- Demographic cohorts must last 2 to 8,000 days, inclusive. Each active
  non-demographic phase must last more than one day and has no upper
  limit.

### Demographic herd simulation

- The simulation now checks cohort shares directly. Starting on day 365,
  it compares each of the six shares with its value 365 days earlier.
  The default stopping threshold is a change of at most 0.1 percentage
  points in every share. Slowly changing shares can still be far from
  their long-run values.
- If the female population declines at least as fast as a non-empty male
  cohort loses animals, the model can stop when all three age groups
  meet the same threshold as shares of the female herd. It warns that
  male shares may keep changing, even if the whole herd passes the
  check. If neither check passes within 100 simulated years, the model
  warns and returns the latest composition.
- The model now calculates `growth_rate_herd` by compounding the final
  day’s growth in total herd size over 365 days. With unchanged inputs,
  estimates of cohort sizes, offtake, production, feed requirements and
  emissions can change. For example, the estimated number of adult males
  in the bundled 10,000-head cattle herd (herd 2) fell from 1,612 to 82.

### Breaking changes to herd functions

- Remove `initial_herd_structure`, `max_simulation_years` and
  `min_lambda_change` from calls to
  [`run_demographic_herd_module()`](https://un-fao.github.io/GLEAM/reference/run_demographic_herd_module.md).
  The module uses the Dynmod starting counts and a fixed 100-year limit.
- [`calc_steady_state_structure()`](https://un-fao.github.io/GLEAM/reference/calc_steady_state_structure.md)
  still accepts `initial_herd_structure`. Remove `max_simulation_years`
  and `min_lambda_change` from direct calls. Use
  `cohort_share_tolerance` (default `0.001`) to set the maximum absolute
  change in each share over one year.
- In the list returned by
  [`calc_steady_state_structure()`](https://un-fao.github.io/GLEAM/reference/calc_steady_state_structure.md),
  replace `days_to_steady_state` with `days_herd_simulation`. This
  counts the days simulated, including when the function stops with a
  warning.

## gleam 0.8.0

CRAN release: 2026-04-16

### New Features

- Full pipeline function
  [`run_gleam()`](https://un-fao.github.io/GLEAM/reference/run_gleam.md)
  integrating all modules end-to-end, supporting both cohort-input and
  pre-computed herd-structure workflows.
- Complete modular API:
  [`run_demographic_herd_module()`](https://un-fao.github.io/GLEAM/reference/run_demographic_herd_module.md),
  [`run_weights_module()`](https://un-fao.github.io/GLEAM/reference/run_weights_module.md),
  [`run_ration_quality_module()`](https://un-fao.github.io/GLEAM/reference/run_ration_quality_module.md),
  [`run_metabolic_energy_req_module()`](https://un-fao.github.io/GLEAM/reference/run_metabolic_energy_req_module.md),
  [`run_nitrogen_balance_module()`](https://un-fao.github.io/GLEAM/reference/run_nitrogen_balance_module.md),
  [`run_emissions_enteric_module()`](https://un-fao.github.io/GLEAM/reference/run_emissions_enteric_module.md),
  [`run_emissions_manure_module()`](https://un-fao.github.io/GLEAM/reference/run_emissions_manure_module.md),
  [`run_emissions_ration_module()`](https://un-fao.github.io/GLEAM/reference/run_emissions_ration_module.md),
  [`run_production_module()`](https://un-fao.github.io/GLEAM/reference/run_production_module.md),
  [`run_allocation_module()`](https://un-fao.github.io/GLEAM/reference/run_allocation_module.md),
  [`run_aggregation_module()`](https://un-fao.github.io/GLEAM/reference/run_aggregation_module.md).
- Support for AR5 and AR6 global warming potential sets in
  [`run_aggregation_module()`](https://un-fao.github.io/GLEAM/reference/run_aggregation_module.md).
- Bundled example datasets in `inst/extdata/` for all modules and the
  full pipeline.
- Four vignettes covering package overview, module descriptions,
  ecosystem context, and GLEAM history.

### Improvements

- Herd simulations resolve herd-level phase durations to
  `cohort_duration_days` on the matching `FN` and `MN` rows for
  downstream modules.
- Switched vignette math rendering to KaTeX for improved portability.
- Improved code readability and variable naming consistency across all
  modules.
- Corrected cohort-level result assignment in the aggregation module
  (`gleam_chrt_data` was incorrectly written to `gleam_hrd_data`).
- Updated `data.table` minimum version requirement to `>= 1.16.0`.
- Migrated repository to `un-fao` GitHub organisation; updated all URLs
  in `DESCRIPTION` and documentation.

### Bug Fixes

- Fixed chicken cohort documentation duplication.
- Fixed `co2_feed_crop_operations` variable name alignment across
  modules.
- Fixed `offtake_number` returning `NA` in edge cases.

### Infrastructure

- Added GitHub Actions workflow for R CMD check on Windows and Ubuntu.
- Added lintr configuration and CI linting step.
- Added testthat (edition 3) test suite covering all modules and the
  full pipeline.
- Added `_pkgdown.yml` for `pkgdown` website generation.

------------------------------------------------------------------------

## gleam 0.7.x (development)

Initial development iterations establishing the core herd module, basic
unit tests, and package infrastructure. See the git history for detailed
commit-level changes.
