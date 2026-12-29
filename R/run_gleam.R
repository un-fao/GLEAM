#' Run the full Global Livestock Environmental Assessment Model (GLEAM) Pipeline
#'
#' Runs the full GLEAM pipeline from master herd and cohort inputs through
#' optional herd simulation, live weights, ration quality, energy requirements,
#' enteric methane, nitrogen balance, manure and feed emissions, production,
#' allocation and aggregation. By default (\code{emissions_scope = "all"}),
#' GLEAM includes emissions from enteric fermentation, manure management and
#' feed production. Set \code{emissions_scope = "direct"} to estimate emissions
#' from enteric fermentation and manure management only.
#' <br>
#' <br>
#' \strong{Common identifiers}:
#' Several input tables share the following identifier columns. Their supported
#' values are listed below.
#' <br>
#' <br>
#' \strong{\code{species_short}} --- Character. Species code:
#' \itemize{
#'   \item \code{CTL}: Cattle
#'   \item \code{BFL}: Buffalo
#'   \item \code{SHP}: Sheep
#'   \item \code{GTS}: Goats
#'   \item \code{PGS}: Pigs
#'   \item \code{CML}: Camels
#'   \item \code{CHK}: Chickens
#' }
#' \strong{\code{cohort_short}} --- Character. Sex-specific cohort code describing the
#'   age and/or the production stage of the animals. Supported values include:
#'   \itemize{
#'     \item \code{FA}: adult females (from age at first parturition)
#'     \item \code{FS}: sub-adult females (from weaning to age at first parturition)
#'     \item \code{FJ}: juvenile females (from birth to weaning)
#'     \item \code{MA}: adult males (from age at first breeding)
#'     \item \code{MS}: sub-adult males (from weaning to age at first breeding)
#'     \item \code{MJ}: juvenile males (from birth to weaning)
#'     \item \code{FN}: non-demographic females
#'     \item \code{MN}: non-demographic males
#'   }
#'
#' @param has_herd_structure Logical. If \code{TRUE}, \code{cohort_level_data}
#'   is treated as an existing herd structure and the demographic herd
#'   simulation step is skipped. If \code{FALSE}, herd structure is first
#'   generated from \code{cohort_level_data} and \code{herd_level_data} using
#'   \code{\link{run_all_herd_module}}, which can run the demographic herd
#'   module, the non-demographic herd module, or both depending on
#'   \code{run_demographic} and \code{run_nondemographic}.
#'   Demographic simulation requires all six demographic cohorts. With a
#'   supplied structure, totals cover only the rows you provide. Check that
#'   each herd includes every cohort you intend to count.
#'
#' @param run_demographic Logical. If \code{TRUE} and
#'   \code{has_herd_structure = FALSE}, include the demographic herd module in
#'   the herd-structure generation step via \code{\link{run_all_herd_module}}.
#'
#' @param run_nondemographic Logical. If \code{TRUE} and
#'   \code{has_herd_structure = FALSE}, include the non-demographic herd module
#'   in the herd-structure generation step via \code{\link{run_all_herd_module}}.
#'
#' @param cohort_level_data data.table. Cohort-level master input table.
#'   Required columns:
#'   \describe{
#'     \item{herd_id}{Character. Unique identifier for the herd,
#'       repeated for each cohort belonging to the same herd.}
#'     \item{species_short}{Character. Species code (see Common identifiers).}
#'     \item{cohort_short}{Character. Sex-specific cohort code describing the age and/or
#'       the production stage of the animals. Supported values include:
#'       \itemize{
#'         \item \code{FA}: adult females (from age at first parturition)
#'         \item \code{FS}: sub-adult females (from weaning to age at first parturition)
#'         \item \code{FJ}: juvenile females (from birth to weaning)
#'         \item \code{MA}: adult males (from age at first breeding)
#'         \item \code{MS}: sub-adult males (from weaning to age at first breeding)
#'         \item \code{MJ}: juvenile males (from birth to weaning)
#'         \item \code{FN}: non-demographic females
#'         \item \code{MN}: non-demographic males
#'       }}
#'     \item{cohort_duration_days}{Numeric. Amount of time that each animal spends in a
#'       specific cohort and production phase (days). For \code{CHK}, suggested value
#'       for \code{FJ} and \code{MJ} cohorts: 3 days. Supply it directly for each
#'       \code{FN} and \code{MN} phase when \code{has_herd_structure = TRUE}.
#'       When simulating the herd, supplied herd-level phase durations override cohort values.}
#'     \item{offtake_rate}{Numeric. Annual proportion of animals removed from
#'       the herd per cohort (fraction).}
#'     \item{low_activity_fraction}{Numeric. Proportion of the assessment period
#'       with low-intensity movement, e.g. stall-feeding or near-field grazing
#'       (fraction).}
#'     \item{high_activity_fraction}{Numeric. Proportion of the assessment
#'       period with sustained locomotion, e.g. herding or long-distance grazing
#'       over uneven terrain (fraction).}
#'   }
#'   Additional columns when \code{has_herd_structure = FALSE}:
#'   \describe{
#'     \item{death_rate}{Numeric. Fraction of animals dying in the assessed cohort,
#'       over one year for demographic cohorts or over the productive phase for
#'       non-demographic cohorts (fraction).}
#'     \item{nondemo_productive_phase_id}{Numeric. Productive phase identifier for
#'       non-demographic cohorts (\code{FN}, \code{MN}). Takes value \code{1} for phase
#'       1 and optionally \code{2} for phase 2. Demographic cohorts use \code{NA}.}
#'   }
#'   Additional columns when \code{has_herd_structure = TRUE}:
#'   \describe{
#'     \item{cohort_stock_size}{Numeric. Average population size of the assessed cohort (# heads).}
#'     \item{offtake_heads_assessment}{Numeric. Total number of animals removed from
#'     each cohort over the assessment period (# heads/assessment period).}
#'   }
#'   Optional column (both cases):
#'   \describe{
#'     \item{is_egg_producing}{Logical. Cohort-level flag identifying egg-producing
#'       \code{CHK} cohorts. Required when \code{CHK} herds are present, optional otherwise. This can be \code{TRUE} only for \code{FA} and for
#'       \code{FN} with \code{nondemo_productive_phase_id = 2}.}
#'     \item{ch4_mitigation_factor}{Numeric. Multiplicative factor applied to
#'       baseline enteric CH4 emissions (dimensionless). Defaults to \code{1}
#'       (no mitigation). Values < 1 represent proportional reductions (e.g.
#'       \code{0.90} = 10 percent reduction). Can represent feed additives or
#'       methane inhibitors.}
#'   }
#'
#' @param herd_level_data data.table. Herd-level master input table (one row per
#'   \code{herd_id}). Required columns:
#'   \describe{
#'     \item{herd_id}{Character. Unique identifier for the herd.}
#'     \item{species_short}{Character. Species code (see Common identifiers).}
#'     \item{live_weight_female_adult}{Numeric. Adult female live weight (kg).}
#'     \item{live_weight_male_adult}{Numeric. Adult male live weight (kg).}
#'     \item{live_weight_at_birth}{Numeric. Live weight at birth (kg).}
#'     \item{live_weight_at_weaning}{Numeric. Live weight at weaning (kg). This input is unused for \code{CHK}.}
#'     \item{live_weight_female_at_slaughter}{Numeric. Female sub-adult
#'       slaughter weight (kg).}
#'     \item{live_weight_male_at_slaughter}{Numeric. Male sub-adult slaughter
#'       weight (kg).}
#'     \item{age_first_parturition}{Numeric. Age at first parturition for female breeding animals (days).}
#'     \item{lactating_females_fraction}{Numeric. Proportion of adult females
#'       lactating during the assessment period (fraction). Required for CTL,
#'       BFL, CML, SHP, GTS.}
#'     \item{milk_yield_day}{Numeric. Average daily milk yield per
#'       milk-producing animal (kg/head/day), calculated as total milk produced
#'       for human consumption divided by the number of milk-producing animals
#'       and the assessment period length. Required for adult females
#'       (FA) of CTL, BFL, CML, SHP and GTS.}
#'     \item{milk_fat_fraction}{Numeric. Milk fat content (kg fat/kg milk).
#'       Required for FA of CTL and BFL for lactation energy, and also for
#'       FA of CML, SHP and GTS when calculating production.}
#'     \item{milk_protein_fraction}{Numeric. Milk protein content (kg protein/kg
#'       milk). Required for FA of CTL, BFL, CML, SHP and GTS for nitrogen retention.}
#'     \item{milk_lactose_fraction}{Numeric. Milk lactose content (kg
#'       lactose/kg milk). Required for FA of CTL, BFL, CML, SHP and GTS
#'       when calculating production.}
#'     \item{milk_protein_fraction_standard}{Numeric. Standard milk protein
#'       content for FPCM calculation (kg protein/kg milk). Suggested: 0.033.}
#'     \item{milk_fat_fraction_standard}{Numeric. Standard milk fat content for
#'       FPCM calculation (kg fat/kg milk). Suggested: 0.04.}
#'     \item{milk_lactose_fraction_standard}{Numeric. Standard milk lactose
#'       content for FPCM calculation (kg lactose/kg milk). Suggested: 0.048.}
#'     \item{non_productive_duration}{Numeric. Period without productive
#'       function (pregnancy/lactation) (days). Required for \code{PGS} \code{FA}.}
#'     \item{pregnancy_duration}{Numeric. Pregnancy duration (days).}
#'     \item{death_rate_juvenile}{Numeric. Fraction of deaths in a herd over a year
#'       for juvenile cohorts (i.e. FJ and MJ), (fraction).}
#'     \item{lactation_duration}{Numeric. Lactation period length (days).
#'       Required for \code{PGS} \code{FA}.}
#'     \item{reproductive_rate}{Numeric. Average annual number of parturitions per
#'       reproductive female (# parturitions/reproductive female/year). For chickens,
#'       annual number of eggs laid for reproduction per breeding hen (# eggs/hen/year).}
#'     \item{offspring_per_reproductive_event}{Numeric. Average number of offspring born
#'       per parturition (# offspring/parturition). For chickens, hatchability of eggs
#'       laid for reproduction, calculated as the number of chicks hatched divided by
#'       the number of eggs laid for reproduction (fraction).}
#'     \item{average_annual_temperature}{Numeric. Average annual temperature
#'       (degrees C). Used for \code{CHK}.}
#'     \item{egg_average_weight}{Numeric. Average egg weight (kg/egg).}
#'     \item{egg_human_consumption_yield}{Numeric. Number of eggs produced for
#'       human consumption in one year by hen (eggs/year/animal). Used for
#'       \code{CHK}.}
#'     \item{draught_work_hours_female}{Numeric. Average daily working time per
#'       adult female (hours/head/day). Required for CTL, BFL, CML.}
#'     \item{draught_work_hours_male}{Numeric. Average daily working time per
#'       adult male (hours/head/day). Required for CTL, BFL, CML.}
#'     \item{draught_fraction_female}{Numeric. Fraction of adult females doing
#'       draught work (fraction). Required for CTL, BFL, CML.}
#'     \item{draught_fraction_male}{Numeric. Fraction of adult males doing
#'       draught work (fraction). Required for CTL, BFL, CML.}
#'     \item{fibre_yield_year}{Numeric. Annual fibre production (wool,
#'       cashmere, mohair) (kg/head/year). Required for CML, SHP, GTS.}
#'     \item{carcass_dressing_fraction}{Numeric. Ratio of a slaughtered animal's
#'     carcass weight to its live weight (fraction).}
#'     \item{bone_free_meat_fraction}{Numeric. Bone-free meat to carcass weight
#'       ratio (fraction).}
#'     \item{meat_protein_fraction}{Numeric. Protein content of bone-free meat
#'       (kg protein/kg bone-free meat).}
#'     \item{ratio_me_to_ne}{Numeric. Metabolizable-to-net energy ratio
#'       (fraction). Used for CML. Suggested: 0.43.}
#'   }
#'   Additional columns when \code{has_herd_structure = FALSE}:
#'   \describe{
#'     \item{birth_fraction_female}{Numeric. Probability that a newborn is
#'       female (fraction).}
#'     \item{herd_size_total}{Numeric. Total population size, including all cohorts (# heads).}
#'     \item{prop_nondemo_fem_juv}{Numeric. Fraction of female juveniles
#'       diverted into the non-demographic stream at the moment they transition
#'       to the next age class (fraction). Required when the demographic herd
#'       module is run.}
#'     \item{prop_nondemo_mal_juv}{Numeric. Fraction of male juveniles diverted
#'       into the non-demographic stream at the moment they transition to the
#'       next age class (fraction). Required when the demographic herd module is
#'       run.}
#'     \item{rest_between_nondemo_cycles_duration}{Numeric. Duration of the resting or
#'       empty phase between non-demographic cycles (days). Use \code{0} when there is
#'       no rest between cycles.}
#'     \item{phase1_nondemo_fem_duration_days}{Numeric. Duration of productive phase 1
#'       for the female non-demographic cohort (\code{FN}) (days).}
#'     \item{phase2_nondemo_fem_duration_days}{Numeric. Duration of productive
#'       phase 2 for the female non-demographic cohort (`FN`) (days).}
#'     \item{phase1_nondemo_mal_duration_days}{Numeric. Duration of productive phase 1
#'       for the male nondemographic cohort (\code{MN}) (days).}
#'     \item{phase2_nondemo_mal_duration_days}{Numeric. Duration of productive
#'       phase 2 for the male non-demographic cohort (`MN`) (days).}
#'   }
#'   During herd simulation, optional herd-level phase durations take precedence over the corresponding
#'   \code{cohort_duration_days} and are assigned to the matching cohort rows.
#'
#' @param feed_rations data.table. Cohort-level feed ration shares.
#'   For direct emissions, omit both \code{feed_rations} and \code{feed_params}
#'   if \code{cohort_level_data} already contains ration quality (see Details).
#'   Required columns:
#'   \describe{
#'     \item{herd_id}{Character. Unique identifier for the herd,
#'       repeated for each cohort belonging to the same herd.}
#'     \item{species_short}{Character. Species code (see Common identifiers).}
#'     \item{cohort_short}{Character. Sex-specific cohort code describing the age and/or
#'       the production stage of the animals. Supported values include:
#'       \itemize{
#'         \item \code{FA}: adult females (from age at first parturition)
#'         \item \code{FS}: sub-adult females (from weaning to age at first parturition)
#'         \item \code{FJ}: juvenile females (from birth to weaning)
#'         \item \code{MA}: adult males (from age at first breeding)
#'         \item \code{MS}: sub-adult males (from weaning to age at first breeding)
#'         \item \code{MJ}: juvenile males (from birth to weaning)
#'         \item \code{FN}: non-demographic females
#'         \item \code{MN}: non-demographic males
#'       }}
#'     \item{nondemo_productive_phase_id}{Numeric. Required for \code{FN} and
#'       \code{MN} rations. Use \code{NA} for demographic cohorts or omit this
#'       column when all rations are demographic.}
#'     \item{feed_id}{Character. Unique identifier for the feed component, used
#'       to join feed ration data with feed parameter tables.}
#'     \item{feed_name}{Character. Optional. Human-readable feed name; should
#'       match \code{feed_id} uniquely if provided.}
#'     \item{feed_ration_fraction}{Numeric. Proportion of this feed component in
#'       the total ration as a fraction of diet dry matter intake (fraction).
#'       Must sum to 1 within each herd_id \eqn{\times}{x} cohort combination.}
#'   }
#'
#' @param feed_params data.table. Feed nutritional parameters. Supply with
#'   \code{feed_rations}. Required columns:
#'   \describe{
#'     \item{feed_id}{Character. Unique identifier for the feed component, used
#'       to join feed ration data with feed parameter tables.}
#'     \item{feed_gross_energy}{Numeric. Gross energy content of a feed component,
#'       representing the total chemical energy released upon complete combustion of
#'       the feed (MJ/kg DM).}
#'     \item{feed_digestible_energy_ruminant}{Numeric. Digestible energy content of
#'       a feed component for ruminants, representing the energy absorbed by the animal
#'       after fecal losses (MJ/kg DM).}
#'     \item{feed_digestible_energy_pigs}{Numeric. Digestible energy content of a
#'       feed component for pigs, representing the energy absorbed by the animal after
#'       fecal losses (MJ/kg DM).}
#'     \item{feed_metabolizable_energy_ruminant}{Numeric. Metabolizable energy
#'       content of a feed component for ruminants, representing digestible energy minus
#'       energy losses in urine and gaseous products of digestion (MJ/kg DM).}
#'     \item{feed_metabolizable_energy_pigs}{Numeric. Metabolizable energy content
#'       of a feed component for pigs, representing digestible energy minus energy losses
#'       in urine and gaseous products of digestion (MJ/kg DM).}
#'     \item{feed_metabolizable_energy_chicken}{Numeric. Metabolizable energy
#'       content of a feed component for chickens (MJ/kg DM).}
#'     \item{feed_nitrogen_content}{Numeric. Nitrogen content (kg N/kg DM).}
#'     \item{feed_urinary_energy_ruminant}{Numeric. Fraction of gross energy
#'       excreted in urine for ruminants (fraction).}
#'     \item{feed_urinary_energy_pigs}{Numeric. Fraction of gross energy
#'       excreted in urine for pigs (fraction).}
#'     \item{feed_ash}{Numeric. Average ash content by feed component, expressed as
#'       a fraction of the dry matter intake (g ash/100g DM).}
#'     \item{category}{Character. Optional. Feed category; should be used
#'       consistently with \code{feed_id}.}
#'     \item{feed_name}{Character. Optional. Human-readable feed name; should
#'       match \code{feed_id} uniquely if provided.}
#'   }
#'
#' @param feed_emissions data.table. Feed production emission factors.
#'   Required only when \code{emissions_scope = "all"}. Required columns:
#'   \describe{
#'     \item{feed_id}{Character. Unique identifier for the feed component, used
#'       to join feed ration data with feed parameter tables.}
#'     \item{feed_name}{Character. Optional. Human-readable feed name.}
#'     \item{co2_feed_fertilizer}{Numeric. CO2 from fertilizer manufacture
#'       (g CO2/kg DM).}
#'     \item{co2_feed_pesticides}{Numeric. CO2 from pesticide manufacture
#'       (g CO2/kg DM).}
#'     \item{co2_feed_crop_activities}{Numeric. CO2 from on-field
#'       agricultural activities (g CO2/kg DM).}
#'     \item{co2_feed_luc_nopeat}{Numeric. CO2 from land-use change,
#'       excluding peatland drainage (g CO2/kg DM).}
#'     \item{co2_feed_luc_peat}{Numeric. CO2 from peatland drainage
#'       (g CO2/kg DM).}
#'     \item{n2o_feed_fertilizer}{Numeric. N2O from fertilizer use
#'       (g N2O/kg DM).}
#'     \item{n2o_feed_manure_applied}{Numeric. N2O from manure applied to
#'       or deposited on soil (g N2O/kg DM).}
#'     \item{n2o_feed_crop_residues}{Numeric. N2O from crop residue
#'       decomposition (g N2O/kg DM).}
#'     \item{ch4_feed_rice}{Numeric. CH4 from rice cultivation
#'       (g CH4/kg DM).}
#'   }
#'
#' @param manure_management_system_fraction data.table. Cohort-level manure
#'   management system fractions passed to
#'   \code{\link{run_emissions_manure_module}}. Required columns:
#'   \describe{
#'     \item{herd_id}{Character. Unique identifier for the herd,
#'       repeated for each cohort belonging to the same herd.}
#'     \item{cohort_short}{Character. Sex-specific cohort code describing the age and/or
#'       the production stage of the animals. Supported values include:
#'       \itemize{
#'         \item \code{FA}: adult females (from age at first parturition)
#'         \item \code{FS}: sub-adult females (from weaning to age at first parturition)
#'         \item \code{FJ}: juvenile females (from birth to weaning)
#'         \item \code{MA}: adult males (from age at first breeding)
#'         \item \code{MS}: sub-adult males (from weaning to age at first breeding)
#'         \item \code{MJ}: juvenile males (from birth to weaning)
#'         \item \code{FN}: non-demographic females
#'         \item \code{MN}: non-demographic males
#'       }}
#'     \item{manure_management_system}{Character. Manure management system name.
#'       \code{mms_pasture} and \code{mms_burned} are reserved for manure
#'       deposited on pasture and burned for fuel, respectively. All other
#'       systems are grouped as "other".}
#'     \item{manure_management_system_fraction}{Numeric. Fraction of total
#'       manure handled by this system for each herd \eqn{\times}{x} cohort
#'       combination (0--1). Must sum to 1 per herd_id.}
#'   }
#'
#' @param manure_management_system_factors data.table. Emission factors and
#'   parameters per manure management system, passed to
#'   \code{\link{run_emissions_manure_module}}. Required columns:
#'   \describe{
#'     \item{manure_management_system}{Character. System name (see
#'       \code{manure_management_system_fraction}).}
#'     \item{ratio_m3CH4_to_kgCH4}{Numeric. CH4 density conversion factor
#'       (kg/m3). Default: 0.67.}
#'     \item{methane_conversion_factor_mcf}{Numeric. Fraction of maximum
#'       CH4-producing capacity (Bo) realised under given management
#'       and environmental conditions (0--1). See IPCC Table 10.17
#'       (2006, 2019).}
#'     \item{ch4_max_producing_capacity_bo}{Numeric. Maximum CH4-producing
#'       capacity per unit volatile solids (m3 CH4/kg VS).
#'       Region- and species-specific. See IPCC Table 10.16 (2019) or
#'       Tables 10A-4 to 10A-9 (2006).}
#'     \item{n2o_ef3}{Numeric. Direct N2O emission factor per manure
#'       management system (kg N2O-N/kg N). See IPCC Table 10.21 and
#'       Table 11.1 (2006, 2019).}
#'     \item{n2o_ef4}{Numeric. Indirect N2O emission factor from
#'       atmospheric deposition of volatilised N (kg N2O-N/(kg NH3-N
#'       + NOx-N)). See IPCC Table 11.3 (2006, 2019).}
#'     \item{nitrogen_fracgas}{Numeric. Fraction of excreted N volatilised as
#'       NH3 and NOx during collection, storage, and treatment (0--1).
#'       See IPCC Table 10.22 (2006, 2019).}
#'     \item{n2o_ef5}{Numeric. Indirect N2O emission factor from leaching
#'       and runoff (kg N2O-N/kg N). See IPCC Table 11.3 (2006, 2019).}
#'     \item{nitrogen_fracleach}{Numeric. Fraction of excreted N lost through
#'       leaching and runoff (0--1). See IPCC Table 10.22 (2006, 2019).}
#'   }
#'
#' @param simulation_duration Numeric. Length of the assessment period (days). Used by
#'   the herd-simulation step (when \code{has_herd_structure = FALSE}) through
#'   \code{\link{run_all_herd_module}}, and by the production and aggregation
#'   steps. Default: \code{365}.
#'
#' @param global_warming_potential_set Character. GWP-100 conversion factors for
#'   expressing CH4 and N2O as CO2-eq. One of:
#'   \itemize{
#'     \item \code{"AR6"}: IPCC 6th Assessment (2021) --- CH4 = 27,
#'       N2O = 273.
#'     \item \code{"AR5_excluding_carbon_feedback"}: IPCC 5th Assessment,
#'       excl. climate-carbon feedbacks (2013) --- CH4 = 28, N2O = 265.
#'     \item \code{"AR5_including_carbon_feedback"}: IPCC 5th Assessment,
#'       incl. climate-carbon feedbacks (2013) --- CH4 = 34, N2O = 298.
#'     \item \code{"AR4"}: IPCC 4th Assessment (2007) --- CH4 = 25,
#'       N2O = 298.
#'   }
#'
#' @param show_indicator Logical. Whether to display progress indicators during calculations.
#'   Defaults to \code{TRUE}.
#' @param validate_inputs Controls input validation (default \code{TRUE}).
#'   Set to \code{FALSE} to skip input validation. This is not recommended,
#'   except for large datasets or repeated runs using inputs that have already
#'   been validated. A warning is issued when validation is disabled. Invalid
#'   inputs may lead to incorrect results or calculation errors.
#'
#' @param emissions_scope Character. Both options include methane (CH4) from
#'   enteric fermentation and manure management, as well as direct and indirect
#'   nitrous oxide (N2O) emissions from manure management.
#'   \itemize{
#'     \item \code{"all"} (default) also includes feed production emissions
#'       and requires the \code{feed_emissions} table.
#'     \item \code{"direct"} excludes feed production emissions. You can omit
#'       the \code{feed_emissions} table.
#'   }
#'
#' @param emission_factors_only Logical. Set to \code{TRUE} to stop after
#'   calculating emission factors for the selected scope. The default
#'   (\code{FALSE}) also runs production, allocation and aggregation.
#'   With either emissions scope, setting this to \code{TRUE} lets you omit
#'   \code{milk_fat_fraction_standard}, \code{milk_protein_fraction_standard},
#'   \code{milk_lactose_fraction_standard}, \code{carcass_dressing_fraction},
#'   \code{bone_free_meat_fraction} and \code{meat_protein_fraction}.
#'   Energy and nitrogen calculations still require actual milk yield and
#'   protein for adult females of milk-producing species, and actual milk
#'   fat for adult female cattle and buffalo.
#'
#' @return A named list with four elements. When \code{emission_factors_only = TRUE},
#'   read the factors from \code{cohort_level_results}. Both \code{allocation_long}
#'   and \code{aggregation_results} are \code{NULL}.
#' \describe{
#'   \item{cohort_level_results}{A cohort-level \code{data.table} containing the
#'     original input columns plus all variables generated across the pipeline.
#'     Calculated variables are grouped below by module.
#'     \subsection{Demographic herd simulation}{
#'     Computed when \code{has_herd_structure = FALSE}:
#'     \describe{
#'       \item{cohort_stock_size}{Numeric. Average population size of the assessed cohort (# heads).}
#'       \item{offtake_heads}{Numeric. Total number of animals removed from each cohort
#'       over the full 365-day simulation horizon (# heads/year).}
#'       \item{offtake_heads_assessment}{Numeric. Total number of animals removed from
#'       each cohort over the assessment period (# heads/assessment period).}
#'     }}
#'     \subsection{Weight variables}{
#'     \describe{
#'       \item{live_weight_mature_stage}{Numeric. Mature (adult) live weight that the animal can attain under given biological and management conditions (kg).}
#'       \item{live_weight_cohort_initial}{Numeric. Live weight at the beginning of the cohort stage (kg).}
#'       \item{live_weight_cohort_potential_final}{Numeric. Potential final live weight attainable at the end of the cohort stage in the absence of offtake (kg). (For juveniles: equals weaning weight; For subadults: equals adult live weight; For adults: equals adult live weight)}
#'       \item{live_weight_cohort_at_slaughter}{Numeric. Live weight at slaughter for animals removed from the cohort (kg).}
#'       \item{live_weight_cohort_average}{Numeric. Average live weight over the cohort stage. Computed by accounting for the share of offtaken animals within the cohort, using their slaughter weight, and the potential final weight of animals that remain in the cohort (kg).}
#'       \item{live_weight_cohort_final}{Numeric. Live weight at the end of the cohort stage, accounting for both surviving and offtaken animals. Computed as a weighted average of the potential final weight of surviving animals and the slaughter weight of offtaken animals, based on the offtake rate (kg).}
#'       \item{daily_weight_gain}{Numeric. Average live weight gain of the cohort over the cohort stage (kg/head/day).}
#'     }}
#'     \subsection{Ration quality variables}{
#'     \describe{
#'       \item{ration_gross_energy}{Numeric. Average gross energy content of the diet (MJ/kg DM).}
#'       \item{ration_metabolizable_energy}{Numeric. Average metabolizable energy content of the diet (MJ/kg DM).}
#'       \item{ration_nitrogen}{Numeric. Average nitrogen content of diet (kg N/kg DM).}
#'       \item{ration_digestibility_fraction}{Numeric. Average digestibility of the feed ration, expressed as ratio of digestible (or metabolizable, for poultry) to gross energy content (fraction).}
#'       \item{ration_urinary_energy_fraction}{Numeric. Fraction of feed's gross energy that is excreted in urine (fraction).}
#'       \item{ration_ash}{Numeric. Average ash content of feed, calculated as a fraction of the dry matter intake (kg ash/kg DM).}
#'     }}
#'     \subsection{Energy requirement variables}{
#'     Expressed as net energy for CTL, BFL, SHP, GTS and as metabolizable energy for CML and PGS unless stated otherwise.
#'     \describe{
#'       \item{metabolic_energy_req_maintenance}{Numeric. Energy required for
#'       maintenance, defined as the amount of energy needed to keep the animal at
#'       equilibrium such that body energy is neither gained nor lost (MJ/head/day).
#'       Expressed as net energy for CTL, BFL, SHP, GTS and as metabolizable energy for
#'       CML, PGS, and CHK.}
#'       \item{metabolic_energy_req_activity}{Numeric. Energy required for activity,
#'       defined as the amount of energy needed to support animal movement and physical
#'       activity (MJ/head/day). Expressed as net energy for CTL, BFL, SHP, GTS and as
#'       metabolizable energy for CML, PGS, and CHK.}
#'       \item{metabolic_energy_req_growth}{Numeric. Energy required for growth (i.e.,
#'       weight gain) (MJ/head/day). Expressed as net energy for CTL, BFL, SHP, GTS and
#'       as metabolizable energy for CML, PGS, and CHK.}
#'       \item{metabolic_energy_req_lactation}{Numeric. Energy required for lactation (MJ/head/day). Expressed as net energy for CTL, BFL, SHP, GTS and as metabolizable energy for CML and PGS.}
#'       \item{metabolic_energy_req_work}{Numeric. Energy required for work, used to estimate the energy required for draught power for CTL, BFL and CML (MJ/head/day). Assumed to be 0 for other species. Expressed as net energy for CTL, BFL, SHP, GTS and as metabolizable energy for CML and PGS.}
#'       \item{metabolic_energy_req_fibre_production}{Numeric. Energy required for the
#'       synthesis of fibre for SHP, GTS and CML. Assumed to be 0 for other species.
#'       (MJ/head/day). Expressed as net energy for SHP and GTS and as metabolizable
#'       energy for CML.}
#'       \item{metabolic_energy_req_pregnancy}{Numeric. Energy required for pregnancy for pregnant females (MJ/head/day). Expressed as net energy for CTL, BFL, SHP, GTS and as metabolizable energy for CML and PGS.}
#'       \item{net_energy_maintenance_digestible_energy_ratio}{Numeric. Ratio of net energy available for maintenance in the diet to digestible energy consumed (fraction).}
#'       \item{net_energy_growth_digestible_energy_ratio}{Numeric. Ratio of net energy available for growth in the diet to digestible energy consumed (fraction).}
#'       \item{metabolic_energy_req_total}{Numeric. Total daily energy requirement
#'       (MJ/head/day). For CTL, BFL, SHP and GTS this is expressed as gross energy
#'       intake requirement (GE). For CML, PGS and CHK the function returns the summed
#'       daily metabolizable energy requirement.}
#'       \item{ration_intake}{Numeric. Average daily dry matter intake of feed (kg DM/head/day).}
#'     }}
#'     \subsection{Enteric emission variables}{
#'     \describe{
#'       \item{ch4_mitigation_factor}{Numeric. Multiplicative mitigation factor applied to baseline enteric methane (CH4) emissions (dimensionless). If not provided, a default value of \code{1} (no mitigation) is used.}
#'       \item{ch4_conversion_factor_ym}{Numeric. Methane (CH4) conversion factor (ym), representing the percentage of gross energy of the feed ration that is converted to CH4 (percentage).}
#'       \item{ch4_enteric}{Numeric. Average daily enteric methane (CH4) emissions (kg CH4/head/day).}
#'     }}
#'     \subsection{Nitrogen balance variables}{
#'     \describe{
#'       \item{nitrogen_intake}{Numeric. Daily nitrogen intake (kg N/head/day).}
#'       \item{nitrogen_retention}{Numeric. Daily nitrogen retention in animal body tissues and products (e.g., growth, pregnancy, milk...) (kg N/head/day).}
#'       \item{nitrogen_excretion}{Numeric. Daily nitrogen excretion (kg N/head/day).}
#'     }}
#'     \subsection{Manure emission variables}{
#'     \describe{
#'       \item{volatile_solids}{Numeric. Total volatile solids (VS) excreted per animal per day, representing the organic material in livestock manure and consisting of both biodegradable and non-biodegradable fractions (kg VS/head/day).}
#'       \item{ch4_manure_pasture}{Numeric. Methane (CH4) emissions from manure deposited on pasture (kg CH4/head/day).}
#'       \item{ch4_manure_burned}{Numeric. Methane (CH4) emissions from manure burned for fuel (kg CH4/head/day).}
#'       \item{ch4_manure_other}{Numeric. Methane (CH4) emissions from manure management systems, excluding emissions from manure deposited on pasture and burned for fuel (kg CH4/head/day).}
#'       \item{ch4_manure_all_noburn}{Numeric. Methane (CH4) emissions from manure management systems, excluding manure burned for fuel (kg CH4/head/day).}
#'       \item{n2o_manure_pasture_direct}{Numeric. Direct nitrous oxide (N2O) emissions from manure deposited on pasture (kg N2O/head/day).}
#'       \item{n2o_manure_burned_direct}{Numeric. Direct nitrous oxide (N2O) emissions from manure burned for fuel (kg N2O/head/day).}
#'       \item{n2o_manure_other_direct}{Numeric. Direct nitrous oxide (N2O) emissions from manure management systems, excluding emissions from manure deposited on pasture and burned for fuel (kg N2O/head/day).}
#'       \item{n2o_manure_all_noburn_direct}{Numeric. Direct nitrous oxide (N2O) emissions from manure management systems, excluding emissions from manure burned for fuel (kg N2O/head/day).}
#'       \item{n2o_manure_pasture_vol}{Numeric. Indirect nitrous oxide (N2O) emissions resulting from atmospheric deposition of volatilised nitrogen (NH3 and NOx) from manure deposited on pasture (kg N2O/head/day).}
#'       \item{n2o_manure_burned_vol}{Numeric. Indirect nitrous oxide (N2O) emissions resulting from atmospheric deposition of volatilised nitrogen (NH3 and NOx) from manure burned for fuel (kg N2O/head/day).}
#'       \item{n2o_manure_other_vol}{Numeric. Indirect nitrous oxide (N2O) emissions resulting from atmospheric deposition of volatilised nitrogen (NH3 and NOx) from manure management systems, excluding manure deposited on pasture and manure burned for fuel (kg N2O/head/day).}
#'       \item{n2o_manure_all_noburn_vol}{Numeric. Indirect nitrous oxide (N2O) emissions resulting from atmospheric deposition of volatilised nitrogen (NH3 and NOx) from manure management systems, excluding losses from manure burned for fuel (kg N2O/head/day).}
#'       \item{n2o_manure_pasture_leach}{Numeric. Indirect nitrous oxide (N2O) emissions resulting from leaching and runoff of manure nitrogen from manure deposited on pasture (kg N2O/head/day).}
#'       \item{n2o_manure_burned_leach}{Numeric. Indirect nitrous oxide (N2O) emissions resulting from leaching and runoff of manure nitrogen from manure burned for fuel (kg N2O/head/day).}
#'       \item{n2o_manure_other_leach}{Numeric. Indirect nitrous oxide (N2O) emissions resulting from leaching and runoff of manure nitrogen from manure management systems, excluding losses from manure deposited on pasture and manure burned for fuel (kg N2O/head/day).}
#'       \item{n2o_manure_all_noburn_leach}{Numeric. Indirect nitrous oxide (N2O) emissions resulting from leaching and runoff of manure nitrogen from manure management systems, excluding losses from manure burned for fuel (kg N2O/head/day).}
#'       \item{n2o_manure_pasture_indirect}{Numeric. Total indirect nitrous oxide (N2O) emissions from manure deposited on pasture. Includes emissions from atmospheric deposition of volatilised nitrogen (NH3 and NOx) and from leaching and runoff of manure nitrogen (kg N2O/head/day).}
#'       \item{n2o_manure_burned_indirect}{Numeric. Total indirect nitrous oxide (N2O) emissions originating from manure burned for fuel. Includes emissions from atmospheric deposition of volatilised nitrogen (NH3 and NOx) and from leaching and runoff of manure nitrogen (kg N2O/head/day).}
#'       \item{n2o_manure_other_indirect}{Numeric. Total indirect nitrous oxide (N2O) emissions originating from manure management systems, excluding manure deposited on pasture and burned for fuel. Includes emissions from atmospheric deposition of volatilised nitrogen (NH3 and NOx) and from leaching and runoff of manure nitrogen (kg N2O/head/day).}
#'       \item{n2o_manure_pasture_total}{Numeric. Total nitrous oxide emissions from manure deposited on pasture. Includes direct emissions and indirect emissions from volatilisation, leaching, and runoff (kg N2O/head/day).}
#'       \item{n2o_manure_burned_total}{Numeric. Total nitrous oxide emissions (N2O) from manure burned for fuel. Includes direct emissions and indirect emissions from volatilisation, leaching, and runoff (kg N2O/head/day).}
#'       \item{n2o_manure_other_total}{Numeric. Total nitrous oxide (N2O) emissions from manure management systems, excluding manure deposited on pasture and manure burned for fuel. Includes direct emissions and indirect emissions from volatilisation, leaching, and runoff (kg N2O/head/day).}
#'     }}
#'     \subsection{Feed production emission variables}{
#'     \describe{
#'       \item{co2_ration_fertilizer}{Numeric. Diet-level average carbon dioxide (CO2) emission factor from fertilizer manufacture in feed production (g CO2/kg DM).}
#'       \item{co2_ration_pesticides}{Numeric. Diet-level average carbon dioxide (CO2) emission factor from pesticide manufacture in feed production (g CO2/kg DM).}
#'       \item{co2_ration_crop_activities}{Numeric. Diet-level average carbon dioxide (CO2) emission factor from on-field agricultural activities in feed production (g CO2/kg DM).}
#'       \item{co2_ration_luc_nopeat}{Numeric. Diet-level average carbon dioxide (CO2) emission factor from land-use change (excluding peatland drainage) in feed production (g CO2/kg DM).}
#'       \item{co2_ration_luc_peat}{Numeric. Diet-level average carbon dioxide (CO2) emission factor from peatland drainage in feed production (g CO2/kg DM).}
#'       \item{n2o_ration_fertilizer}{Numeric. Diet-level average nitrous oxide (N2O) emission factor from fertilizer use in feed production (g N2O/kg DM).}
#'       \item{n2o_ration_manure_applied}{Numeric. Diet-level average nitrous oxide (N2O) emission factor from manure applied to or deposited on soil in feed production (g N2O/kg DM).}
#'       \item{n2o_ration_crop_residues}{Numeric. Diet-level average nitrous oxide (N2O) emission factor from crop residues decomposition in feed production (g N2O/kg DM).}
#'       \item{ch4_ration_rice}{Numeric. Diet-level average methane (CH4) emission factor from rice cultivation in feed production (g CH4/kg DM).}
#'     }}
#'     \subsection{Production variables}{
#'     \describe{
#'       \item{milk_production_mass_cohort}{Numeric. Total milk production produced over the assessment period (kg/cohort/assessment period).}
#'       \item{milk_production_protein_cohort}{Numeric. Total milk protein production produced over the assessment period (kg protein/cohort/assessment period).}
#'       \item{milk_production_fpcm_cohort}{Numeric. Total fat-protein-corrected milk (FPCM) produced over the assessment period (kg/cohort/assessment period).}
#'       \item{fibre_production_cohort}{Numeric. Total fibre produced over the assessment period by cohort (kg/cohort/assessment period).}
#'       \item{meat_production_live_weight_cohort}{Numeric. Total meat produced as live weight over the assessment period by cohort (kg/cohort/assessment period).}
#'       \item{meat_production_carcass_weight_cohort}{Numeric. Total meat as carcass weight (excluding organs, and other by-products after dressing) produced over the assessment period by cohort (kg/cohort/assessment period).}
#'       \item{meat_production_bone_free_meat_cohort}{Numeric. Total bone-free-meat (excluding bones, organs, and other by-products after dressing and bone removal) produced over the assessment period by cohort (kg/cohort/assessment period).}
#'       \item{meat_production_protein_cohort}{Numeric. Total meat protein (excluding bones, organs, and other by-products after dressing and bone removal) produced over the assessment period by cohort (kg protein/cohort/assessment period).}
#'       \item{egg_production_number_cohort}{Numeric. Total egg output over the assessment period by cohort (eggs/cohort/assessment period).}
#'       \item{egg_production_mass_cohort}{Numeric. Total egg mass produced over the assessment period by cohort (kg/cohort/assessment period).}
#'       \item{egg_production_protein_cohort}{Numeric. Total egg protein output over the assessment period by cohort (kg protein/cohort/assessment period).}
#'     }}
#'     \subsection{Allocation variables}{
#'     \describe{
#'       \item{milk_allocation_energy}{Numeric. Energy required to produce total milk output by cohort (MJ/cohort/assessment period). Non-zero values are applicable only to milk-producing species and cohorts (species = CTL, BFL, CML, SHP, GTS; cohorts = FA). All other species-cohort combinations are assigned a value of 0.}
#'       \item{meat_allocation_energy}{Numeric. Energy required by a given sex-age cohort for total meat output by cohort during the assessment period, equal to the energy needed to produce all live-weight gain to reach the target slaughter weight (MJ/cohort/assessment period).}
#'       \item{fibre_allocation_energy}{Numeric. Energy required to produce all fibre output by cohort (MJ/cohort/assessment period).}
#'       \item{work_allocation_energy}{Numeric. Energy required to provide all draught power (traction/work) by cohort (MJ/cohort/assessment period).}
#'       \item{egg_allocation_energy}{Numeric. Energy required to produce all eggs during the assessment period by cohort (MJ/cohort/assessment period).}
#'     }}
#'   }
#'   \item{herd_level_results}{A herd-level \code{data.table}. When
#'     \code{has_herd_structure = FALSE}, this is the output from
#'     \code{\link{run_all_herd_module}} and may therefore contain:
#'     \describe{
#'       \item{growth_rate_herd}{Numeric. Annualized growth rate based on the change
#'       in total herd size over the final day of the demographic simulation (fraction).
#'       Returned when the demographic herd module is run.}
#'       \item{cohort_stock_fem_annual_nondemo}{Numeric. Annual number of female animals entering the non-demographic pathway (`FN`) over the 365-time horizon (# heads). When both demographic and non-demographic modules are run, this is derived internally from the demographic calculations.}
#'       \item{cohort_stock_mal_annual_nondemo}{Numeric. Annual number of male animals entering the non-demographic pathway (`MN`) over the 365-time horizon (# heads). When both demographic and non-demographic modules are run, this is derived internally from the demographic calculations.}
#'       \item{rest_between_nondemo_cycles_duration}{Numeric. Duration of the resting or
#'       empty phase between non-demographic cycles (days). Use \code{0} when there is
#'       no rest between cycles.}
#'       \item{total_nondemo_fem_duration_days}{Numeric. Total duration of the productive non-demographic phases assigned to the female non-demographic cohort block (`FN`) (days).}
#'       \item{total_nondemo_mal_duration_days}{Numeric. Total duration of the productive non-demographic phases assigned to the male non-demographic cohort block (`MN`) (days).}
#'     }
#'     When \code{has_herd_structure = TRUE}, the supplied
#'     \code{herd_level_data} is returned unchanged.}
#'   \item{allocation_long}{A herd-level \code{data.table} in long format with
#'     one row per herd \eqn{\times}{x} commodity \eqn{\times}{x} emission
#'     source:
#'     \describe{
#'       \item{herd_id}{Character. Unique identifier for the herd.}
#'       \item{species_short}{Character. Species code.}
#'       \item{variable_name}{Character. Emission variable name (e.g.
#'         \code{"ch4_enteric"}, \code{"n2o_manure_pasture_direct"}).}
#'       \item{commodity_name}{Character. List of commodity categories to which emissions may be allocated.
#'         List = c("Other", "Milk", "Meat", "Fibre", "Work", "Eggs")}
#'       \item{commodity_type}{Character. Commodity (commodity_name) grouping, either
#'         \code{"Edible"} or \code{"Non-Edible"}.}
#'       \item{allocation_share}{Numeric. Allocation share for this
#'         commodity-emission combination (fraction).}
#'     }}
#'   \item{aggregation_results}{A named list from
#'     \code{\link{run_aggregation_module}} with elements
#'     \code{results_emissions}, \code{results_feed},
#'     \code{results_production}, and \code{results_nitrogen}. These tables
#'     summarise herd-level emissions, feed intake, production, and nitrogen
#'     balance, all scaled to the assessment duration.}
#' }
#'
#' @details
#' The GLEAM package implements the core computational engine of the Global
#' Livestock Environmental Assessment Model (GLEAM), developed by the Food and
#' Agriculture Organization of the United Nations (FAO). It provides a modular
#' workflow for quantifying greenhouse gas emissions from livestock systems using
#' a Life Cycle Assessment (LCA) approach based on the IPCC Tier 2 methodology.
#'
#' The pipeline covers seven species (CTL, BFL, CML, SHP, GTS, PGS, CHK).
#' Within each herd, animals are organised into the six demographic sex-age
#' cohorts (\code{FJ}, \code{FS}, \code{FA}, \code{MJ}, \code{MS}, \code{MA}),
#' with optional non-demographic cohorts (\code{FN}, \code{MN}) when the
#' non-demographic herd module is used. These identifiers are
#' used consistently across all modules.
#'
#' The assessment period is specified in days via \code{simulation_duration}
#' (typically 365). Intermediate per-head-per-day variables are carried through
#' the cohort workflow and scaled to cohort and herd totals in the final
#' aggregation step.
#'
#' When using feed tables, supply a matching ration for each cohort and
#' productive phase. For \code{emissions_scope = "direct"}, you can instead
#' supply six columns in \code{cohort_level_data} and omit both feed tables.
#' These columns are \code{ration_gross_energy}, \code{ration_metabolizable_energy},
#' \code{ration_nitrogen}, \code{ration_digestibility_fraction},
#' \code{ration_urinary_energy_fraction} and \code{ration_ash}.
#' For each supplied ration, metabolizable energy must be at most gross
#' energy, and the digestibility fraction must be greater than 0 and at most 1.
#'
#' \subsection{Pipeline sequence}{
#' \enumerate{
#'   \item If \code{has_herd_structure = FALSE}, generate herd structure with
#'     \code{\link{run_all_herd_module}} using the selected
#'     \code{run_demographic} and \code{run_nondemographic} switches; otherwise
#'     use supplied tables directly.
#'   \item Compute cohort weights (\code{\link{run_weights_module}}).
#'   \item Use the supplied ration quality or calculate it with
#'     \code{\link{run_ration_quality_module}}.
#'   \item Compute energy requirements and dry matter intake
#'     (\code{\link{run_metabolic_energy_req_module}}).
#'   \item Compute enteric CH4
#'     (\code{\link{run_emissions_enteric_module}}).
#'   \item Compute nitrogen balance
#'     (\code{\link{run_nitrogen_balance_module}}).
#'   \item Compute manure emissions
#'     (\code{\link{run_emissions_manure_module}}).
#'   \item For \code{emissions_scope = "all"}, summarise feed production emissions
#'     (\code{\link{run_emissions_ration_module}}) and merge into the cohort
#'     table.
#'   \item Unless \code{emission_factors_only = TRUE}, compute production outputs
#'     (\code{\link{run_production_module}}).
#'   \item Compute allocation (\code{\link{run_allocation_module}}).
#'   \item Aggregate to herd-level results and CO2-eq
#'     (\code{\link{run_aggregation_module}}).
#' }}
#'
#' All inputs containing \code{herd_id} must refer to the same herd set.
#' Validation blocks variables that are expected to be produced internally.
#' Use \code{\link{check_required_parameter}} to list required columns before
#' preparing inputs for the selected species, cohorts, and herd workflow.
#'
#' @seealso
#' \code{\link{run_all_herd_module}},
#' \code{\link{run_demographic_herd_module}},
#' \code{\link{run_weights_module}},
#' \code{\link{run_ration_quality_module}},
#' \code{\link{run_metabolic_energy_req_module}},
#' \code{\link{run_emissions_enteric_module}},
#' \code{\link{run_nitrogen_balance_module}},
#' \code{\link{run_emissions_manure_module}},
#' \code{\link{run_emissions_ration_module}},
#' \code{\link{run_production_module}},
#' \code{\link{run_allocation_module}},
#' \code{\link{run_aggregation_module}}
#'
#' @examples
#' # Example 1: You do NOT have herd structure - use combined demographic and
#' # non-demographic cohort input for herd simulation. Pipeline runs herd
#' # simulation first, then the rest of the pipeline.
#' # The demographic module supplies juveniles to the FN and MN cohorts.
#'
#' # Example 1a. Simulate mixed herds and calculate all emissions (the default).
#' \dontrun{
#' path_run_gleam_examples <- system.file("extdata/run_gleam_examples", package = "gleam")
#'
#' master_chrt_lvl_no_structure_dt <- data.table::fread(file.path(
#'   path_run_gleam_examples, "master_chrt_lvl_no_structure_mixed_data.csv"
#' ))
#' master_hrd_lvl_dt <- data.table::fread(
#'   file.path(path_run_gleam_examples, "master_hrd_lvl_mixed_data.csv")
#' )
#' feed_rations_chrt_dt <- data.table::fread(
#'   file.path(path_run_gleam_examples, "feed_rations_share_chrt.csv")
#' )
#' feed_params_dt <- data.table::fread(system.file(
#'   "extdata/run_gleam_examples/feed_quality.csv",
#'   package = "gleam"
#' ))
#' feed_emissions_dt <- data.table::fread(system.file(
#'   "extdata/run_gleam_examples/feed_emission_factors.csv",
#'   package = "gleam"
#' ))
#' manure_management_system_fraction_dt <- data.table::fread(
#'   file.path(path_run_gleam_examples, "manure_management_system_fraction.csv")
#' )
#' manure_management_system_factors_dt <- data.table::fread(
#'   file.path(path_run_gleam_examples, "manure_management_system_factors.csv")
#' )
#'
#' results <- run_gleam(
#'   has_herd_structure = FALSE,
#'   run_demographic = TRUE,
#'   run_nondemographic = TRUE,
#'   cohort_level_data = master_chrt_lvl_no_structure_dt,
#'   herd_level_data = master_hrd_lvl_dt,
#'   feed_rations = feed_rations_chrt_dt,
#'   feed_params = feed_params_dt,
#'   feed_emissions = feed_emissions_dt,
#'   manure_management_system_fraction = manure_management_system_fraction_dt,
#'   manure_management_system_factors = manure_management_system_factors_dt,
#'   simulation_duration = 365
#' )
#' names(results)
#'
#' # In herd 1, adult cows have no weight gain, so all retained nitrogen
#' # comes from milk. Both values are in kg N per adult cow per day.
#' cows <- subset(results$cohort_level_results, herd_id == 1 & cohort_short == "FA")
#' with(cows, c(
#'   milk_n = milk_production_protein_cohort / 6.25 / cohort_stock_size / 365,
#'   retained_n = nitrogen_retention
#' ))
#'
#' # Example 1b. Simulate mixed herds and calculate direct emissions only.
#' # Keep the feed rations and nutritional parameters. Omit feed_emissions.
#' direct <- run_gleam(
#'   cohort_level_data = master_chrt_lvl_no_structure_dt,
#'   herd_level_data = master_hrd_lvl_dt,
#'   feed_rations = feed_rations_chrt_dt,
#'   feed_params = feed_params_dt,
#'   manure_management_system_fraction = manure_management_system_fraction_dt,
#'   manure_management_system_factors = manure_management_system_factors_dt,
#'   emissions_scope = "direct"
#' )
#' head(direct$aggregation_results$results_emissions)
#' }
#'
#' # Example 2: Non-demographic-only simulation of CHK layers and broilers.
#' # The cohort file contains only FN/MN cohorts.
#' \dontrun{
#' path_run_gleam_examples <- system.file("extdata/run_gleam_examples", package = "gleam")
#'
#' master_chrt_lvl_no_structure_dt <- data.table::fread(file.path(
#'   path_run_gleam_examples, "master_chrt_lvl_no_structure_nondemo_data.csv"
#' ))
#' master_hrd_lvl_dt <- data.table::fread(file.path(
#'   path_run_gleam_examples, "master_hrd_lvl_nondemo_data.csv"
#'   ))
#' feed_rations_chrt_dt <- data.table::fread(
#'   file.path(path_run_gleam_examples, "feed_rations_share_chrt_nondemo.csv")
#' )
#' feed_params_dt <- data.table::fread(
#'   file.path(path_run_gleam_examples, "feed_quality.csv")
#' )
#' feed_emissions_dt <- data.table::fread(
#'   file.path(path_run_gleam_examples, "feed_emission_factors.csv")
#' )
#' manure_management_system_fraction_dt <- data.table::fread(file.path(
#'   path_run_gleam_examples, "manure_management_system_fraction_nondemo.csv"
#' ))
#' manure_management_system_factors_dt <- data.table::fread(file.path(
#'   path_run_gleam_examples, "manure_management_system_factors_nondemo.csv"
#' ))
#'
#' results <- run_gleam(
#'   has_herd_structure = FALSE,
#'   run_demographic = FALSE,
#'   run_nondemographic = TRUE,
#'   cohort_level_data = master_chrt_lvl_no_structure_dt,
#'   herd_level_data = master_hrd_lvl_dt,
#'   feed_rations = feed_rations_chrt_dt,
#'   feed_params = feed_params_dt,
#'   feed_emissions = feed_emissions_dt,
#'   manure_management_system_fraction = manure_management_system_fraction_dt,
#'   manure_management_system_factors = manure_management_system_factors_dt,
#'   simulation_duration = 365,
#'   show_indicator = TRUE
#' )
#' names(results)
#' }
#'
#' # Example 3: You already HAVE herd structure - use cohort table and skip herd simulation.
#' # Pipeline skips herd simulation and uses this as the starting cohort table.
#' # The cohort file already supplies cohort_stock_size and offtake_heads_assessment.
#' \dontrun{
#' path_run_gleam_examples <- system.file("extdata/run_gleam_examples", package = "gleam")
#'
#' master_chrt_lvl_structure_dt <- data.table::fread(file.path(
#'   path_run_gleam_examples, "master_chrt_lvl_structure_data.csv"
#' ))
#' master_hrd_lvl_dt <- data.table::fread(
#' file.path(path_run_gleam_examples, "master_hrd_lvl_structure_data.csv")
#' )
#' feed_rations_chrt_dt <- data.table::fread(file.path(
#'   path_run_gleam_examples, "feed_rations_share_chrt.csv"
#' ))
#' feed_params_dt <- data.table::fread(file.path(
#'   path_run_gleam_examples, "feed_quality.csv"
#' ))
#' feed_emissions_dt <- data.table::fread(file.path(
#'   path_run_gleam_examples, "feed_emission_factors.csv"
#' ))
#' manure_management_system_fraction_dt <- data.table::fread(
#'   file.path(path_run_gleam_examples, "manure_management_system_fraction.csv")
#' )
#' manure_management_system_factors_dt <- data.table::fread(
#'   file.path(path_run_gleam_examples, "manure_management_system_factors.csv")
#' )
#'
#' results <- run_gleam(
#'   has_herd_structure = TRUE,
#'   run_demographic = FALSE,
#'   run_nondemographic = FALSE,
#'   cohort_level_data = master_chrt_lvl_structure_dt,
#'   herd_level_data = master_hrd_lvl_dt,
#'   feed_rations = feed_rations_chrt_dt,
#'   feed_params = feed_params_dt,
#'   feed_emissions = feed_emissions_dt,
#'   manure_management_system_fraction = manure_management_system_fraction_dt,
#'   manure_management_system_factors = manure_management_system_factors_dt,
#'   simulation_duration = 365,
#'   show_indicator = TRUE
#' )
#' names(results)
#' }
#'
#' # Example 4. Calculate direct emissions with supplied herd structure and
#' # ration quality. The cohort table already contains all six ration quality
#' # columns, so no feed tables are needed.
#' \dontrun{
#' path_run_modules_examples <- system.file("extdata/run_modules_examples", package = "gleam")
#' cohort_dt <- data.table::fread(file.path(
#'   path_run_modules_examples, "emissions_direct_input_chrt_structure_quality_data.csv"
#' ))
#' herd_dt <- data.table::fread(file.path(
#'   path_run_modules_examples, "emissions_direct_input_hrd_data.csv"
#' ))
#' mms_fraction_dt <- data.table::fread(file.path(
#'   path_run_modules_examples, "manure_management_system_fraction.csv"
#' ))[herd_id %in% herd_dt$herd_id]
#' mms_factors_dt <- data.table::fread(file.path(
#'   path_run_modules_examples, "manure_management_system_factors.csv"
#' ))[herd_id %in% herd_dt$herd_id]
#'
#' direct <- run_gleam(
#'   has_herd_structure = TRUE,
#'   cohort_level_data = cohort_dt,
#'   herd_level_data = herd_dt,
#'   manure_management_system_fraction = mms_fraction_dt,
#'   manure_management_system_factors = mms_factors_dt,
#'   emissions_scope = "direct"
#' )
#' head(direct$aggregation_results$results_emissions)
#' }
#' @export
run_gleam <- function(
    has_herd_structure = FALSE,
    run_demographic = TRUE,
    run_nondemographic = TRUE,
    cohort_level_data,
    herd_level_data,
    feed_rations = NULL,
    feed_params = NULL,
    feed_emissions = NULL,
    manure_management_system_fraction,
    manure_management_system_factors,
    simulation_duration = 365,
    global_warming_potential_set = "AR6",
    show_indicator = TRUE,
    validate_inputs = TRUE,
    emissions_scope = "all",
    emission_factors_only = FALSE
) {
  restore_validation <- setup_validation(validate_inputs, new_cache = TRUE)
  on.exit(restore_validation(), add = TRUE)
  emissions_scope <- match.arg(emissions_scope, c("all", "direct"))

  # --- Step 1: Validate inputs ------------------------------------------------
  validate_run_gleam_inputs(
    has_herd_structure = has_herd_structure,
    cohort_level_data = cohort_level_data,
    herd_level_data = herd_level_data,
    feed_rations = feed_rations,
    feed_params = feed_params,
    feed_emissions = feed_emissions,
    manure_management_system_fraction = manure_management_system_fraction,
    manure_management_system_factors = manure_management_system_factors,
    simulation_duration = simulation_duration,
    global_warming_potential_set = global_warming_potential_set,
    emissions_scope = emissions_scope,
    emission_factors_only = emission_factors_only
  )

  # Show progress indicator if requested
  if (show_indicator) {
    cli::cli_h1("\U1F552 Running GLEAM pipeline\U2026")
  }

  # --- Step 2: Run herd simulation (or use provided structure) ----------------
  if (has_herd_structure) {
    gleam_chrt_data <- data.table::as.data.table(cohort_level_data)
    gleam_hrd_data <- data.table::as.data.table(herd_level_data)
  } else {
    herd_results <- run_all_herd_module(
      cohort_level_data = cohort_level_data,
      herd_level_data = herd_level_data,
      simulation_duration = simulation_duration,
      show_indicator = show_indicator,
      run_demographic = run_demographic,
      run_nondemographic = run_nondemographic,
      validate_inputs = validate_inputs
    )
    gleam_chrt_data <- herd_results$cohort_level_results
    gleam_hrd_data <- herd_results$herd_level_results
  }

  # Optional nondemographic herd inputs are only needed for FN/MN cohorts, but
  # downstream joins expect the columns to exist when present in the schema.
  optional_nondemo_hrd_cols <- c(
    "prop_nondemo_fem_juv",
    "prop_nondemo_mal_juv",
    "rest_between_nondemo_cycles_duration",
    "live_weight_female_nondemographic_start",
    "live_weight_male_nondemographic_start",
    "live_weight_female_nondemographic_end",
    "live_weight_male_nondemographic_end"
  )
  missing_optional_nondemo_cols <- setdiff(optional_nondemo_hrd_cols, names(gleam_hrd_data))
  if (length(missing_optional_nondemo_cols) > 0) {
    gleam_hrd_data[, (missing_optional_nondemo_cols) := NA_real_]
  }

  if (!has_herd_structure && isTRUE(run_demographic) && isTRUE(run_nondemographic)) {
    # Diverted chicks enter fattening at hatch weight. Other animals enter at weaning weight.
    gleam_hrd_data[
      !is.na(prop_nondemo_mal_juv) & prop_nondemo_mal_juv > 0,
      live_weight_male_nondemographic_start := ifelse(
        species_short == "CHK", live_weight_at_birth, live_weight_at_weaning
      )
    ]
    gleam_hrd_data[
      is.na(prop_nondemo_mal_juv) | prop_nondemo_mal_juv <= 0,
      live_weight_male_nondemographic_start := NA_real_
    ]

    gleam_hrd_data[
      !is.na(prop_nondemo_fem_juv) & prop_nondemo_fem_juv > 0,
      live_weight_female_nondemographic_start := ifelse(
        species_short == "CHK", live_weight_at_birth, live_weight_at_weaning
      )
    ]
    gleam_hrd_data[
      is.na(prop_nondemo_fem_juv) | prop_nondemo_fem_juv <= 0,
      live_weight_female_nondemographic_start := NA_real_
    ]
  }

  # --- Step 3: Run weights at cohort level ------------------------------------
  weights_results <- run_weights_module(
    cohort_level_data = gleam_chrt_data,
    herd_level_data = gleam_hrd_data,
    show_indicator = show_indicator,
    validate_inputs = validate_inputs
  )

  gleam_chrt_data <- weights_results$cohort_level_results

  # --- Step 4: Summarize feed rations or use the supplied ration quality -----
  ration_join_cols <- c("herd_id", "species_short", "cohort_short", "nondemo_productive_phase_id")
  if (!is.null(feed_rations)) {
    # Use the same demographic join keys for ration quality and feed emissions.
    if (!"nondemo_productive_phase_id" %in% names(feed_rations)) {
      feed_rations <- data.table::copy(feed_rations)
      feed_rations[, nondemo_productive_phase_id := NA_real_]
    }
    feed_rations_summary <- run_ration_quality_module(
      rations_share = feed_rations,
      feed_params = feed_params,
      show_indicator = show_indicator,
      validate_inputs = validate_inputs
    )

    missing_rations <- gleam_chrt_data[
      !feed_rations_summary, on = ration_join_cols, ration_join_cols, with = FALSE
    ]
    if (nrow(missing_rations) > 0L) {
      missing_keys <- format_missing_row_keys(missing_rations)
      cli::cli_abort(
        "Missing feed rations for cohort rows {.val {missing_keys}}. Supply a ration for each listed cohort."
      )
    }

    gleam_chrt_data <- merge(
      gleam_chrt_data,
      feed_rations_summary,
      by = ration_join_cols,
      all.x = TRUE
    )
  }

  # --- Step 5: Run energy requirements and DMI --------------------------------
  gleam_chrt_data <- run_metabolic_energy_req_module(
    cohort_level_data = gleam_chrt_data,
    herd_level_data = gleam_hrd_data,
    show_indicator = show_indicator,
    validate_inputs = validate_inputs
  )

  # --- Step 6: Run enteric methane direct emissions ---------------------------
  # ch4_mitigation_factor is optional cohort-level input
  gleam_chrt_data <- run_emissions_enteric_module(
    cohort_level_data = gleam_chrt_data,
    show_indicator = show_indicator,
    validate_inputs = validate_inputs
  )

  # --- Step 7: Run nitrogen balance -------------------------------------------
  gleam_chrt_data <- run_nitrogen_balance_module(
    cohort_level_data = gleam_chrt_data,
    herd_level_data = gleam_hrd_data,
    show_indicator = show_indicator,
    validate_inputs = validate_inputs
  )

  # --- Step 8: Run direct emissions from manure management systems ------------
  gleam_chrt_data <- run_emissions_manure_module(
    cohort_level_data = gleam_chrt_data,
    manure_management_system_fraction = manure_management_system_fraction,
    manure_management_system_factors = manure_management_system_factors,
    show_indicator = show_indicator,
    validate_inputs = validate_inputs
  )

  # --- Step 9: Run feed emissions (diet-level emission factors) ---------------
  if (emissions_scope == "all") {
    feed_emissions_summary <- run_emissions_ration_module(
      rations_share = feed_rations,
      feed_emissions = feed_emissions,
      show_indicator = show_indicator,
      validate_inputs = validate_inputs
    )
    gleam_chrt_data <- merge(
      gleam_chrt_data,
      feed_emissions_summary,
      by = ration_join_cols
    )
  }

  allocation_long <- NULL
  aggregation_results <- NULL
  if (!emission_factors_only) {
    # --- Step 10: Run production (milk, fibre, meat) at cohort level ------------
    gleam_chrt_data <- run_production_module(
      cohort_level_data = gleam_chrt_data,
      herd_level_data = gleam_hrd_data,
      simulation_duration = simulation_duration,
      show_indicator = show_indicator,
      validate_inputs = validate_inputs
    )

    # --- Step 11: Run allocation (energy allocation terms and commodity shares) ------------
    allocation_results <- run_allocation_module(
      cohort_level_data = gleam_chrt_data,
      herd_level_data = gleam_hrd_data,
      simulation_duration = simulation_duration,
      show_indicator = show_indicator,
      validate_inputs = validate_inputs
    )
    gleam_chrt_data <- allocation_results$cohort_allocation_inputs
    allocation_long <- allocation_results$allocation_long
    if (emissions_scope == "direct") {
      feed_sources <- sapply(gleam_feed_emissions_meta, `[[`, "emissions_source")
      allocation_long <- allocation_long[!variable_name %in% feed_sources]
    }

    # --- Step 12: Run aggregation (herd-level totals, allocated emissions in CO2eq) ----
    aggregation_results <- run_aggregation_module(
      cohort_level_data = gleam_chrt_data,
      allocation_herd_long = allocation_long,
      simulation_duration = simulation_duration,
      global_warming_potential_set = global_warming_potential_set,
      show_indicator = show_indicator,
      validate_inputs = validate_inputs
    )
  }

  # Clear progress indicator if it was shown
  if (show_indicator) {
    cli::cli_status_clear()
    cli::cli_rule()
    cli::cli_alert_success("{.strong GLEAM pipeline complete.}")
  }

  return(
    list(
      cohort_level_results = gleam_chrt_data,
      herd_level_results = gleam_hrd_data,
      allocation_long = allocation_long,
      aggregation_results = aggregation_results
    )
  )
}
