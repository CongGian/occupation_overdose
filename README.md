# Trends in Drug Overdose Mortality by Usual Occupation in the United States

**Cong Gian · Indiana University Bloomington**

This repository reproduces the 2023–2025 national analyses and, for authorized researchers, the 2023–2024 geographic analyses. The mortality outcome covers drug overdose deaths of all intents. The repository contains only R, Stata and Mata source files and this README. All data and outputs stay outside the repository.

Run the two files in the order below from the repository root. They are independent programs. Each can be inspected, run and rerun in its own application.

| Order | File | Work performed |
|---|---|---|
| 1 | [01_nchs.R](01_nchs.R) | Read the original NCHS mortality records, identify overdose deaths, code the death-certificate fields, and write annual mortality counts in Stata format. |
| 2 | [run.do](run.do) | Retrieve and process CPS, ACS and Census geography files. Merge mortality counts with occupational definitions, geography and workforce estimates. Estimate all models, check the results and create tables and figures in Stata. |

[Data sources](#public-sources) · [Restricted inputs](#restricted-inputs) · [Methods](#guide-to-the-estimates) · [Outputs](#outputs-and-checks)

## Replicating the public results

The simplest run uses the defaults. First make the repository root the working directory in both R and Stata. Its parent needs room for a separate folder named `Gian_overdose_work`. Use a private location outside any Git repository or shared synchronization service.

**Step 1. In R**, install the required packages once if missing.

```r
install.packages(c("data.table", "digest", "haven"))
```

Run the NCHS script. This downloads the 3 public resident mortality archives when absent, checks them and writes `us2023.dta`, `us2024.dta`, and `us2025.dta` in the workspace's `nchs/` directory.

```r
source("01_nchs.R")
```

**Step 2. In a fresh Stata session**, run the master do-file. It checks that the R step is complete before processing the Census files.

```stata
do run.do
```

After Stata prints `Completed public`, open `Gian_overdose_work/results/national_tables.xlsx` and `Figure1.pdf`. These outputs cover Table 1, Figure 1 and eTables 1, 3, 5 and 6. Figure data and unrounded estimates are also saved as CSV files.

## How the two steps fit together

R handles all processing of death records. Its outputs are counts by characteristics available on the records. They retain the original occupation code, and, for restricted data, county of residence. The first link to any other data source occurs in Stata. All merges use group identifiers. The study does not link individuals across datasets.

- [stage.do](code/stage.do) verifies and expands the Census files. [setup.do](code/setup.do) constructs common county and survey areas and the occupation dictionary.
- [cps.do](code/cps.do) and [acs.do](code/acs.do) read the original survey files and construct the workforce, earnings, and replicate-weight measures.
- [nvss.do](code/nvss.do) and [restricted.do](code/restricted.do) attach the common classifications to the annual R-produced counts.
- [national.do](code/national.do) and [local.do](code/local.do) merge mortality and employment and estimate the study contrasts. The two `.mata` files implement matrix calculations inside Stata.
- [verify.do](code/verify.do), [workbook.do](code/workbook.do) and [figures.do](code/figures.do) check estimates and produce the exhibits. The manuscript is separate from this source package.

## Workspaces, dependencies and reruns

The tested environment is Linux with Stata/MP 19.5 and R 4.5.1. Do-files use Stata 17 syntax and built-in Mata. No user-written Stata packages or command-line launcher are needed. Allow approximately 20 GB of free working space and 20 GB of memory for the large survey imports. The cache is approximately 3.2 GB. The 2023 NCHS ZIP uses Deflate64. The R script calls `utils::unzip` using a compatible Info-ZIP `unzip` executable available on the system path for that archive. The other two mortality files use R's internal extractor.

To customize a public run, edit the three settings at the top of [01_nchs.R](01_nchs.R). Use the same settings in Stata. For instance, for an existing cache use `mode <- "public"`, `workspace <- "/absolute/path/to/work"`, and `network <- "offline"` in R. After sourcing the R file, run the following in Stata.

```stata
do run.do public "/absolute/path/to/work" offline
```

For a repeat analysis from unchanged mortality summaries, start in Stata. The R step only needs repeating if the NCHS inputs, definitions or output schema change. Clear or save unsaved Stata work before starting. Use one build per workspace at a time. A fresh workspace prevents accidental mixing of releases.

## Replicating the geographic results

Use the [restricted instructions](#restricted-inputs) in an approved environment. The geographic sample uses restricted 2023 and 2024 NCHS data. The geographic code contains no restricted records or local estimates. The national tests check selected reproducible public totals. Public replication does not require access to those records.

| Mode for both programs | Prerequisites | Results |
|---|---|---|
| `public` | Public sources, online or already cached | National analysis, 2023–2025 |
| `restricted` | Completed public run in the same approved workspace and both authorized annual inputs, offline | Tables 2 and 3, Figure 2, eTables 2 and 4, and local sample flow |
| `full` | All 41 cached public sources and both authorized inputs, offline | National and geographic analyses in one workspace |

In the approved environment, set the R options to `full` or `restricted`, set the path of the approved workspace, and use `offline`. After the R script completes, run the corresponding mode in Stata. The geographic workbook is `results/local_tables.xlsx`. All local inputs, working counts, temporary files, logs and estimates remain subject to the data agreement.

## Troubleshooting

- A source checksum error means the local file differs from the pinned release. Verify the source and filename against [the Census list](code/census_sources.do) or [the mortality archive definitions](01_nchs.R) before proceeding.
- If a public download is unavailable, place the original archive under its listed name in `raw/` and rerun offline once all files are available.
- If a step fails, use the first error in the relevant application. A successful R step writes a readiness file for its block. Stata prints its completion message only after its checks and exports.
- See [output definitions and restart options](#outputs-and-checks) for individual stages and cross-run comparisons.

## Data and access

### Public sources

[01_nchs.R](01_nchs.R) and [census_sources.do](code/census_sources.do) record the URL, local filename, size and SHA-256 digest for all 41 files. Local cache names for ACS and the PUMA crosswalk differ from the remote names. The R reader verifies the 3 mortality archives by size and SHA-256. Stata checks the 38 Census files by size and the POSIX CRC stored in `stata_crc`, using its built-in `checksum` command. The SHA-256 for every source is retained in the source code for independent verification. The package contains no microdata. Review the source agencies’ conditions before using or redistributing any material.

| Source | Years | Files | Use |
|---|---|---:|---|
| [NCHS multiple cause mortality](https://www.cdc.gov/nchs/data_access/VitalStatsOnline.htm) | 2023–2025 | 3 | National resident deaths, ICD-10 conditions, usual occupation |
| [CPS basic monthly](https://www.census.gov/data/datasets/time-series/demo/cps/cps-basic.html) | 2023–2025 | 33 | Annual employment and rotation-cohort variation |
| [ACS 1-year PUMS](https://www.census.gov/programs-surveys/acs/microdata.html) | 2019, 2022–2024 | 4 | Pay, workforce, demographic strata and replicate weights |
| [Census tract-to-PUMA relationship](https://www.census.gov/programs-surveys/geography/guidance/geo-areas/pumas.html) | 2020 | 1 | Exact unions of counties and public use microdata areas |

[The October 2025 CPS was canceled](https://www.bls.gov/cps/methods/2025-federal-government-shutdown-impact-cps.htm). The study averages the same 11 months each year and includes deaths from all 12 months. The CPS monthly files are fixed width. Positions in Stata are 1-based. The final composite weight at positions 846–855 has 4 implied decimal places. The 4-digit occupation appears at 860–863. See [CPS documentation](https://www.census.gov/programs-surveys/cps/data/datasets.html) and the relevant year’s record layout.

The R national mortality reader uses resident status at 20, sex at 69, age unit and value at 70–73, underlying cause at 146–148, the 20 record-axis fields at 344–443, and usual occupation and its broad recode at 806–811. See [NCHS documentation](https://www.cdc.gov/nchs/nvss/mortality_public_use_data.htm) and [NIOSH guidance](https://www.cdc.gov/niosh/surveillance/noms/tips-for-analyzing.html). Total US resident overdose deaths across all ages and totals involving T40.4 are checked against [NCHS Data Brief 549](https://www.cdc.gov/nchs/products/databriefs/db549.htm) and [Data Brief 580](https://www.cdc.gov/nchs/products/databriefs/db580.htm).

The 565-entry [occupation dictionary](code/occupations.do) records 2018 Census civilian codes and their 22 broad groups. The source is the occupation grouping in the [2021 NHIS adult codebook](https://ftp.cdc.gov/pub/health_Statistics/NCHs/Dataset_Documentation/NHIS/2021/Adult-codebook.pdf), pages 628–629, with code 9760 assigned to transportation and material moving. Retain codes 1551 and 1555 in this period. Stata checks the mapping against the recorded broad occupation in every cell with at least one overdose death. Leading zeros have no effect on integer keys. The [group file](code/groups.do) contains abbreviated labels.

### Handoff from R to Stata

All five annual files are working counts saved by `haven::write_dta` below `nchs/` in the external workspace. They contain no CPS or ACS data. Keep these files out of the repository, including the national files. The working cells may be sparse.

| Filenames | Observation key | Count fields |
|---|---|---|
| `us2023.dta`, `us2024.dta`, `us2025.dta` | `year cell occ native` | `overdose`, `t404`, `without`, `othercause` |
| `county2023.dta`, `county2024.dta` | `year county age male occ race edu` | `deaths` |

- `occ` is the 4-digit usual occupation code as an integer. Missing or unassigned codes remain in the files for sample accounting. `native` is the original national broad occupation recode. The first external merge attaches the Census occupation dictionary in Stata.
- National `cell` equals 0 through 4 for females aged 18–24, 25–34, 35–44, 45–54, and 55–65, respectively, and 5 through 9 for males in the same bands. `t404` and `without` partition overdose deaths according to the presence of T40.4. `othercause` counts deaths from all other causes.
- In the restricted files, `county` combines the state and residence county codes. `age` equals 0, 1, or 2 for ages 18–34, 35–49, and 50–65. `male` equals 1 for male sex and 0 for female sex. `race` equals 1 for Hispanic, 2 for non-Hispanic White, 3 for non-Hispanic Black, 4 for other known non-Hispanic groups, and 0 for unknown. `edu` equals 0 for high school or less, 1 for any postsecondary education, and −1 for unknown. `deaths` counts drug overdose deaths.
- Stata matches counties to common areas and attaches the occupational groups before the mortality and employment counts are combined. No raw death record enters the Stata programs. A readiness marker for each block is written only after all its years succeed.

### Restricted inputs

The geographic estimates use the 2023 and 2024 restricted-use NVSS multiple cause mortality files with all counties. [NCHS describes access and the data use agreement](https://www.cdc.gov/nchs/nvss/nvss-restricted-data.htm). Authorization is specific to the approved project, people, institution and dates. Obtain the necessary approvals before use. This repository provides neither authorization nor records. Public-only replication has no dependency on private files or published regression estimates.

Set `OD_NVSS_2023` and `OD_NVSS_2024` in your secure session, outside repository files. Each must point to an annual file or a directory with only the nonoverlapping annual Parquet parts. The tested representation was a directory of annual Parquet parts retaining original All Counties fields. CSV and SAS reader branches are also supplied for equivalent fields and encodings. They were not used for the paper. The annual file may include all ages and causes. Do not preselect deaths by job, employment, workplace injury or drug type.

Use `data.table` and `haven` in every R run and `digest` when public NCHS archives are used. The Parquet reader additionally uses `arrow` and `tidyselect`. The SAS branch uses `tidyselect`. Install dependencies before entering the offline environment, subject to the data agreement.

#### Running both stages in the approved environment

Keep the workspace, temporary files and logs in approved storage. For a full rerun, place all 41 verified public files in the workspace's `raw/` folder under the filenames defined in the code. For a restricted-only rerun, first complete the public analysis in the same approved workspace.

1. In R, set the three options at the top of `01_nchs.R` to `"full"` or `"restricted"`, the absolute approved workspace path, and `"offline"`. Set the input locations privately in the R session. Use the location of each annual data source in place of the example paths.

```r
Sys.setenv(OD_RESTRICTED = "YES",
           OD_NVSS_2023 = "/approved/location/2023",
           OD_NVSS_2024 = "/approved/location/2024")
source("01_nchs.R")
```

2. After R finishes, open Stata in the same package directory. Stata needs only the workspace and the authorization flag. An existing `OD_RESTRICTED` environment variable is also recognized.

```stata
global OD_RESTRICTED "YES"
do run.do full "/approved/location/workspace" offline
```

For the restricted-only workflow use `restricted` in place of `full` in both programs. The flag records an intentional private run and cannot grant data access. The county files cannot be summed with the national files because the populations overlap.

#### Input field dictionary

| Field in the reader | Expected original coding |
|---|---|
| `data_year`, `month_of_death` | One calendar year with all 12 months |
| `occ_state_fips`, `res_state_fips` | Postal abbreviations for occurrence and residence in this extract, including DC |
| `res_county_fips` | County component within the residence state, 1 to 3 digits |
| `res_status` | US resident codes 1–3 |
| `age_unit`, `age_number` | 1 indicates years. Eligible ages are 18 through 65 |
| `sex` | M or F |
| `icd10_underlying_cause` | First 3 characters of the underlying ICD-10 code |
| `occupation_4_digit` | Usual occupation in Census 2018 coding |
| `hispanic_origin_race_recode` | 1–7 Hispanic, 8 non-Hispanic White, 9 non-Hispanic Black, 10–13 other known non-Hispanic groups, 14 unknown |
| `educ_2003` | 1–3 high school or less, 4–8 some college or more, 9 unknown |

If the authorized release uses different field names or numeric state codes, harmonize the input reader to these definitions within the secure environment. The paper uses historical Connecticut county definitions and maps South Dakota county 46113 to 46102. The relationship file yields 3,108 counties, 2,447 PUMAs and 993 components, including 433 single-county areas. A different geography requires explicit reconciliation.

The restricted reader processes records in memory and writes confidential working counts to external storage. Its cells can be sparse. The Stata programs retain zero death cells in estimation and screen pooled results before reporting. Counts of 10 or less are withheld, and the local model code requires more than 10 contributing clusters and sufficient pooled deaths. Requiring at least 11 employed survey respondents per stratum is a separate sensitivity test. Every local result, log, and workbook remains subject to the applicable review and disclosure procedures.

## Guide to the estimates

### Estimands and sample

The analysis covers US resident deaths aged 18–65 in 2023–2025. The geographic component covers 2023–2024 in the contiguous states and Washington, DC. These samples overlap. The two components must never be summed or linked at the person level.

The numerator is death from drug poisoning of any intent, identified by underlying cause codes X40–X44, X60–X64, X85, and Y10–Y14. The T40.4 analysis divides these deaths into mutually exclusive sets according to whether synthetic opioids other than methadone appeared among multiple causes. T40.4 cannot identify fentanyl separately. The comparison with all other causes uses deaths outside the overdose definition.

Death certificates report usual occupation. Denominators measure current or recent workers. The rates describe occupation-specific burdens relative to an estimated workforce. Employment at death, individual earnings, place of overdose and workplace causation cannot be inferred.

### 1. NCHS processing in R

[01_nchs.R](01_nchs.R) uses the same underlying-cause definition in both samples. It reads the national fixed-width resident files in batches and checks the all-age overdose and T40.4 totals before the age restriction. It groups the restricted records by characteristics of the decedent and county of residence. No survey weights, geographic crosswalks or occupation-to-group mappings are applied in R. The [data dictionary](#handoff-from-r-to-stata) describes the five annual files that pass to Stata.

### 2. Survey construction in Stata

- [setup.do](code/setup.do) alternately takes the minimum component label across counties and PUMAs that share a tract. Iteration stops at a fixed point. Each component contains complete units of both types and remains within a state.
- [cps.do](code/cps.do) reads the basic monthly files with `infix`, restricts to civilian employment at ages 18–65, and sums final composite weights by month, month in sample, occupation, sex, and age group. For Table 1, Stata adds the integer weights before dividing by 110,000, accounting for the four implied decimal places and 11 survey months. The five age bands are 18–24, 25–34, 35–44, 45–54, and 55–65.
- [acs.do](code/acs.do) imports both national person files for each year. Current employment uses ESR 1 or 2. Recent employment also includes WKL 1 or 2. Person weights are PWGTP. Employment counts for precision restrictions count unweighted employed respondents.
- Annual earnings equal WAGP times ADJINC divided by 1,000,000. The national wage sample requires current employment, COW 1–5, positive wages, usual weekly hours of at least 35 and at least 50 weeks worked. The median is the first income reaching half the occupation’s person weight. The original procedure formats medians to cents before pairing. Pay appears in each survey year’s dollars.
- The 6 lowest-paid groups use the 2022 ranking. The membership check uses 2019. The [CDC 2020 surveillance list](https://www.cdc.gov/mmwr/volumes/71/wr/mm7129a5.htm) corresponds to occupation groups 13, 14, 15, 19, 20 and 22. Among the remaining 16 groups, each match minimizes the absolute log difference in median pay, with replacement.

### 3. National calculations in Stata and Mata

[nvss.do](code/nvss.do) attaches the Stata occupation dictionary and checks its agreement with the original broad occupation on overdose records. [national.do](code/national.do) combines the resulting counts with employment by occupation, age, sex and year.

[national.do](code/national.do) constructs the 660 year-by-group-by-age-and-sex observations used by [national.mata](code/national.mata). For occupational category g and year t, first add deaths D and employment E within each age-sex cell a. Let w be the corresponding shares in the 2023 national CPS workforce with classified occupations.

```text
rate(g,t) = 100000 × sum_a [w(a) × D(g,a,t) / E(g,a,t)]
gap(t)    = rate(1,t) − rate(0,t)
RR(t)     = rate(1,t) / rate(0,t)
change    = 100 × [RR(end) / RR(start) − 1]
```

The paired contrast applies the last equation to RR for the historical mortality classification divided by RR for the earnings classification. The two lists overlap. The mutually exclusive group comparisons instead use occupations on neither list as their common reference.

For each contrast the variance from independent Poisson counts is the sum of observed counts times squared derivatives. The paired comparison differences the log-rate derivatives before squaring. Each CPS entering cohort is omitted jointly across all appearances. In affected months the remaining 7 rotation groups receive 8/7 of their original weights. The program adds 7/8 times the sum of squared deviations of the omitted-cohort estimates. The standard is held fixed. These intervals approximate CPS sampling variation. The original levels and classification intervals used 1.96. Cause, sex and absolute-gap intervals use the exact normal quantile.

For the assignment sensitivity calculation, hold the comparison category and denominators fixed. Increase deaths in the historically high-burden groups proportionally across age-sex cells in the ending year until the starting ratio is restored. The percentage of unassigned deaths needed equals 100 times the assigned index count times [RR(start) / RR(end) − 1], divided by the ending unassigned count. This is a hypothetical threshold.

### 4. Geographic models in Stata and Mata

[restricted.do](code/restricted.do) merges the approved county counts from R with the geographic and occupational crosswalks in Stata. [local.do](code/local.do) forms the analysis strata and invokes [local.mata](code/local.mata).

Full strata cross area, age (18–34, 35–49, 50–65), sex, race and Hispanic origin, and education. Models drop missing covariates when used. The annual model uses the mean death count μ and group indicator g.

```text
log μ(h,g)   = log E(h,g) + α(h) + βg
log μ(h,g,t) = log E(h,g,t) + α(h,g) + λ(h,t) + θgt
```

The first model conditions on the stratum total and solves a binomial score for β. Its rate ratio is exp(β). The second profiles the group and year margins of each 2 by 2 table, then solves a scalar score equation by bisection. Its relative change is 100 × [exp(θ) − 1]. This change generally differs from dividing two separately estimated annual ratios.

Annual group comparisons require both groups represented in the current employment survey in both years. Matched pairs use 2024 alone. Trend models need positive employment in all 4 cells, deaths in both years and deaths in both groups across years. An individual cell may have zero deaths. Recent employment holds strata fixed for annual and pair models. The trend model reevaluates eligibility under the broader denominator. The fixed-employment trend compares counts on the same strata as the 11-respondent sensitivity. Coverage measures the fraction of assigned deaths contributing to the particular estimate.

The state-clustered variance uses G/(G − 1) times the sum of squared state scores divided by squared profile information. Intervals use G − 1 degrees of freedom, treating DC as a separate cluster. Six pairwise comparisons use a Bonferroni correction within each specification.

For the 2024 combined comparison and the six pairs, the alternative interval refits the model with each of [80 ACS replicate weights](https://www2.census.gov/programs-surveys/acs/tech_docs/pums/accuracy/2024AccuracyPUMS.pdf) on the same strata. Add (4/80) times the sum of squared log-ratio deviations to the inverse conditional information. Normal intervals use the same multiplicity adjustment. State-clustered and replicate-weight intervals are alternatives.

The occupational classifications, time windows, and coverage matter for interpretation. The 2024–2025 national comparison was selected before examining 2025 occupational outcomes, following earlier analyses of the historical groups. The local and earnings analyses are exploratory.

## Outputs and checks

All filenames below are relative to the external workspace. Each CSV is also a sheet with the same stem in `results/national_tables.xlsx` or `results/local_tables.xlsx`. Ratios use the first named occupational category in the numerator. Percentage changes and coverage are already multiplied by 100. Counts and confidence bounds retain more precision than the printed paper.

| Display | File in results | Fields and interpretation |
|---|---|---|
| Table 1 | `Table1_national.csv` | Annual eligible and assigned deaths, demographics, estimated employment in people, standardized rates, absolute gap and rate ratios. Divide employment by 1 million for the printed table. |
| Table 2 | `Table2_characteristics.csv` | 2024 counts and percentages by historical group before exclusions. `model_included` counts contributing to the adjusted model. |
| Table 3 | `Table3_trends.csv` | Within-area change using successive levels of adjustment. `current_11survey` and `fixed_11survey` share the same strata. |
| Figure 1 | `Figure1_data.csv`, `Figure1.pdf`, `Figure1.png` | Rates for all 22 groups and changes from 2023 to 2025. |
| Figure 2 | `Figure2_data.csv`, `Figure2.pdf`, `Figure2.png` | Pair names, earnings, simultaneous intervals and coverage. |
| eTable 1 | `eTable1_occupations.csv` | All 66 occupational rates and pointwise intervals. |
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

### Built-in checks and restarts

The master do-file stops on failed checks. The two programs check archive sizes, NCHS SHA-256 digests, Census file checksums, residence and age definitions, occupation recodes, survey field coverage, and the number of geographic units. National checks include all-age NCHS totals, the 22-group rate grid, the national ratio change, and the covariance-adjusted comparison. Local checks validate positive margins, the profiled scores, counts, clustering, paired-model coverage and replicated intervals.

For diagnosis, the Stata master do-file accepts single-stage modes. Use them only with compatible intermediates from the same release.

| Mode | Required previous steps |
|---|---|
| `setup` | Builds the codebook and common geography |
| `cps2023`, `cps2024`, `cps2025` | Setup |
| `acs2019`, `acs2022`, `acs2023`, `acs2024` | Setup |
| `nvss2023`, `nvss2024`, `nvss2025` | Setup and the annual public mortality counts from R |
| `national` | All of the above |
| `extract` | Setup and both approved county mortality datasets from R |
| `local` | National build and the geographic merges in `extract` |

Check `work/<mode>.done` and the current run's completion message. A source change requires rebuilding all downstream stages. Treat every intermediate, marker, private log and local estimate as working material outside the repository.

### Comparing two completed runs

The optional [compare.do](tools/compare.do) checks identical row keys, columns, text, missing values and integer counts. It compares the two Table 1 employment estimates in the original integer CPS weight units by multiplying the annual averages by 110,000 and rounding. Other numerical entries may differ by at most 0.00000001 on the exported scale. Supply the two results directories from a fresh Stata session.

```stata
do tools/compare.do "/path/to/current/results" "/path/to/reference/results" public
```

The public comparison covers seven CSV files. In an authorized environment, use `full` for all 14 files. The check is independent of the estimation programs and uses no reference files during estimation.

### Checking a clean copy

Run `do tools/check_release.do` in a fresh Stata session from the repository root before opening a log in that directory. It checks the file list, Census source definitions, and occupational classifications. The R step verifies each public mortality archive. Use an external folder for every log, cache, and generated file.
