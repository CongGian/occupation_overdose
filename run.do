version 17
* Occupation, Pay, and Disparities in Drug Overdose Mortality, 2023-2025
* Step 2. After 01_nchs.R, start in this folder in a fresh Stata session.
* With no arguments, run the national study and download missing Census inputs.
* Set the three defaults below OR pass them to do run.do in the same order.
args mode root net
if "`mode'"=="" {
    local mode "public"
    local net "online"
    local root ""
}
if "`net'"=="" local net "offline"
if c(changed) {
    display as error "Save changes to your data before running this study."
    exit 4
}
clear all
set more off
set varabbrev off
set type double
set linesize 140
set seed 11723
confirm file "code/census_sources.do"
confirm file "code/occupations.do"
confirm file "code/groups.do"
local here "`c(pwd)'"
if "`root'"=="" & "`mode'"=="public" {
    quietly cd ..
    local root "`c(pwd)'/Gian_overdose_work"
    quietly cd "`here'"
}
if "`root'"=="" | !inlist("`net'","online","offline") {
    display as error "Specify a mode, an external workspace and online or offline."
    exit 198
}
local root=subinstr("`root'",char(92),"/",.)
if !regexm("`root'","^(/|[a-zA-Z]:/)") | strpos("/`root'/","/../") {
    display as error "Give an absolute workspace path without parent-directory references."
    exit 198
}
local allowed "public full restricted national local setup extract"
local known : list mode in allowed
if !`known' & !regexm("`mode'","^(cps202[345]|nvss202[345]|acs(2019|202[234]))$") {
    display as error "Unknown mode"
    exit 198
}
if inlist("`mode'","full","restricted","local","extract") {
    local authorized : environment OD_RESTRICTED
    if ("`authorized'"!="YES" & "$OD_RESTRICTED"!="YES") | "`net'"!="offline" {
        display as error "Restricted work requires an approved offline environment. See README."
        exit 198
    }
}
if "`mode'"=="public" & !direxists("`root'") capture mkdir "`root'"
if !direxists("`root'") {
    display as error "Supply an existing external workspace in an authorized location."
    exit 198
}
quietly cd "`root'"
global BASE "`c(pwd)'"
quietly cd "`here'"
if strpos(lower("$BASE/"),lower("`here'/"))==1 {
    display as error "Keep the workspace outside the source directory."
    exit 198
}
global NET "`net'"
global W "$BASE/work"
global OUT "$BASE/results"
foreach sub in raw work results {
    capture mkdir "$BASE/`sub'"
    assert direxists("$BASE/`sub'")
}

* Verify the handoff before processing large survey files.
local blocks
if inlist("`mode'","public","full") | substr("`mode'",1,4)=="nvss" local blocks public
if inlist("`mode'","full","restricted","extract") local blocks `blocks' restricted
foreach block of local blocks {
    local ready "$BASE/nchs/`block'.ready"
    capture confirm file "`ready'"
    if _rc {
        display as error "Run 01_nchs.R for `block' data in this workspace first."
        exit 601
    }
    tempname f
    file open `f' using "`ready'", read text
    file read `f' tag
    file close `f'
    if "`tag'"!="NCHS-v2" exit 459
    if "`block'"=="public" {
        foreach y in 2023 2024 2025 {
            confirm file "$BASE/nchs/us`y'.dta"
        }
    }
    else {
        foreach y in 2023 2024 {
            confirm file "$BASE/nchs/county`y'.dta"
        }
    }
}

* 1. Build the occupation dictionary and common geographic areas.
capture erase "$W/`mode'.done"
if inlist("`mode'","setup","public","full") do code/setup.do

* 2. Process CPS and ACS. Match the R mortality counts to occupational groups.
foreach group in cps acs nvss {
    foreach year in 2019 2022 2023 2024 2025 {
        if "`group'"=="acs" & `year'==2025 continue
        if "`group'"!="acs" & `year'<2023 continue
        if inlist("`mode'","public","full","`group'`year'") do code/`group'.do `year'
    }
}

* 3. National estimates, checks and displays.
if inlist("`mode'","public","full","national") {
    do code/national.do
    do code/figures.do national
    do code/verify.do national
    do code/workbook.do national
}

* 4. Merge county mortality with geographic definitions and analyze local disparities.
if inlist("`mode'","full","restricted","extract") do code/restricted.do
if inlist("`mode'","full","restricted","local") {
    do code/local.do
    do code/figures.do local
    do code/verify.do local
    do code/workbook.do local
}
file open passed using "$W/`mode'.done", text write replace
file write passed "`mode' completed" _n
file close passed
display as result "Completed `mode'"
