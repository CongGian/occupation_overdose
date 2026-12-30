version 17
* Use only in the authorized workspace. R has already prepared county death cells.
* Match to common areas and occupations before combining with ACS in local.do.
local allowed : environment OD_RESTRICTED
if ("`allowed'"!="YES" & "$OD_RESTRICTED"!="YES") | "$NET"!="offline" exit 198
quietly {
    foreach y in 2023 2024 {
        use "$BASE/nchs/county`y'.dta", clear
        isid year county age male occ race edu, missok
        assert !inlist(floor(county/1000),2,11,15)
        assert year==`y' & inrange(age,0,2) & inlist(male,0,1)
        assert inrange(race,0,4) & inlist(edu,-1,0,1) & deaths>=1 & deaths<.
        merge m:1 county using "$W/counties.dta", assert(match using) keep(match) nogen
        assert floor(place/1000)==floor(county/1000)
        merge m:1 occ using "$W/codebook.dta", keep(master match) nogen
        replace job=0 if missing(job)
        recast double deaths
        collapse (sum) deaths, by(year place age male race edu job)
        isid year place age male race edu job
        summarize deaths, meanonly
        local eligible=r(sum)
        assert `eligible'>10
        summarize deaths if job>0, meanonly
        assert r(sum)>10 & `eligible'-r(sum)>10 & r(sum)/`eligible'>.50
        save "$W/deaths`y'.dta", replace
    }
}
display as result "Geographic mortality merges complete."
