version 17
* Run in a fresh Stata session from the package root before circulation.
* The repository contains the programs and one README.
if c(changed) exit 4
local expectedroot 01_nchs.R README.md run.do
local expectedcode acs.do census_sources.do cps.do figures.do groups.do local.do local.mata ///
    national.do national.mata nvss.do occupations.do restricted.do setup.do stage.do verify.do workbook.do
local expectedtools check_release.do compare.do
local ndocs=0
foreach folder in root code tools {
    local path "`folder'"
    if "`folder'"=="root" local path "."
    local selected `expected`folder''
    local files : dir "`path'" files "*", respectcase
    if "`folder'"=="root" {
        local gitfile .git
        local files : list files - gitfile
    }
    local extra : list files - selected
    if `"`extra'"'!="" {
        display as error "Unexpected file in `path'. Review the release directory."
        exit 459
    }
    local dirs : dir "`path'" dirs "*", respectcase
    if "`folder'"=="root" {
        local ok code tools .git
        local dirs : list dirs - ok
    }
    if `"`dirs'"'!="" {
        display as error "Unexpected subdirectory of `path'."
        exit 459
    }
    foreach f of local selected {
        confirm file "`path'/`f'"
        quietly checksum "`path'/`f'"
        if r(filelen)==0 | r(filelen)>=150000 exit 459
        local ++ndocs
    }
}

quietly do code/census_sources.do
assert _N==29
isid file
isid source year month
assert inlist(source,"cps","geo","acs")
assert regexm(file,"^[a-z0-9_]+[.](csv|zip)$")
assert regexm(url,"^https://www2[.]census[.]gov/[a-zA-Z0-9_./-]+$")
assert regexm(sha256,"^[0-9a-f]+$") & strlen(sha256)==64
assert real(bytes)>0 & real(bytes)<. & inrange(real(stata_crc),0,4294967295)
assert inlist(real(year),2023,2024) if source=="cps"
assert inlist(real(year),2019,2022,2023,2024) if source=="acs"
assert year=="2020" if source=="geo"
assert inrange(real(month),1,12) if source=="cps"
assert month=="0" if source!="cps"
foreach s in cps geo acs {
    count if source=="`s'"
    assert r(N)==cond("`s'"=="cps",24,cond("`s'"=="acs",4,1))
}
quietly do code/groups.do
isid job
assert _N==22 & inrange(job,1,22)
tempfile jobs
save "`jobs'"
quietly do code/occupations.do
isid occ
assert _N==565
merge m:1 job using "`jobs'", assert(match) nogen
clear
display as result "Passed. `ndocs' source files, 29 Census inputs, 565 occupation codes, 22 groups."
