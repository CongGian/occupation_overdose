version 17
* Common four-digit occupation code assignments and official public use geography.
do code/stage.do geo2020
quietly do code/occupations.do
isid occ
assert _N==565 & inrange(job,1,22)
save "$W/codebook.dta", replace
import delimited using "$BASE/raw/tract_puma.csv", clear varnames(1) case(lower) encoding(utf8)
keep if inrange(statefp,1,56) & !inlist(statefp,3,7,11,14,43,52) & !inlist(statefp,2,15)
quietly levelsof statefp, local(states)
local nstates : word count `states'
assert `nstates'==48
gen long county=1000*statefp+countyfp
gen long origin=100000*statefp+puma5ce
keep county origin
duplicates drop
isid county origin
* Connected components of the county-by-PUMA incidence graph.
gen long place=county
local changed=1
while `changed' {
    bysort origin: egen long p=min(place)
    bysort county: egen long c=min(p)
    count if c!=place
    local changed=r(N)
    replace place=c
    drop p c
}
assert floor(place/1000)==floor(county/1000)
bysort origin: assert place==place[1]
preserve
keep county place
duplicates drop
isid county
assert _N==3107
bysort place: gen int size=_N
count if size==1
assert r(N)==432
egen tag=tag(place)
count if tag
assert r(N)==992
keep county place
save "$W/counties.dta", replace
restore
keep origin place
duplicates drop
isid origin
assert _N==2441
save "$W/pumas.dta", replace

quietly do code/groups.do
isid job
assert _N==22
save "$W/jobnames.dta", replace
