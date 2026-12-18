# Run Emissions from Manure Module Pipeline

Calculates methane (CH4) and nitrous oxide (N2O) emissions at
cohort-level from manure management systems (MMS).

## Usage

``` r
run_emissions_manure_module(
  cohort_level_data,
  manure_management_system_fraction,
  manure_management_system_factors,
  show_indicator = TRUE,
  validate_inputs = TRUE
)
```

## Arguments

- cohort_level_data:

  data.table. Cohort-level input table with the following minimum data
  requirement:

  herd_id

  :   Character. Unique identifier for the herd, repeated for each
      cohort belonging to the same herd.

  cohort_short

  :   Character. Sex-specific cohort code describing the age and/or the
      production stage of the animals. Supported values include:

      - `FA`: adult females (from age at first parturition)

      - `FS`: sub-adult females (from weaning to age at first
        parturition)

      - `FJ`: juvenile females (from birth to weaning)

      - `MA`: adult males (from age at first breeding)

      - `MS`: sub-adult males (from weaning to age at first breeding)

      - `MJ`: juvenile males (from birth to weaning)

      - `FN`: non-demographic females

      - `MN`: non-demographic males

  nondemo_productive_phase_id

  :   Numeric. Optional productive phase identifier for non-demographic
      cohorts (`FN`, `MN`). Takes value `1` for phase 1 and optionally
      `2` for phase 2.

  ration_intake

  :   Numeric. Average daily dry matter intake of feed (kg DM/head/day).

  ration_digestibility_fraction

  :   Numeric. Average digestibility of the feed ration, expressed as
      ratio of digestible to gross energy content (fraction).

  ration_urinary_energy_fraction

  :   Numeric. Fraction of feed's gross energy that is excreted in urine
      (fraction).

  ration_ash

  :   Numeric. Average ash content of feed, calculated as a fraction of
      the dry matter intake (kg ash/kg DM).

  nitrogen_excretion

  :   Numeric. Daily nitrogen excretion (kg N/head/day).

- manure_management_system_fraction:

  data.table. Cohort-level MMS fractions with:

  herd_id

  :   Character. Unique identifier for the herd, repeated for each
      cohort belonging to the same herd.

  cohort_short

  :   Character. Sex-specific cohort code describing the age and/or the
      production stage of the animals. Supported values include:

      - `FA`: adult females (from age at first parturition)

      - `FS`: sub-adult females (from weaning to age at first
        parturition)

      - `FJ`: juvenile females (from birth to weaning)

      - `MA`: adult males (from age at first breeding)

      - `MS`: sub-adult males (from weaning to age at first breeding)

      - `MJ`: juvenile males (from birth to weaning)

      - `FN`: non-demographic females

      - `MN`: non-demographic males

  nondemo_productive_phase_id

  :   Numeric. Optional productive phase identifier for non-demographic
      cohorts (`FN`, `MN`). Takes value `1` for phase 1 and optionally
      `2` for phase 2. Omit this column or leave it entirely missing to
      use the same manure-management fractions for each phase of a
      cohort.

  manure_management_system

  :   Character. Name identifying the manure management system. The
      identifiers mms_pasture and mms_burned are reserved for manure
      deposited on pasture and manure burned for fuel, respectively. No
      specific naming convention is required for other manure management
      systems, which are grouped and handled as “other” systems.

  manure_management_system_fraction

  :   Numeric. Fraction of total manure excreted by animals in a given
      herd and cohort that is handled in a specific manure management
      system. Values range from 0 to 1. Fractions must sum to 1 within
      each herd and cohort, and within each productive phase when phases
      are specified.

- manure_management_system_factors:

  data.table. Herd-level MMS factors with:

  manure_management_system

  :   Character. Name identifying the manure management system. The
      identifiers mms_pasture and mms_burned are reserved for manure
      deposited on pasture and manure burned for fuel, respectively. No
      specific naming convention is required for other manure management
      systems, which are grouped and handled as “other” systems.

  ratio_m3CH4_to_kgCH4

  :   Numeric. Conversion factor used to convert methane (CH4) from
      volumetric unit (m3) to a mass unit (kg). This value represents
      the density of methane. It defaults to 0.67 kg/m3

  methane_conversion_factor_mcf

  :   Numeric. Methane (CH4) conversion factor represents the portion or
      degree of the maximum methane producing capacity (Bo) that is
      effectively achieved within a specific manure management system.
      It represents the extent to which the theoretical methane yield is
      realized based on management practices and environmental
      conditions, specifically the temperature of the system, the
      retention time of the organic material, and the degree of
      anaerobic conditions present. The value theoretically ranges from
      0 to 100 percent. Default values can be selected from Table 10.17
      of IPCC guidelines (IPCC 2006, 2019).

  ch4_max_producing_capacity_bo

  :   Numeric. Maximum methane (CH4) producing capacity (B0) for all
      systems (m3 CH4/kg VS). The value is region- and species-specific,
      and represents the theoretical maximum methane yield per unit of
      volatile solids. Default can be selected from Table 10.16
      (IPCC, 2019) or from Tables 10A-4 to 10A-9 (IPCC, 2006).

  n2o_ef3

  :   Numeric. Emission factor for direct nitrous oxide (N2O) emissions
      for each manure management system, representing nitrous oxide
      emitted per unit of nitrogen from nitrification and
      denitrification processes occurring during manure storage and
      treatment (kg N2O–N per kg N). Default values can be selected from
      Table 10.21 and Table 11.1 (for manure deposited on pasture) in
      IPCC Guidelines (IPCC 2006, 2019).

  n2o_ef4

  :   Numeric. Emission factor for indirect nitrous oxide (N2O)
      emissions resulting from atmospheric deposition of volatilised
      nitrogen (NH3–N and NOx–N) onto soils and water surfaces (kg N2O–N
      / (kg NH3–N + NOx–N)). Default values can be selected from Table
      11.3 in IPCC Guidelines (IPCC 2006, 2019).

  nitrogen_fracgas

  :   Numeric. Fraction of manure nitrogen excreted by a given livestock
      category that is lost through volatilisation as ammonia (NH3) and
      nitrogen oxides (NOx) within a specific manure management system.
      This parameter represents the share of excreted nitrogen that is
      mineralised and released to the atmosphere during manure
      collection, storage, and treatment. It is expressed as a
      dimensionless fraction (0–1). Default values are provided in Table
      10.22 of IPCC Guidelines (IPCC 2006, 2019).

  n2o_ef5

  :   Numeric. Emission factor for indirect nitrous oxide (N2O)
      emissions resulting from nitrogen leaching and runoff, expressed
      as kilograms of N2O–N per kilogram of nitrogen leached or lost
      through runoff (kg N2O–N/kg N). Default values can be selected
      from Table 11.3 in IPCC Guidelines (IPCC 2006, 2019).

  nitrogen_fracleach

  :   Numeric. Fraction of manure nitrogen excreted by a given livestock
      category that is lost through leaching and runoff from a specific
      manure management system. This parameter is highly uncertain and
      is used to estimate indirect N2O emissions from nitrogen that
      enters the surrounding environment of the storage facility. It is
      expressed as a dimensionless fraction (0–1). Default values are
      provided in Table 10.22 of IPCC Guidelines (IPCC 2006, 2019).

- show_indicator:

  Logical. Whether to display progress indicators during the
  calculation. Defaults to `TRUE`.

- validate_inputs:

  Controls input validation (default `TRUE`). Set to `FALSE` to skip
  input validation. This is not recommended, except for large datasets
  or repeated runs using inputs that have already been validated. A
  warning is issued when validation is disabled. Invalid inputs may lead
  to incorrect results or calculation errors.

## Value

cohort_level_data data.table. Input cohort table with added manure
emissions columns:

- volatile_solids:

  Numeric. Total volatile solids (VS) excreted per animal per day,
  representing the organic material in livestock manure and consisting
  of both biodegradable and non-biodegradable fractions (kg
  VS/head/day).

- ch4_manure_pasture:

  Numeric. Methane (CH4) emissions from manure deposited on pasture (kg
  CH4/head/day).

- ch4_manure_burned:

  Numeric. Methane (CH4) emissions from manure burned for fuel (kg
  CH4/head/day).

- ch4_manure_other:

  Numeric. Methane (CH4) emissions from manure management systems,
  excluding emissions from manure deposited on pasture and burned for
  fuel (kg CH4/head/day).

- ch4_manure_all_noburn:

  Numeric. Methane (CH4) emissions from manure management systems,
  excluding manure burned for fuel (kg CH4/head/day).

- n2o_manure_pasture_direct:

  Numeric. Direct nitrous oxide (N2O) emissions from manure deposited on
  pasture (kg N2O/head/day).

- n2o_manure_burned_direct:

  Numeric. Direct nitrous oxide (N2O) emissions from manure burned for
  fuel (kg N2O/head/day).

- n2o_manure_other_direct:

  Numeric. Direct nitrous oxide (N2O) emissions from manure management
  systems, excluding emissions from manure deposited on pasture and
  burned for fuel (kg N2O/head/day).

- n2o_manure_all_noburn_direct:

  Numeric. Direct nitrous oxide (N2O) emissions from manure management
  systems, excluding emissions from manure burned for fuel (kg
  N2O/head/day).

- n2o_manure_pasture_vol:

  Numeric. Indirect nitrous oxide (N2O) emissions resulting from
  atmospheric deposition of volatilised nitrogen (NH3 and NOx) from
  manure deposited on pasture (kg N2O/head/day).

- n2o_manure_burned_vol:

  Numeric. Indirect nitrous oxide (N2O) emissions resulting from
  atmospheric deposition of volatilised nitrogen (NH3 and NOx) from
  manure burned for fuel (kg N2O/head/day).

- n2o_manure_other_vol:

  Numeric. Indirect nitrous oxide (N2O) emissions resulting from
  atmospheric deposition of volatilised nitrogen (NH3 and NOx) from
  manure management systems, excluding manure deposited on pasture and
  manure burned for fuel (kg N2O/head/day).

- n2o_manure_all_noburn_vol:

  Numeric. Indirect nitrous oxide (N2O) emissions resulting from
  atmospheric deposition of volatilised nitrogen (NH3 and NOx) from
  manure management systems, excluding losses from manure burned for
  fuel (kg N2O/head/day).

- n2o_manure_pasture_leach:

  Numeric. Indirect nitrous oxide (N2O) emissions resulting from
  leaching and runoff of manure nitrogen from manure deposited on
  pasture (kg N2O/head/day).

- n2o_manure_burned_leach:

  Numeric. Indirect nitrous oxide (N2O) emissions resulting from
  leaching and runoff of manure nitrogen from manure burned for fuel (kg
  N2O/head/day).

- n2o_manure_other_leach:

  Numeric. Indirect nitrous oxide (N2O) emissions resulting from
  leaching and runoff of manure nitrogen from manure management systems,
  excluding losses from manure deposited on pasture and manure burned
  for fuel (kg N2O/head/day).

- n2o_manure_all_noburn_leach:

  Numeric. Indirect nitrous oxide (N2O) emissions resulting from
  leaching and runoff of manure nitrogen from manure management systems,
  excluding losses from manure burned for fuel (kg N2O/head/day).

- n2o_manure_pasture_indirect:

  Numeric. Total indirect nitrous oxide (N2O) emissions from manure
  deposited on pasture. Includes emissions from atmospheric deposition
  of volatilised nitrogen (NH3 and NOx) and from leaching and runoff of
  manure nitrogen (kg N2O/head/day).

- n2o_manure_burned_indirect:

  Numeric. Total indirect nitrous oxide (N2O) emissions originating from
  manure burned for fuel. Includes emissions from atmospheric deposition
  of volatilised nitrogen (NH3 and NOx) and from leaching and runoff of
  manure nitrogen (kg N2O/head/day).

- n2o_manure_other_indirect:

  Numeric. Total indirect nitrous oxide (N2O) emissions originating from
  manure management systems, excluding manure deposited on pasture and
  burned for fuel. Includes emissions from atmospheric deposition of
  volatilised nitrogen (NH3 and NOx) and from leaching and runoff of
  manure nitrogen.

- n2o_manure_pasture_total:

  Numeric. Total nitrous oxide emissions from manure deposited on
  pasture. Includes direct emissions and indirect emissions from
  volatilisation, leaching, and runoff (kg N2O/head/day).

- n2o_manure_burned_total:

  Numeric. Total nitrous oxide emissions (N2O) from manure burned for
  fuel. Includes direct emissions and indirect emissions from
  volatilisation, leaching, and runoff (kg N2O/head/day).

- n2o_manure_other_total:

  Numeric. Total nitrous oxide (N2O) emissions from manure management
  systems, excluding manure deposited on pasture and manure burned for
  fuel. Includes direct emissions and indirect emissions from
  volatilisation, leaching, and runoff (kg N2O/head/day).

## Details

This function represents the intermediate module of the Global Livestock
Environmental Assessment Model (GLEAM) computational pipeline
[`run_gleam()`](https://un-fao.github.io/GLEAM/reference/run_gleam.md)
to estimate emissions from manure management systems (MMS) and
orchestrates a cohort-level implementation of the IPCC manure management
methodology.

The following calculation sequence is applied:

1.  VS excretion is computed from nutritional parameters of the feed
    ration (digestibility, urinary energy, and ash) using a simplified
    formulation of Equation 10.24 (IPCC 2006, 2019) -
    [`calc_volatile_solids`](https://un-fao.github.io/GLEAM/reference/calc_volatile_solids.md)

2.  Methane (CH4) emissions from manure management are computed from VS
    and MMS-specific factors (MCF and B0) and reported by MMS group
    (pasture, burned, and other), consistently with Equation 10.23
    (IPCC, 2006, 2019) -
    [`calc_ch4_manure`](https://un-fao.github.io/GLEAM/reference/calc_ch4_manure.md)

3.  Direct nitrous oxide (N2O) emissions from manure management are
    computed from nitrogen excretion and MMS-specific EF3 values, and
    reported by MMS group, consistently with Equation 10.25 (IPCC,
    2006, 2019) -
    [`calc_n2o_manure_direct`](https://un-fao.github.io/GLEAM/reference/calc_n2o_manure_direct.md)

4.  Indirect N2O emissions are computed as the sum of:

    - volatilisation-driven N2O using MMS-specific nitrogen losses
      (FracGas) and EF4, consistently with Equations 10.26 (IPCC, 2006,
      2019), 10.27 (IPCC, 2006), and 10.28 (IPCC, 2019) -
      [`calc_n2o_manure_volatilization`](https://un-fao.github.io/GLEAM/reference/calc_n2o_manure_volatilization.md)

    - leaching/runoff-driven N2O using MMS-specific nitrogen losses
      (FracLeach) and EF5, consistently with Equations 10.28 (IPCC,
      2006), 10.27 (IPCC, 2019), and 10.29 (IPCC, 2006, 2019) -
      [`calc_n2o_manure_leaching`](https://un-fao.github.io/GLEAM/reference/calc_n2o_manure_leaching.md)

5.  Total N2O emissions are aggregated by MMS group (pasture, burned,
    other) -
    [`calc_n2o_manure_total`](https://un-fao.github.io/GLEAM/reference/calc_n2o_manure_total.md)

When `manure_management_system_fraction` omits
`nondemo_productive_phase_id`, or the column contains only missing
values, fractions are matched by `herd_id + cohort_short` and reused for
each input phase. If the fractions specify phase identifiers,
`cohort_level_data` must also contain the phase column, and matching
uses `herd_id + cohort_short + nondemo_productive_phase_id`. Input rows
and any supplied phase identifiers are preserved in the output.

The approach corresponds to a Tier 2 implementation as:

- VS is derived from ration-level inputs rather than using fixed daily
  excretion defaults, and

- emissions are allocated across MMS categories using herd/cohort MMS
  fractions and MMS-specific parameters.

## Manure management system (MMS) reference

A complete list of MMS names, definitions, and associated emission
factors can be accessed in the [GLEAM Data
Explorer](https://foodandagricultureorganization.shinyapps.io/GLEAM_Data_Explorer/).

## References

IPCC. (2019). *2019 Refinement to the 2006 IPCC Guidelines for National
Greenhouse Gas Inventories*, Volume 4, Chapter 10: Emissions from
Livestock and Manure Management. Equations 10.23, 10.24, 10.25, 10.26,
10.27, 10.28, and 10.29.

IPCC. (2006). *2006 IPCC Guidelines for National Greenhouse Gas
Inventories*, Volume 4, Chapter 10: Emissions from Livestock and Manure
Management. Equations 10.23, 10.24, 10.25, 10.26, 10.27, 10.28, and
10.29.

## See also

[`run_gleam`](https://un-fao.github.io/GLEAM/reference/run_gleam.md),
[`calc_volatile_solids`](https://un-fao.github.io/GLEAM/reference/calc_volatile_solids.md),
[`calc_ch4_manure`](https://un-fao.github.io/GLEAM/reference/calc_ch4_manure.md),
[`calc_n2o_manure_direct`](https://un-fao.github.io/GLEAM/reference/calc_n2o_manure_direct.md),
[`calc_n2o_manure_volatilization`](https://un-fao.github.io/GLEAM/reference/calc_n2o_manure_volatilization.md),
[`calc_n2o_manure_leaching`](https://un-fao.github.io/GLEAM/reference/calc_n2o_manure_leaching.md),
[`calc_n2o_manure_total`](https://un-fao.github.io/GLEAM/reference/calc_n2o_manure_total.md)

## Examples

``` r
# \donttest{
# Load manure emissions inputs (cohort-level, system fractions and factors)
emissions_manure_input_chrt_data <- data.table::fread(system.file(
  "extdata/run_modules_examples/emissions_manure_input_chrt_data.csv",
  package = "gleam"
))
manure_management_system_fraction <- data.table::fread(system.file(
  "extdata/run_modules_examples/manure_management_system_fraction.csv",
  package = "gleam"
))
manure_management_system_factors <- data.table::fread(system.file(
  "extdata/run_modules_examples/manure_management_system_factors.csv",
  package = "gleam"
))

# Run manure emissions calculations
results <- run_emissions_manure_module(
  cohort_level_data = emissions_manure_input_chrt_data,
  manure_management_system_fraction = manure_management_system_fraction,
  manure_management_system_factors = manure_management_system_factors
)
#> 🕒 Calculating emissions from manure management systems…
#> ✔ Emissions from manure management calculation complete.
# }
```
