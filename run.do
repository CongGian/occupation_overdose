version 17
* Step 2. Supply a mode (full, survey, analysis or census) and the external workspace.
args mode root
if !inlist("`mode'","full","survey","analysis","census") exit 198
local net "offline"
local authorized : environment OD_RESTRICTED
if "`mode'"=="census" local net "online"
else if "`authorized'"!="YES" & "$OD_RESTRICTED"!="YES" {
    display as error "Use an approved offline workspace. See README.md."
    exit 198
}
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
local root=subinstr("`root'",char(92),"/",.)
if !regexm("`root'","^(/|[a-zA-Z]:/)") | strpos("/`root'/","/../") {
    display as error "Give an absolute workspace path without parent-directory references."
    exit 198
}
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

* Fetch the public inputs in a separate, internet-connected workspace.
if "`mode'"=="census" {
    if direxists("$BASE/nchs") | "`authorized'"=="YES" | "$OD_RESTRICTED"=="YES" exit 198
    foreach key in geo2020 cps2023 cps2024 acs2019 acs2022 acs2023 acs2024 {
        do code/stage.do `key' cache
    }
    display as result "Census files ready in raw/"
    exit
}
* Use all 12 months of each year.
capture erase "$W/`mode'.done"
if inlist("`mode'","full","analysis") {
    file open flag using "$BASE/nchs/states.ready", read text
    file read flag tag
    file close flag
    if "`tag'"!="NVSS-50-v2" exit 459
    foreach year in 2023 2024 {
        confirm file "$BASE/nchs/us`year'.dta"
        confirm file "$BASE/nchs/county`year'.dta"
    }
}
if inlist("`mode'","full","survey") {
    capture erase "$W/survey.done"
    do code/setup.do
    foreach year in 2023 2024 {
        do code/cps.do `year'
    }
    foreach year in 2019 2022 2023 2024 {
        do code/acs.do `year'
    }
    file open done using "$W/survey.done", text write replace
    file write done "Census-50-v2" _n
    file close done
}
if inlist("`mode'","full","analysis") {
    file open flag using "$W/survey.done", read text
    file read flag tag
    file close flag
    if "`tag'"!="Census-50-v2" exit 459
    foreach year in 2023 2024 {
        do code/nvss.do `year'
    }
    do code/national.do
    do code/figures.do national
    do code/verify.do national
    do code/workbook.do national
    do code/restricted.do
    do code/local.do
    do code/figures.do local
    do code/verify.do local
    do code/workbook.do local
    file open passed using "$W/`mode'.done", text write replace
    file write passed "`mode' completed" _n
    file close passed
}
display as result "Completed `mode'"
