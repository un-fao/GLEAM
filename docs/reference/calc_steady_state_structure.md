# Calculate steady-state population structure

This function simulates the demographic herd one day at a time to
estimate its sex–age composition and growth rate. It tracks changes in
herd size and cohort shares based on mortality, offtake, ageing,
fecundity and diversion to non-demographic herds such as fattening
operations.

## Usage

``` r
calc_steady_state_structure(
  initial_herd_structure = c(FJ = 100, FS = 50, FA = 30, MJ = 100, MS = 50, MA = 30),
  cohort_share_tolerance = 0.001,
  fecundity_female,
  fecundity_male,
  probability_death,
  probability_offtake,
  probability_growth,
  proportion_nondemographic
)
```

## Arguments

- initial_herd_structure:

  Named numeric vector of length 6. Initial number of individuals in
  each of the 6 sex-age classes used to bootstrap the steady-state
  simulation (# heads). The required names are `FJ`, `FS`, `FA`, `MJ`,
  `MS`, and `MA`. Defaults to the Dynmod starting population of 100
  juveniles, 50 sub-adults, and 30 adults for each sex.

- cohort_share_tolerance:

  Numeric. Maximum absolute change in each of the six reported cohort
  shares between one day and the same day a year earlier (fraction of
  the herd), with newborns grouped into juveniles. Defaults to `0.001`
  (0.1 percentage points). A slowly changing share can meet this yearly
  threshold while still far from its long-run value.

- fecundity_female:

  Numeric. Daily number of female offspring per adult female (#
  offspring/day)

- fecundity_male:

  Numeric. Daily number of male offspring per adult female (#
  offspring/day)

- probability_death:

  Named numeric vector of length 10. Probability of animal dying within
  the model time interval for 10 cohorts (fraction) (cohorts= `FB`:
  Female Birth, `FJ`: Female Juvenile, `FS`: Female Sub-adult, `FA`:
  Female Adult, `FC`: Female Culling, `MB`: Male Birth, `MJ`: Male
  Juvenile, `MS`: Male Sub-adult, `MA`: Male Adult, `MC`: Male Culling).

- probability_offtake:

  Named numeric vector of length 10. Probability that an animal will be
  removed from the herd within the model time interval for 10 cohorts
  (fraction). (cohorts= `FB`: Female Birth, `FJ`: Female Juvenile, `FS`:
  Female Sub-adult, `FA`: Female Adult, `FC`: Female Culling, `MB`: Male
  Birth, `MJ`: Male Juvenile, `MS`: Male Sub-adult, `MA`: Male Adult,
  `MC`: Male Culling).

- probability_growth:

  Named numeric vector of length 10. Probability of growing into the
  next age class for 10 cohorts (fraction) (cohorts= `FB`: Female Birth,
  `FJ`: Female Juvenile, `FS`: Female Sub-adult, `FA`: Female Adult,
  `FC`: Female Culling, `MB`: Male Birth, `MJ`: Male Juvenile, `MS`:
  Male Sub-adult, `MA`: Male Adult, `MC`: Male Culling).

- proportion_nondemographic:

  Named numeric vector of length 6. Fraction of animals diverted from
  the demographic pathway into the non-demographic pathway for 6
  demographic cohorts (fraction). (cohorts= `FJ`, `FS`, `FA`, `MJ`,
  `MS`, `MA`).

## Value

A named list with:

- days_herd_simulation:

  Numeric. Number of days simulated (365 to 36,500), including runs that
  stop with a warning.

- herd_structure:

  Named numeric vector of length 8. Shares of the herd on the final
  simulated day, with newborns separate (`FB`, `FJ`, `FS`, `FA`, `MB`,
  `MJ`, `MS`, `MA`). The shares sum to 1.

- cohort_share:

  Named numeric vector of length 6. Shares on the final simulated day
  (`FJ`, `FS`, `FA`, `MJ`, `MS`, `MA`), with newborns included in `FJ`
  and `MJ`. The shares sum to 1.

- growth_rate_herd:

  Numeric. Annualized growth rate based on the change in total stock
  over the final day (fraction).

- size_unscaled:

  Named numeric vector of length 6. Number of animals in each grouped
  cohort on the final simulated day, before scaling to the observed herd
  total.

This function is part of the
[`run_demographic_herd_module()`](https://un-fao.github.io/GLEAM/reference/run_demographic_herd_module.md).

## Details

A herd can grow or shrink while its age and sex composition remains the
same. The function checks how much this composition changes over a year.

**Starting herd.** By default, the herd contains 100 juveniles, 50
sub-adults and 30 adults of each sex. Births are calculated from the
number of adult females and the daily fecundity rates. Newborns are
tracked separately.

**Daily changes.** Each day, animals may die, be removed through
offtake, move to the next age group or leave the demographic herd (e.g.
to enter a fattening herd). Surviving newborns become juveniles, and new
births are calculated. The function updates herd size and the proportion
of animals in each group (cohort shares). Annual growth is estimated by
applying the final daily growth rate over 365 days.

**Stability.** From day 365 onwards, the function compares cohort shares
with those of one year earlier. By default, a share is stable if it
changes by no more than 0.1 percentage points
(`cohort_share_tolerance = 0.001`). For example, a share of 30% one year
ago is considered stable if it is now between 29.9% and 30.1%.

**Stopping rules.** The function checks the following rules in order
each day:

1.  Stop if all six age and sex groups have stable shares of the whole
    herd. Newborns are counted as juveniles of the same sex.

2.  If the female population declines at least as fast as a non-empty
    male cohort loses animals, check each female age group as a share of
    all females. Stop with a warning if all three shares meet the same
    yearly threshold.

3.  If neither condition is met after 100 years (36,500 days), return
    the current shares with a warning.

**Why check females separately?** In a shrinking herd, males may become
increasingly dominant simply because they remain in the herd longer than
females. For example, if the female herd declines by 1% per day and at
least 99% of the males in any group remain in that group each day, rule
2 applies. In this situation, the female age composition may stabilize
while the overall herd composition continues to change. A warning is
issued even if the whole-herd stability check is satisfied.

## See also

[`run_demographic_herd_module()`](https://un-fao.github.io/GLEAM/reference/run_demographic_herd_module.md)
