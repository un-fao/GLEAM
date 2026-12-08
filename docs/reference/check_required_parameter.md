# List required matrix inputs for one or more cohorts

Inspect required columns without supplying input tables or running model
calculations. Requirements are selected for every combination of the
requested species and cohorts.

## Usage

``` r
check_required_parameter(
  cohort_short,
  module_filter = NULL,
  has_herd_structure_filter = NULL,
  species_short = NULL,
  input_table_filter = NULL,
  run_demographic = TRUE,
  run_nondemographic = TRUE
)
```

## Arguments

- cohort_short:

  Character vector of one or more cohort codes: `FA`, `MA`, `FS`, `MS`,
  `FJ`, `MJ`, `FN`, or `MN`.

- module_filter:

  Optional matrix column: `run_demographic_herd`,
  `run_nondemographic_herd`, `run_all_herd`, `run_weights`,
  `run_ration_quality`, `run_metabolic_energy_req`,
  `run_emissions_enteric`, `run_nitrogen_balance`,
  `run_emissions_manure`, `run_emissions_ration`, `run_production`,
  `run_allocation`, or `run_aggregation`. Existing short module names,
  such as `weights`, are also accepted. `run_gleam` selects the pipeline
  using the matrix's `run_gleam` column; `NULL` is equivalent.

- has_herd_structure_filter:

  Logical. Use `TRUE` for a supplied herd structure or `FALSE` for herd
  simulation. `NULL` includes both modes. Rules marked `ANY` apply to
  either mode.

- species_short:

  Optional character vector of species codes: `CTL`, `BFL`, `SHP`,
  `GTS`, `PGS`, `CML`, or `CHK`. `NULL` includes all supported species,
  retaining their separate rules.

- input_table_filter:

  Optional character vector of input table names: `cohort_level_data`,
  `herd_level_data`, `feed_rations`, `feed_params`, `feed_emissions`,
  `manure_management_system_fraction`, or
  `manure_management_system_factors`. `NULL` includes all tables.

- run_demographic, run_nondemographic:

  Logical switches for the simulated herd in a `run_gleam` report.
  Defaults match
  [`run_gleam()`](https://un-fao.github.io/GLEAM/reference/run_gleam.md).

## Value

A `data.table` with `input_table`, `variable`, `species_short`,
`cohort_short`, and `has_herd_structure`, containing one row per
required column, input table, species, and cohort. Overlapping
herd-structure rules are combined: `ANY` covers both `TRUE` and `FALSE`.
A valid filter with no required inputs returns an empty table with the
same columns.

## Details

Use this report to prepare input tables. The run functions validate the
supplied data by default with `validate_inputs = TRUE`.

In `parameter_rules`, `ANY` in `species_short` or `cohort_short` applies
to every supported species or cohort. This helper reports those shared
rules using the requested species and cohort codes. Dependency
requirements and numeric bounds occupy columns on the same rows. Bounds
use `range_species_short` and `range_cohort_short`, allowing common
limits to accompany dependencies that apply only to specific cohorts.
Pipeline reports include the applicable herd simulation rules from the
matrix. Structural identifiers and calculated inputs retain their
existing validation. Current pig/camel activity equations also require
both activity fractions; methane density uses the existing default when
omitted from the factor table. Conditional requirements use cohort flags
from the rules table. Timing requirements are reported using
`cohort_duration_days`. See
[`run_nondemographic_herd_module()`](https://un-fao.github.io/GLEAM/reference/run_nondemographic_herd_module.md)
for the herd-level alternative. Demographic herd execution requires all
six cohorts and its complete input schema, including when
`run_gleam(has_herd_structure = FALSE)` is used. For demographic
simulation, an incomplete cohort selection produces a message listing
the missing codes. The helper returns the selected requirements.

## See also

[`run_gleam`](https://un-fao.github.io/GLEAM/reference/run_gleam.md),
[`run_weights_module`](https://un-fao.github.io/GLEAM/reference/run_weights_module.md)

## Examples

``` r
check_required_parameter(
  cohort_short = c("FA", "MA"),
  module_filter = "run_gleam",
  has_herd_structure_filter = TRUE
)
#>                            input_table                          variable
#>                                 <char>                            <char>
#>   1:                 cohort_level_data              cohort_duration_days
#>   2:                 cohort_level_data              cohort_duration_days
#>   3:                 cohort_level_data              cohort_duration_days
#>   4:                 cohort_level_data              cohort_duration_days
#>   5:                 cohort_level_data              cohort_duration_days
#>  ---
#> 612: manure_management_system_fraction manure_management_system_fraction
#> 613: manure_management_system_fraction manure_management_system_fraction
#> 614: manure_management_system_fraction manure_management_system_fraction
#> 615: manure_management_system_fraction manure_management_system_fraction
#> 616: manure_management_system_fraction manure_management_system_fraction
#>      species_short cohort_short has_herd_structure
#>             <char>       <char>             <char>
#>   1:           BFL           FA                ANY
#>   2:           BFL           MA                ANY
#>   3:           CHK           FA                ANY
#>   4:           CHK           MA                ANY
#>   5:           CML           FA                ANY
#>  ---
#> 612:           GTS           MA                ANY
#> 613:           PGS           FA                ANY
#> 614:           PGS           MA                ANY
#> 615:           SHP           FA                ANY
#> 616:           SHP           MA                ANY

check_required_parameter(
  cohort_short = "FA",
  species_short = "CTL",
  module_filter = "run_weights",
  input_table_filter = c("cohort_level_data", "herd_level_data")
)
#>          input_table                 variable species_short cohort_short
#>               <char>                   <char>        <char>       <char>
#> 1: cohort_level_data     cohort_duration_days           CTL           FA
#> 2: cohort_level_data             cohort_short           CTL           FA
#> 3: cohort_level_data                  herd_id           CTL           FA
#> 4: cohort_level_data             offtake_rate           CTL           FA
#> 5: cohort_level_data            species_short           CTL           FA
#> 6:   herd_level_data live_weight_female_adult           CTL           FA
#>    has_herd_structure
#>                <char>
#> 1:                ANY
#> 2:                ANY
#> 3:                ANY
#> 4:                ANY
#> 5:                ANY
#> 6:                ANY
```
