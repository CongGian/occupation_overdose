# 1. NCHS mortality records only
# Start in the package directory. Run this script once before opening Stata.
# The defaults use public data and the same sibling workspace as run.do.
# For an offline run, replace these three settings or give them as Rscript arguments.
mode <- "public"                  # public, restricted, or full
workspace <- file.path(dirname(getwd()), "Gian_overdose_work")
network <- "online"               # online or offline

if (!interactive()) {
    arg <- commandArgs(trailingOnly = TRUE)
    if (length(arg)) {
        stopifnot(length(arg) == 3L)
        mode <- arg[1]
        workspace <- arg[2]
        network <- arg[3]
    }
}

stopifnot(mode %in% c("public", "restricted", "full"),
          network %in% c("online", "offline"), file.exists("01_nchs.R"))
if (mode != "public") {
    if (network != "offline" || Sys.getenv("OD_RESTRICTED") != "YES")
        stop("Restricted NCHS inputs require an approved, offline workspace. See README.md.")
    stopifnot(dir.exists(workspace))
}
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
finish_block <- function(block) writeLines("NCHS-v2", marker(block))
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

# ICD-10 drug poisonings of all intents. Apply the same underlying-cause
# definition to the public fixed-width records and the approved county records.
overdose_codes <- c(paste0("X", c(40:44, 60:64, 85)), paste0("Y", 10:14))
is_overdose <- function(x) substr(toupper(trimws(x)), 1, 3) %chin% overdose_codes
as_num <- function(x) suppressWarnings(as.integer(trimws(as.character(x))))
as_txt <- function(x) toupper(trimws(as.character(x)))

# Public mortality files, 2023-2025. No survey records or crosswalks enter R.
public_archive <- function(meta) {
    stopifnot(nrow(meta) == 1L, meta$source == "nvss",
              grepl("^https://ftp[.]cdc[.]gov/", meta$url),
              basename(meta$file) == meta$file)
    verify <- function(path) {
        if (file.size(path) != meta$bytes ||
            digest::digest(file = path, algo = "sha256", serialize = FALSE) != meta$sha256)
            stop("Unexpected version of ", meta$file, ". Check the archive definition in 01_nchs.R.")
    }
    path <- file.path(raw_dir, meta$file)
    if (file.exists(path)) {
        verify(path)
    } else {
        if (network != "online") stop("Missing public file ", meta$file)
        partial <- paste0(path, ".part")
        status <- download.file(meta$url, partial, mode = "wb", method = "libcurl", quiet = TRUE)
        stopifnot(status == 0L)
        verify(partial)
        stopifnot(file.rename(partial, path))
    }
    path
}

# Read the resident file in batches. Hold only the current batch and accumulated
# cell counts. The 2023 file uses Deflate64, which requires a compatible extractor.
national_year <- function(year_id, archive) {
    members <- c("VS23MORT.DUSMCPUB_r20241030", "VS24MORT.DUSMCPUB_r20251208",
                 "VS25MORT.DUSMCPUB_r20261201")
    j <- year_id - 2022L
    scratch <- tempfile(pattern = "resident_", tmpdir = out_dir)
    stopifnot(dir.create(scratch, mode = "0700"))
    on.exit(unlink(scratch, recursive = TRUE))
    extractor <- if (year_id == 2023L) "unzip" else "internal"
    if (year_id == 2023L && !nzchar(Sys.which("unzip")))
        stop("Install Info-ZIP unzip with Deflate64 support for the 2023 NCHS ZIP.")
    utils::unzip(archive, files = members[j], exdir = scratch, unzip = extractor)
    dat <- file.path(scratch, members[j])
    stopifnot(file.exists(dat), file.size(dat) == c(2539732104, 2524538016, 2543586318)[j])
    con <- file(dat, "rb")
    on.exit(close(con), add = TRUE, after = FALSE)
    all_ages <- synthetic <- 0
    pieces <- list()
    repeat {
        lines <- readLines(con, n = 100000L, warn = FALSE, encoding = "unknown")
        if (!length(lines)) break
        stopifnot(all(nchar(lines, type = "bytes") >= 811L))
        lines <- lines[substr(lines, 20, 20) %chin% c("1", "2", "3")]
        od <- is_overdose(substr(lines, 146, 148))
        t404 <- rep(FALSE, length(lines))
        # All 20 record-axis conditions occupy 5 bytes each.
        axis <- substr(lines[od], 344, 443)
        t404[od] <- grepl("T404", axis, fixed = TRUE)
        all_ages <- all_ages + sum(od)
        synthetic <- synthetic + sum(t404)
        age <- as_num(substr(lines, 71, 73))
        sex <- substr(lines, 69, 69)
        keep <- which(substr(lines, 70, 70) == "1" & age %in% 18:65 & sex %chin% c("M", "F"))
        if (!length(keep)) next
        x <- data.table(
            cell = findInterval(age[keep], c(25L, 35L, 45L, 55L)) + 5L * (sex[keep] == "M"),
            occ = as_num(substr(lines[keep], 806, 809)),
            native = as_num(substr(lines[keep], 810, 811)),
            od = od[keep], syn = t404[keep])
        pieces[[length(pieces) + 1L]] <- x[, .(overdose = sum(od), t404 = sum(syn),
            othercause = sum(!od)), by = .(cell, occ, native)]
    }
    stopifnot(all_ages == c(105007L, 79384L, 69391L)[j],
              synthetic == c(72776L, 47735L, 37713L)[j])
    z <- rbindlist(pieces)[, .(overdose = sum(overdose), t404 = sum(t404),
        othercause = sum(othercause)), by = .(cell, occ, native)]
    z[, without := overdose - t404]
    z[, year := year_id]
    stopifnot(all(z$without >= 0), all(z$cell %in% 0:9),
              sum(z$overdose) == c(96691L, 71770L, 61815L)[j])
    setorder(z, cell, occ, native)
    write_annual(z, paste0("us", year_id))
    message("Verified public NCHS mortality for ", year_id)
}

if (mode %in% c("public", "full")) {
    stopifnot(requireNamespace("digest", quietly = TRUE))
    options(timeout = max(1800, getOption("timeout")))
    start_block("public")
    # Public resident archives, sizes in bytes and SHA-256 digests.
    meta <- data.frame(
        source = c("nvss", "nvss", "nvss"),
        year = c(2023, 2024, 2025),
        file = c("mort2023us.zip", "mort2024us.zip", "mort2025us.zip"),
        bytes = c(156822442, 149555529, 150936845),
        sha256 = c("d181d0e12fea6b2f7f3138f0426f829b890d6dc8d6626ff37a032ffc87fc932d",
            "7f61a343a5c014d66cb028425cb2b849d96af9156abf0b6d054a7cb23ee630e2",
            "e3c250861204f33d3d1be8c52952c241211437d2371a545377598e3ffcd7d9c4"),
        url = c("https://ftp.cdc.gov/pub/Health_Statistics/NCHS/Datasets/DVS/mortality/mort2023us.zip",
            "https://ftp.cdc.gov/pub/Health_Statistics/NCHS/Datasets/DVS/mortality/mort2024us.zip",
            "https://ftp.cdc.gov/pub/Health_Statistics/NCHS/Datasets/DVS/mortality/mort2025us.zip"),
        stringsAsFactors = FALSE
    )
    stopifnot(nrow(meta) == 3L, setequal(meta$year, 2023:2025))
    for (yr in 2023:2025) national_year(yr, public_archive(meta[meta$year == yr, ]))
    finish_block("public")
}

# Restricted All Counties records. Apply the NCHS coding and collapse to mortality
# cells here. Only Stata relates these counts to geographic or occupational maps.
if (mode %in% c("restricted", "full")) {
    start_block("restricted")
    fields <- c("data_year","month_of_death","occ_state_fips","res_state_fips",
        "res_county_fips","res_status","sex","age_unit","age_number",
        "icd10_underlying_cause","occupation_4_digit","hispanic_origin_race_recode","educ_2003")
    # State fields contain postal abbreviations despite their names.
    states <- strsplit("AL AK AZ AR CA CO CT DE FL GA HI ID IL IN IA KS KY LA ME MD MA MI MN MS MO MT NE NV NH NJ NM NY NC ND OH OK OR PA RI SC SD TN TX UT VT VA WA WV WI WY DC"," ")[[1]]
    codes <- c(1,2,4,5,6,8,9,10,12,13,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,
        30,31,32,33,34,35,36,37,38,39,40,41,42,44,45,46,47,48,49,50,51,53,54,55,56,11)
    fips <- setNames(codes,states)
    stopifnot(fips["IN"]==18, fips["WV"]==54, fips["DC"]==11)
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
        chunks <- vector("list",length(parts))
        for(i in seq_along(parts)) {
            x <- read_source(parts[i])
            stopifnot(nrow(x)>0,all(fields %in% names(x)),all(as_num(x$data_year)==yr))
            m <- as_num(x$month_of_death)
            stopifnot(all(m %in% 1:12))
            counts <- counts+tabulate(m,12)
            od <- is_overdose(x$icd10_underlying_cause)
            keep <- which(od & as_num(x$res_status) %in% 1:3 & as_txt(x$occ_state_fips) %chin% states &
                as_num(x$age_unit)==1L & as_num(x$age_number) %in% 18:65 & as_txt(x$sex) %chin% c("M","F"))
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
        totals <- rbindlist(chunks)[, .(deaths = sum(deaths)), by = .(county, age, male, occ, race, edu)]
        totals[, year := yr]
        stopifnot(nrow(totals) > 0, all(totals$deaths >= 1L))
        setorder(totals, county, age, male, occ, race, edu)
        write_annual(totals, paste0("county", yr))
        message("Prepared private NCHS mortality for ", yr)
    }
    finish_block("restricted")
}
message("NCHS preparation complete. Open run.do in Stata for the analysis.")
