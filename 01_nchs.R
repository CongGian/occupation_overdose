# Annual NVSS mortality in the 50 states by residence and occurrence, 2023 and 2024.
# Run offline from this directory. Keep all inputs and output in approved storage.
workspace <- Sys.getenv("OD_WORKSPACE")
if (!interactive()) {
    arg <- commandArgs(trailingOnly = TRUE)
    if (length(arg)) {
        stopifnot(length(arg) == 1L)
        workspace <- arg[1]
    }
}
if (Sys.getenv("OD_RESTRICTED") != "YES" || !dir.exists(workspace))
    stop("Supply an existing, approved offline workspace. See README.md.")
stopifnot(file.exists("01_nchs.R"))
library(data.table)
setDTthreads(2L)
stopifnot(requireNamespace("haven", quietly = TRUE))
dir.create(workspace, recursive = TRUE, mode = "0700", showWarnings = FALSE)
root <- normalizePath(workspace, winslash = "/", mustWork = TRUE)
repo <- normalizePath(".", winslash = "/")
if (startsWith(paste0(tolower(root), "/"), paste0(tolower(repo), "/")))
    stop("Keep all working data outside the repository.")
raw_dir <- file.path(root, "raw")
out_dir <- file.path(root, "nchs")
for (d in c(raw_dir, out_dir)) {
    dir.create(d, mode = "0700", showWarnings = FALSE)
    stopifnot(dir.exists(d))
}

# A completed group of annual datasets gets one marker. A failed refresh
# removes the marker so that Stata cannot silently use a partial update.
marker <- function(block) file.path(out_dir, paste0(block, ".ready"))
start_block <- function(block) {
    if (file.exists(marker(block))) stopifnot(file.remove(marker(block)))
}
finish_block <- function(block) writeLines("NVSS-50-v2", marker(block))
write_annual <- function(x, stem) {
    stopifnot(nrow(x) > 0)
    path <- file.path(out_dir, paste0(stem, ".dta"))
    tmp <- tempfile(pattern = stem, tmpdir = out_dir, fileext = ".dta")
    on.exit(if (file.exists(tmp)) unlink(tmp))
    haven::write_dta(as.data.frame(x), tmp, version = 14)
    stopifnot(file.size(tmp) > 0)
    if (file.exists(path)) stopifnot(file.remove(path))
    stopifnot(file.rename(tmp, path))
}

# ICD-10 drug poisonings of all intents. Use the underlying cause of death.
overdose_codes <- c(paste0("X", c(40:44, 60:64, 85)), paste0("Y", 10:14))
is_overdose <- function(x) substr(toupper(trimws(x)), 1, 3) %chin% overdose_codes
as_num <- function(x) suppressWarnings(as.integer(trimws(as.character(x))))
as_txt <- function(x) toupper(trimws(as.character(x)))

if (any(file.exists(marker(c("public","restricted"))))) stop("Use a separate states-only workspace.")
start_block("states")
axis <- sprintf("record_axis_condition_%02d",1:20)
fields <- c("occupation_recode",axis,"data_year","month_of_death","occ_state_fips","res_state_fips",
    "res_county_fips","res_status","sex","age_unit","age_number",
    "icd10_underlying_cause","occupation_4_digit","hispanic_origin_race_recode","educ_2003")
# State fields contain postal abbreviations despite their names.
state50 <- state.abb
stopifnot(length(state50)==50L, !anyDuplicated(state50), !"DC" %in% state50)
codes <- c(1,2,4,5,6,8,9,10,12,13,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,
    30,31,32,33,34,35,36,37,38,39,40,41,42,44,45,46,47,48,49,50,51,53,54,55,56)
fips <- setNames(codes,state50)
stopifnot(fips["IN"]==18, fips["WV"]==54, !11 %in% fips, fips["WY"]==56)
read_source <- function(p) {
    t <- tolower(tools::file_ext(p))
    if(t=="parquet") return(as.data.table(arrow::read_parquet(p,col_select=tidyselect::all_of(fields))))
    if(t=="csv") return(fread(p,select=fields,showProgress=FALSE))
    if(t=="sas7bdat") return(as.data.table(haven::read_sas(p,col_select=tidyselect::all_of(fields))))
    stop("Unsupported restricted file type")
}
for (yr in 2023:2024) {
    path <- Sys.getenv(paste0("OD_NVSS_",yr))
    if(!nzchar(path) || !file.exists(path)) stop("Supply both approved annual source paths")
    parts <- if(dir.exists(path)) sort(list.files(path,pattern="[.]parquet$",full.names=TRUE)) else path
    stopifnot(length(parts)>0,!anyDuplicated(normalizePath(parts)))
    counts <- integer(12)
    present <- character()
    occurrences <- character()
    pieces <- vector("list",length(parts))
    chunks <- vector("list",length(parts))
    for(i in seq_along(parts)) {
        x <- read_source(parts[i])
        stopifnot(nrow(x)>0,all(fields %in% names(x)),all(as_num(x$data_year)==yr))
        m <- as_num(x$month_of_death)
        stopifnot(all(m %in% 1:12))
        counts <- counts+tabulate(m,12)
        # Require one of the 50 states for both residence and place of death.
        res <- as_txt(x$res_state_fips)
        where <- as_txt(x$occ_state_fips)
        scope <- which(as_num(x$res_status) %in% 1:3 &
            res %chin% state50 & where %chin% state50 & as_num(x$age_unit)==1L &
            as_num(x$age_number) %in% 18:65 & as_txt(x$sex) %chin% c("M","F"))
        present <- union(present, unique(res[scope]))
        occurrences <- union(occurrences, unique(where[scope]))
        od <- is_overdose(x$icd10_underlying_cause[scope])
        jj <- which(od)
        synthetic <- rep(FALSE,length(scope))
        for (field in axis) {
            cause <- gsub(".", "", as_txt(x[[field]][scope[jj]]), fixed=TRUE)
            synthetic[jj] <- synthetic[jj] | grepl("T404", cause, fixed=TRUE)
        }
        a <- data.table(cell=findInterval(as_num(x$age_number[scope]),c(25L,35L,45L,55L)) +
                            5L*(as_txt(x$sex[scope])=="M"),
                        occ=as_num(x$occupation_4_digit[scope]),
                        native=as_num(x$occupation_recode[scope]),
                        od=od, syn=synthetic)
        pieces[[i]] <- a[, .(overdose=sum(od), t404=sum(syn),
            othercause=sum(!od)), by=.(cell,occ,native)]
        # Local comparisons also omit Alaska and Hawaii.
        keep <- scope[od & !res[scope] %chin% c("AK","HI")]
        z <- x[keep]
        st <- unname(fips[as_txt(z$res_state_fips)])
        ct <- as_num(z$res_county_fips)
        d <- data.table(county=1000L*st+ct,years=as_num(z$age_number),
            male=as.integer(as_txt(z$sex)=="M"),occ=as_num(z$occupation_4_digit),
            origin_code=as_num(z$hispanic_origin_race_recode),school=as_num(z$educ_2003))
        d <- d[which(is.finite(st) & ct %in% 1:998)]
        d[,age:=as.integer(years>=35)+as.integer(years>=50)]
        d[county == 46113L, county := 46102L]
        stopifnot(all(is.na(d$origin_code) | d$origin_code %in% 1:14),
                  all(is.na(d$school) | d$school %in% 1:9))
        # Race 0 and education -1 preserve unknown categories for sample flow.
        d[, race := fcase(origin_code %in% 1:7, 1L, origin_code == 8, 2L,
                          origin_code == 9, 3L, origin_code %in% 10:13, 4L, default = 0L)]
        d[, edu := fcase(school %in% 1:3, 0L, school %in% 4:8, 1L, default = -1L)]
        chunks[[i]] <- d[, .(deaths = .N), by = .(county, age, male, occ, race, edu)]
    }
    stopifnot(all(counts > 0))
    stopifnot(setequal(present,state50),setequal(occurrences,state50))
    nat <- rbindlist(pieces)[, .(overdose=sum(overdose),t404=sum(t404),
        othercause=sum(othercause)), by=.(cell,occ,native)]
    nat[, without:=overdose-t404]
    nat[, year:=yr]
    stopifnot(all(nat$without>=0),all(nat$cell %in% 0:9),
              sum(nat$overdose)>sum(nat$t404),sum(nat$t404)>10)
    setorder(nat,cell,occ,native)
    write_annual(nat,paste0("us", yr))
    totals <- rbindlist(chunks)[, .(deaths = sum(deaths)), by = .(county, age, male, occ, race, edu)]
    totals[, year := yr]
    stopifnot(nrow(totals) > 0, all(totals$deaths >= 1L))
    stopifnot(setequal(unique(totals$county %/% 1000L),setdiff(codes,c(2,11,15))))
    setorder(totals, county, age, male, occ, race, edu)
    write_annual(totals, paste0("county", yr))
    message("Prepared private NCHS mortality for ", yr)
}
finish_block("states")
message("NCHS preparation complete. Open run.do in Stata for the analysis.")
