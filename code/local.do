version 17
* Run only in secure storage. All working files remain there, including all logs.
do code/local.mata
quietly {
    use "$W/deaths2023.dta", clear
    append using "$W/deaths2024.dta"
    assert !inlist(floor(place/1000),2,11,15)
    gen double assigned=deaths*(job>0)
    gen double omitted=deaths-assigned
    preserve
    collapse (sum) eligible=deaths assigned omitted, by(year)
    assert min(eligible,assigned,omitted)>10
    assert _N==2
    export delimited using "$OUT/local_flow.csv", replace
    restore
    keep if job>0
    drop assigned omitted
    merge m:1 job using "$W/groups.dta", assert(match) keepusing(six lower) nogen
    preserve
    keep if year==2024
    gen double men=deaths*male
    gen double age18to34=deaths*(age==0)
    gen double age35to49=deaths*(age==1)
    gen double age50to65=deaths*(age==2)
    gen double hs_or_less=deaths*(edu==0)
    gen double some_college_plus=deaths*(edu==1)
    gen double no_education_data=deaths*(edu<0)
    gen double hispanic=deaths*(race==1)
    gen double nh_white=deaths*(race==2)
    gen double nh_black=deaths*(race==3)
    gen double other_known=deaths*(race==4)
    gen double origin_unknown=deaths*(race==0)
    collapse (sum) deaths men-origin_unknown, by(six)
    rename deaths total
    gen women=total-men
    save "$W/characteristics.dta", replace
    restore
    drop lower six
    tempfile decedents
    save `decedents'
    local keys place age male race edu job
    use "$W/work2024.dta", clear
    merge 1:1 `keys' using "$W/replicates.dta", assert(match master) nogen
    append using "$W/work2023.dta"
    merge 1:1 year `keys' using `decedents', nogen
    foreach v in sample workers recent deaths {
        replace `v'=0 if missing(`v')
    }
    merge m:1 job using "$W/groups.dta", assert(match) keepusing(six lower) nogen
    save "$W/stack.dta", replace
    use "$W/pairs.dta", clear
    levelsof job, local(focal)
    foreach j of local focal {
        summarize comparator if job==`j', meanonly
        local comp`j'=r(min)
    }
}
mata: LocalResults=J(0,16,.)
foreach c in 1 2 `focal' {
    local designs "1 2 3 4 5"
    if `c'>2 local designs "4"
    quietly {
        use "$W/stack.dta", clear
        if `c'==1 {
            gen g=six
            gen tier=lower
        }
        if `c'==2 {
            gen g=lower
            gen tier=six
        }
        if `c'>2 {
            keep if year==2024 & inlist(job,`c',`comp`c'')
            gen g=job==`c'
        }
        foreach y in 2023 2024 {
            summarize deaths if year==`y', meanonly
            local n`y'=r(sum)
        }
        gen byte key=g+1+2*(year-2023)
    }
    foreach design of local designs {
        quietly {
            preserve
            local fields place
            if `design'>=2 local fields `fields' age male
            if `design'>=3 {
                keep if race>0
                local fields `fields' race
            }
            if `design'>=4 {
                keep if edu>=0
                local fields `fields' edu
            }
            if `design'==5 local fields `fields' tier
            local reps=(`design'==4 & `c'!=2)
            local rvlist ""
            if `reps' {
                unab rvlist : pwgtp1-pwgtp80
                local check : word count `rvlist'
                assert `check'==80
            }
            collapse (sum) deaths workers recent sample `rvlist', by(`fields' key)
            bysort `fields' (key): gen byte first=_n==1
            gen long idx=sum(first)
            mata: od_fit_all(LocalResults,`c',`design',(`n2023',`n2024'),`reps')
            restore
        }
    }
    display as result "Completed pooled model set `c'"
}
mata: st_matrix("localmat",LocalResults)
clear
matrix colnames localmat=block code spec year den threshold areas coverage_pct clusters ///
    ratio low high count0 count1 se_log_acs se_log_counts
svmat double localmat, names(col)
assert min(count0,count1,clusters)>10
assert !missing(low,high,ratio) & inrange(ratio,low,high)
assert low>0 if block!=2
isid block code spec year den threshold
label define spec 1 "area" 2 "age_sex" 3 "race" 4 "full" 5 "within_tier"
label values spec spec
decode spec, gen(design)
gen exposure=cond(den==1,"current",cond(den==2,"recent","fixed"))
gen support=cond(threshold==11,"survey11","positive")
gen contrast=cond(code==1,"six",cond(code==2,"lower","pair"))
sort block code spec year den threshold
save "$W/pooled.dta", replace

* Table 2. Only pooled margins and total contributing deaths are released to results.
preserve
keep if block==1 & code==1 & spec==4 & year==2024 & threshold==1 & den==1
assert _N==1
local other=count0[1]
local six=count1[1]
use "$W/characteristics.dta", clear
gen model_included=cond(six,`six',`other')
assert total-model_included>10
gen group=cond(six,"six","other")
foreach v of varlist total-model_included {
    assert `v'>10 & `v'<.
    if "`v'"!="total" gen pct_`v'=100*`v'/total
}
order group total
export delimited using "$OUT/Table2_characteristics.csv", replace
restore
preserve
keep if block==1
keep contrast design year support exposure areas coverage_pct ratio low high clusters
order contrast design year exposure support areas coverage_pct ratio low high clusters
export delimited using "$OUT/eTable2_levels.csv", replace
restore
preserve
keep if block==2
replace exposure=exposure+"_11survey" if threshold==11
rename (ratio low high) (change_pct lo_pct hi_pct)
keep contrast design exposure areas coverage_pct change_pct lo_pct hi_pct clusters
order contrast design exposure areas coverage_pct change_pct lo_pct hi_pct clusters
export delimited using "$OUT/Table3_trends.csv", replace
restore
preserve
keep if block==3
rename code job
merge m:1 job using "$W/pairs.dta", assert(match) keepusing(comparator) nogen
keep job comparator design support exposure areas coverage_pct ratio low high clusters
order job comparator design support exposure areas coverage_pct ratio low high clusters
save "$W/pair_results.dta", replace
export delimited using "$OUT/eTable4_pairs.csv", replace
restore
keep if block==4
gen job=cond(code==1,0,code)
merge 1:1 job using "$W/pairs.dta", keepusing(comparator) assert(master match) nogen
replace comparator=0 if job==0
rename comparator reference
rename ratio estimate
keep job reference estimate low high se_log_acs se_log_counts
order job reference estimate low high se_log_acs se_log_counts
sort job
export delimited using "$OUT/eTables2_4_survey.csv", replace
mata: mata clear
