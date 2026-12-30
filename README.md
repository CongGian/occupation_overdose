# Trends in Drug Overdose Mortality by Usual Occupation in the United States

**Cong Gian · Indiana University Bloomington**

This version covers calendar years 2023 and 2024. Both analyses require restricted National Vital Statistics System (NVSS) mortality records. The public files lack the geographic identifiers required to implement the study exclusions. The repository contains source code and this README only.

## Study population

| Component | Geographic definition |
|---|---|
| Mortality | Both the state of residence and the state of death must be among the 50 states. The District of Columbia and all territories are excluded in both fields. A resident of a state who died in DC is therefore excluded. |
| Current Population Survey (CPS) and American Community Survey (ACS) | State of residence in the 50 states, including Alaska and Hawaii, for national employment, standardization, earnings and matching. This restriction applies to every survey year and to replicate weights. |
| Local comparisons | County of residence in the 48 contiguous states for deaths, matched to survey areas in those states. Standard errors are clustered by state. |

The outcome is death from drug poisoning of any intent among adults aged 18 through 65 years. Underlying ICD-10 codes are X40–X44, X60–X64, X85 and Y10–Y14. Any record-axis mention of T40.4 identifies involvement of synthetic opioids other than methadone. The numerator uses usual occupation from the death certificate. The denominator estimates currently employed civilians. The rates describe mortality relative to workforce size. Employment at death is unknown.

The six historical groups are the occupations with the highest age-adjusted rates in [CDC surveillance for 2020](https://doi.org/10.15585/mmwr.mm7129a5). The estimates in this repository use the study geography above. The geographic restriction and earnings comparisons were selected after initial analyses. Interpret the comparisons as exploratory.

## Replication

Open the repository root in each application. Use Stata 17 or newer with built-in Mata and R with `data.table`, `haven`, `arrow` and `tidyselect`. The study used Stata/MP 19 and R 4.5.1. Use separate, existing absolute directories outside the repository. Substitute local paths in the examples. Store private data, temporary files, logs and results only in locations covered by the data agreement.

### 1. Stage the public Census files

On an internet-connected machine, start Stata without any restricted data or restricted session settings and run

```stata
do run.do census "/path/to/public_staging"
```

This command retrieves and verifies 29 public files. If those files are already available, the download step is optional. Transfer only the `raw` folder into a fresh approved offline workspace, following institutional transfer procedures. The offline run checks byte counts and checksums again. The [Census manifest](code/census_sources.do) supplies every URL, expected filename, file length, SHA-256 digest and Stata checksum.

| Source | Years | Files | Use |
|---|---|---|---|
| [CPS Basic Monthly](https://www.census.gov/data/datasets/time-series/demo/cps/cps-basic.html) | 2023–2024 | 24 | Annual employment and rotation-cohort variation |
| [ACS 1-year PUMS](https://www.census.gov/programs-surveys/acs/microdata.html) | 2019, 2022–2024 | 4 | Pay, workforce, demographic strata and replicate weights |
| [Census tract-to-PUMA relationship](https://www.census.gov/programs-surveys/geography/guidance/geo-areas/pumas.html) | 2020 | 1 | Unions of counties and public use microdata areas |

### 2. Prepare mortality in R

Obtain authorization for the [NCHS restricted All Counties mortality files](https://www.cdc.gov/nchs/nvss/nvss-restricted-data.htm). Each annual input must contain all ages, all causes and all 12 months. Use one file or a directory of nonoverlapping annual Parquet parts. The tested extract uses the field names and coding below. The CSV and SAS alternatives require equivalent fields. Adapt the reader for other layouts before running. Set paths in the approved session only.

```r
Sys.setenv(OD_RESTRICTED = "YES",
           OD_WORKSPACE = "/approved/study",
           OD_NVSS_2023 = "/approved/nvss/2023",
           OD_NVSS_2024 = "/approved/nvss/2024")
source("01_nchs.R")
```

[01_nchs.R](01_nchs.R) performs all original NCHS record processing, including the two state filters. It writes four private count files, `nchs/us2023.dta`, `nchs/us2024.dta`, `nchs/county2023.dta` and `nchs/county2024.dta`, and a versioned completion marker. The R program has no survey inputs. Stata performs all subsequent merges.

### 3. Estimate in Stata

In the approved offline environment, open a fresh Stata session at the repository root. Set the authorization flag only after obtaining access.

```stata
global OD_RESTRICTED "YES"
do run.do full "/approved/study"
```

To split the Stata step, first run `do run.do survey "/approved/study"` and then `do run.do analysis "/approved/study"`. The first command requires only staged Census files. The second requires both completion markers. Use a clean workspace when changing inputs. A completed full run creates `work/full.done`.

[setup.do](code/setup.do) constructs the 22 occupational groups and local areas. [cps.do](code/cps.do) reads state of residence (GESTFIPS, columns 93–94), the final composite weight (846–855, four implied decimals) and occupation (860–863). Employment is averaged over all 12 months in each year. [acs.do](code/acs.do) applies the same residence filter to earnings and population counts. It ranks occupations by weighted median earnings in 2022 among full-time, year-round employees and checks the bottom six using 2019. Each historical group is matched with replacement to the closest of the other 16 groups by absolute difference in log median earnings.

## All Counties field dictionary

| Field in the reader | Expected original coding |
|---|---|
| `data_year`, `month_of_death` | One calendar year with all 12 months |
| `occ_state_fips`, `res_state_fips` | Postal abbreviations for occurrence and residence in this extract. Both must identify one of the 50 states |
| `res_county_fips` | County component within the residence state, 1 to 3 digits |
| `res_status` | US resident codes 1–3 |
| `age_unit`, `age_number` | 1 indicates years. Eligible ages are 18 through 65 |
| `sex` | M or F |
| `icd10_underlying_cause` | First 3 characters of the underlying ICD-10 code |
| `record_axis_condition_01` through `record_axis_condition_20` | Record-axis diagnoses including T40.4 |
| `occupation_recode` | NCHS broad occupation group, 1 through 22 for civilian occupations |
| `occupation_4_digit` | Usual occupation in Census 2018 coding |
| `hispanic_origin_race_recode` | 1–7 Hispanic, 8 non-Hispanic White, 9 non-Hispanic Black, 10–13 other known non-Hispanic groups, 14 unknown |
| `educ_2003` | 1–3 high school or less, 4–8 some college or more, 9 unknown |

If the authorized release uses different field names or numeric state codes, harmonize the input reader to these definitions within the secure environment. The paper uses historical Connecticut county definitions and maps South Dakota county 46113 to 46102. The relationship file yields 3,107 counties, 2,441 PUMAs and 992 components, including 432 single-county areas. A different geography requires explicit reconciliation.

The restricted reader processes records in memory and writes confidential working counts to external storage. Its cells can be sparse. The Stata programs retain zero death cells in estimation and screen pooled results before reporting. Counts of 10 or less are withheld, and the local model code requires more than 10 contributing clusters and sufficient pooled deaths. Requiring at least 11 employed survey respondents per stratum is a separate sensitivity test. Every result, log, and workbook remains subject to the applicable review and disclosure procedures.

## National calculations in Stata and Mata

[nvss.do](code/nvss.do) attaches the Stata occupation dictionary and checks its agreement with the original broad occupation on overdose records. [national.do](code/national.do) combines the resulting counts with employment by occupation, age, sex and year.

[national.do](code/national.do) constructs the 440 year-by-group-by-age-and-sex observations used by [national.mata](code/national.mata). For occupational category g and year t, first add deaths D and employment E within each age-sex cell a. Let w be the corresponding shares in the 2023 national CPS workforce with classified occupations.

```text
rate(g,t) = 100000 × sum_a [w(a) × D(g,a,t) / E(g,a,t)]
gap(t)    = rate(1,t) − rate(0,t)
RR(t)     = rate(1,t) / rate(0,t)
change    = 100 × [RR(end) / RR(start) − 1]
```

The paired contrast applies the last equation to RR for the historical mortality classification divided by RR for the earnings classification. The two lists overlap. The mutually exclusive group comparisons instead use occupations on neither list as their common reference.

For each contrast the variance from independent Poisson counts is the sum of observed counts times squared derivatives. The paired comparison differences the log-rate derivatives before squaring. Each CPS entering cohort is omitted jointly across all appearances. In affected months the remaining 7 rotation groups receive 8/7 of their original weights. The program adds 7/8 times the sum of squared deviations of the omitted-cohort estimates. The standard is held fixed. These intervals approximate CPS sampling variation. The level and classification intervals use 1.96. Cause, sex and absolute-gap intervals use the exact normal quantile.

For the assignment sensitivity calculation, hold the comparison category and denominators fixed. Increase deaths in the historically high-burden groups proportionally across age-sex cells in the ending year until the starting ratio is restored. The percentage of unassigned deaths needed equals 100 times the assigned index count times [RR(start) / RR(end) − 1], divided by the ending unassigned count. This is a hypothetical threshold.

## Geographic models in Stata and Mata

[restricted.do](code/restricted.do) merges the approved county counts from R with the geographic and occupational crosswalks in Stata. [local.do](code/local.do) forms the analysis strata and invokes [local.mata](code/local.mata).

Full strata cross area, age (18–34, 35–49, 50–65), sex, race and Hispanic origin, and education. Models drop missing covariates when used. The annual model uses the mean death count μ and group indicator g.

```text
log μ(h,g)   = log E(h,g) + α(h) + βg
log μ(h,g,t) = log E(h,g,t) + α(h,g) + λ(h,t) + θgt
```

The first model conditions on the stratum total and solves a binomial score for β. Its rate ratio is exp(β). The second profiles the group and year margins of each 2 by 2 table, then solves a scalar score equation by bisection. Its relative change is 100 × [exp(θ) − 1]. This change generally differs from dividing two separately estimated annual ratios.

Annual group comparisons require both groups represented in the current employment survey in both years. Matched pairs use 2024 alone. Trend models need positive employment in all 4 cells, deaths in both years and deaths in both groups across years. An individual cell may have zero deaths. Recent employment holds strata fixed for annual and pair models. The trend model reevaluates eligibility under the broader denominator. The fixed-employment trend compares counts on the same strata as the 11-respondent sensitivity. Coverage measures the fraction of assigned deaths contributing to the particular estimate.

The state-clustered variance uses G/(G − 1) times the sum of squared state scores divided by squared profile information. Intervals use G − 1 degrees of freedom. Six pairwise comparisons use a Bonferroni correction within each specification.

For the 2024 combined comparison and the six pairs, the alternative interval refits the model with each of [80 ACS replicate weights](https://www2.census.gov/programs-surveys/acs/tech_docs/pums/accuracy/2024AccuracyPUMS.pdf) on the same strata. Add (4/80) times the sum of squared log-ratio deviations to the inverse conditional information. Normal intervals use the same multiplicity adjustment. State-clustered and replicate-weight intervals are alternatives.

## Outputs and checks

All filenames below are relative to the external workspace. Each CSV is also a sheet with the same stem in `results/national_tables.xlsx` or `results/local_tables.xlsx`. Ratios use the first named occupational category in the numerator. Percentage changes and coverage are already multiplied by 100. Counts and confidence bounds retain more precision than the printed paper.

| Display | File in results | Fields and interpretation |
|---|---|---|
| Table 1 | `Table1_national.csv` | Annual eligible and assigned deaths, demographics, estimated employment in people, standardized rates, absolute gap and rate ratios. Divide employment by 1 million for the printed table. |
| Table 2 | `Table2_characteristics.csv` | 2024 counts and percentages by historical group before exclusions. `model_included` counts contributing to the adjusted model. |
| Table 3 | `Table3_trends.csv` | Within-area change using successive levels of adjustment. `current_11survey` and `fixed_11survey` share the same strata. |
| Figure 1 | `Figure1_data.csv`, `Figure1.pdf`, `Figure1.png` | Rates for all 22 groups and changes from 2023 to 2024. |
| Figure 2 | `Figure2_data.csv`, `Figure2.pdf`, `Figure2.png` | Pair names, earnings, simultaneous intervals and coverage. |
| eTable 1 | `eTable1_occupations.csv` | All 44 occupational rates and pointwise intervals. |
| eTable 2 | `eTable2_levels.csv` | Annual RRs, areas and coverage, including holding membership in the other classification fixed. |
| eTable 3 | `eTable3_pay.csv` | Pay in 2019 and 2022, 2022 rank and membership. |
| eTable 4 | `eTable4_pairs.csv` | Current, recent, and higher-sample matched comparisons. A missing higher-sample row denotes a withheld comparison. |
| eTables 2 and 4 | `eTables2_4_survey.csv` | Replicate-based alternative intervals. Job 0 denotes the 6 groups vs the other 16. |
| eTable 5 | `eTable5_changes.csv` | Change in each classification, paired ratio, and mutually exclusive groups. |
| eTable 6 | `eTable6_outcomes.csv`, `eTable6_sensitivity.csv` | Drug involvement, other causes, sex, alternative employment, leave-one-group-out range, gaps and hypothetical reassignment. Blank ACS entries indicate unavailable comparison years. |
| eMethods | `local_flow.csv` | Geographic eligibility, assigned and omitted deaths. |

### Reading the model labels

- `six` identifies the historically high-burden occupations. `lower` identifies the six lowest-paid occupations. The reference for each is its own complement.
- `paired` divides the two historical and pay comparisons. `both`, `six_only` and `lower_only` each use the 14 occupations on neither list as the reference.
- `area` uses geographic strata alone. `age_sex` adds age and sex. `race` adds race and ethnicity. `full` also conditions on education. `within_tier` further stratifies by membership on the other occupational list.
- `positive` requires a nonzero employed sample. `survey11` requires at least 11 employed respondents per group and required year. These describe employment support, independent of the death-count disclosure rule.

### Checks

Stata verifies 50 states in the national survey inputs, 48 in the local definitions, and positive denominators in the standardization cells. R separately verifies the sets of residence and occurrence states. Stata checks identities between the estimates, confidence bounds and the underlying counts. Keep the work directory private. A pooled result passing these tests still requires any applicable disclosure review.

Use `do tools/check_release.do` from the repository root for a source-only inventory. Within approved storage, `do tools/compare.do "/approved/first/results" "/approved/second/results" full` compares the 14 CSV tables from two runs.
