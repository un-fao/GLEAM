# Assign nondemographic phase durations to cohort rows

Converts herd-level phase durations to `cohort_duration_days` on the
corresponding `FN` and `MN` cohort rows. Match each herd duration vector
to the cohort rows by `herd_id` before calling.

## Usage

``` r
assign_nondemographic_phase_durations(
  cohort_short,
  nondemo_productive_phase_id,
  cohort_duration_days = NA_real_,
  phase1_nondemo_fem_duration_days = NA_real_,
  phase2_nondemo_fem_duration_days = NA_real_,
  phase1_nondemo_mal_duration_days = NA_real_,
  phase2_nondemo_mal_duration_days = NA_real_
)
```

## Arguments

- cohort_short:

  Character. Sex-specific cohort code describing the age and/or the
  production stage of the animals. Supported values include:

  - `FN`: non-demographic females

  - `MN`: non-demographic males

- nondemo_productive_phase_id:

  Numeric. Identifier of the productive phase for non-demographic
  cohorts (`FN`, `MN`). Takes value `1` for phase 1 and optionally `2`
  for phase 2.

- cohort_duration_days:

  Numeric. Amount of time that each animal spends in a specific cohort
  and production phase (days).

- phase1_nondemo_fem_duration_days:

  Numeric. Duration of productive phase 1 for the female non-demographic
  cohort (`FN`) (days).

- phase2_nondemo_fem_duration_days:

  Numeric. Duration of productive phase 2 for the female non-demographic
  cohort (`FN`) (days).

- phase1_nondemo_mal_duration_days:

  Numeric. Duration of productive phase 1 for the male nondemographic
  cohort (`MN`) (days).

- phase2_nondemo_mal_duration_days:

  Numeric. Duration of productive phase 2 for the male non-demographic
  cohort (`MN`) (days).

## Value

Numeric vector. Values from the corresponding herd duration, when
supplied for `FN` or `MN`, or the original cohort duration.

## See also

[`run_nondemographic_herd_module()`](https://un-fao.github.io/GLEAM/reference/run_nondemographic_herd_module.md)
