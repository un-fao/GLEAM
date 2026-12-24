# Check required input parameters

This function identifies the input tables and variables needed for your
analysis with the [Global Livestock Environmental Assessment Model (GLEAM) R package](https://un-fao.github.io/GLEAM/).
Select the species, cohorts, and module or full pipeline you want to run.

## Usage

``` r
check_required_parameter(
  cohort_short,
  module_filter = "run_gleam",
  has_herd_structure_filter = FALSE,
  species_short,
  input_table_filter = NULL,
  run_demographic = TRUE,
  run_nondemographic = TRUE,
  emission_factors_only = FALSE
)
```

## Arguments

- cohort_short:

  Character vector of one or more cohort codes: `FA`, `MA`, `FS`, `MS`,
  `FJ`, `MJ`, `FN`, or `MN`. Use `"ALL"` on its own to include all cohorts
  applicable to the selected workflow.

- module_filter:

  Optional matrix column: `run_demographic_herd`,
  `run_nondemographic_herd`, `run_all_herd`, `run_weights`,
  `run_ration_quality`, `run_metabolic_energy_req`,
  `run_emissions_enteric`, `run_nitrogen_balance`,
  `run_emissions_manure`, `run_emissions_ration`, `run_production`,
  `run_allocation`, or `run_aggregation`. Existing short module names,
  such as `weights`, are also accepted. Defaults to `"run_gleam"` for
  the full pipeline. `NULL` is equivalent.

- has_herd_structure_filter:

  Logical. Defaults to `FALSE` for herd simulation. Use `TRUE` for a
  supplied herd structure or `NULL` for both modes. Rules marked `ANY`
  apply to either mode.

- species_short:

  Required character vector of one or more species codes: `CTL`, `BFL`,
  `SHP`, `GTS`, `PGS`, `CML`, or `CHK`.

- input_table_filter:

  Optional character vector of input table names: `cohort_level_data`,
  `herd_level_data`, `feed_rations`, `feed_params`, `feed_emissions`,
  `manure_management_system_fraction`, or
  `manure_management_system_factors`. `NULL` includes all tables.

- run_demographic, run_nondemographic:

  Logical switches for the simulated herd in a `run_gleam` report.
  Defaults match
  [`run_gleam()`](https://un-fao.github.io/GLEAM/reference/run_gleam.md).

- emission_factors_only:

  Logical. Set to `TRUE` for a `run_gleam` report that omits inputs used
  only for production, allocation and aggregation. Individual module
  reports are unchanged.

## Value

A `data.table` with one row per input table, column, species,
and cohort.

- `input_table` and `variable` name the input table and column.
- `species_short` and `cohort_short` give the species and cohort
  codes, such as `CTL` and `FA`.
- `has_herd_structure` indicates the workflow. `TRUE` means
  supplied herd structure, `FALSE` means herd simulation, and
  `ANY` means both.
- `required_if_true` names a flag. For example, egg yield is required
  when `is_egg_producing` is `TRUE` in the applicable cohort.
  `NA` means the input is required whenever the row applies.

Printing lists the cohorts and groups required columns by input table.
If no inputs apply, the result has zero rows.

## Details

Use this function to find the input tables and columns you need for a GLEAM
analysis. It covers the full pipeline (`run_gleam()`) and individual
modules such as `run_emissions_enteric_module()`.

Select the species and cohorts you plan to analyse. If the workflow
supports a single-cohort run, request the inputs for that cohort alone.

## Examples

``` r
# Check which inputs you need to run GLEAM for adult female cattle.
required_inputs <- gleam::check_required_parameter(
  cohort_short = "FA",
  species_short = "CTL",
  module_filter = "run_gleam",
  has_herd_structure_filter = TRUE
)
required_inputs
#> Required cohorts: FA
#> Input tables: cohort_level_data, feed_emissions, feed_params, feed_rations, herd_level_data, manure_management_system_factors, manure_management_system_fraction
#>
#> cohort_level_data
#>   herd_id
#>   species_short
#>   cohort_duration_days
#>   cohort_short
#>   cohort_stock_size
#>   high_activity_fraction
#>   low_activity_fraction
#>   offtake_heads_assessment
#>   offtake_rate
#>
#> feed_emissions
#>   feed_id
#>   ch4_feed_rice
#>   co2_feed_crop_activities
#>   co2_feed_fertilizer
#>   co2_feed_luc_nopeat
#>   co2_feed_luc_peat
#>   co2_feed_pesticides
#>   n2o_feed_crop_residues
#>   n2o_feed_fertilizer
#>   n2o_feed_manure_applied
#>
#> feed_params
#>   feed_id
#>   feed_ash
#>   feed_digestible_energy_ruminant
#>   feed_gross_energy
#>   feed_metabolizable_energy_ruminant
#>   feed_nitrogen_content
#>   feed_urinary_energy_ruminant
#>
#> feed_rations
#>   herd_id
#>   species_short
#>   feed_id
#>   cohort_short
#>   feed_ration_fraction
#>   nondemo_productive_phase_id
#>
#> herd_level_data
#>   herd_id
#>   species_short
#>   bone_free_meat_fraction
#>   carcass_dressing_fraction
#>   draught_fraction_female
#>   draught_work_hours_female
#>   lactating_females_fraction
#>   live_weight_at_birth
#>   live_weight_at_weaning
#>   live_weight_female_adult
#>   meat_protein_fraction
#>   milk_fat_fraction
#>   milk_fat_fraction_standard
#>   milk_lactose_fraction
#>   milk_lactose_fraction_standard
#>   milk_protein_fraction
#>   milk_protein_fraction_standard
#>   milk_yield_day
#>   pregnancy_duration
#>   reproductive_rate
#>
#> manure_management_system_factors
#>   herd_id
#>   ch4_max_producing_capacity_bo
#>   manure_management_system
#>   methane_conversion_factor_mcf
#>   n2o_ef3
#>   n2o_ef4
#>   n2o_ef5
#>   nitrogen_fracgas
#>   nitrogen_fracleach
#>
#> manure_management_system_fraction
#>   herd_id
#>   cohort_short
#>   manure_management_system
#>   manure_management_system_fraction

# List herd inputs for adult female cattle when calculating factors only.
check_required_parameter(
  cohort_short = "FA", species_short = "CTL",
  input_table_filter = "herd_level_data", has_herd_structure_filter = TRUE,
  emission_factors_only = TRUE
)
#> Required cohorts: FA
#> Input tables: herd_level_data
#>
#> herd_level_data
#>   herd_id
#>   species_short
#>   draught_fraction_female
#>   draught_work_hours_female
#>   lactating_females_fraction
#>   live_weight_at_birth
#>   live_weight_at_weaning
#>   live_weight_female_adult
#>   milk_fat_fraction
#>   milk_protein_fraction
#>   milk_yield_day
#>   pregnancy_duration
#>   reproductive_rate

# \donttest{
# Create blank CSV templates to fill with your own inputs.
# Replace tempdir() with your folder path, such as "my folder".
output_dir <- tempdir()
# output_dir <- "my folder"

timestamp <- format(Sys.time(), "%Y-%m-%d_%H-%M-%S")
template_dir <- file.path(output_dir, paste0("gleam-input-templates-", timestamp))
if (!dir.create(template_dir, recursive = TRUE, showWarnings = FALSE)) {
  stop("Could not create the template folder ", template_dir, ".")
}

columns_by_table <- split(required_inputs$variable, required_inputs$input_table)
for (table_name in names(columns_by_table)) {
  columns <- unique(columns_by_table[[table_name]])
  empty_columns <- setNames(rep(list(character()), length(columns)), columns)
  data.table::fwrite(
    data.table::as.data.table(empty_columns),
    file.path(template_dir, paste0(table_name, ".csv"))
  )
}
basename(template_dir)
#> [1] "gleam-input-templates-2026-12-10_17-50-47"
# }

# Download the seven blank CSVs for this example at the link below.
```

[Download all seven CSV templates (ZIP)](../articles/files/gleam-cattle-adult-female-input-templates.zip).
