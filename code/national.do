version 17
* National estimates and flows. No microdata are exported to results.
do code/national.mata
use "$W/pay2019.dta", clear
rename income income2019
rename lower low2019
keep job income2019 low2019
merge 1:1 job using "$W/pay2022.dta", assert(match) nogen
assert lower==low2019
merge 1:1 job using "$W/jobnames.dta", assert(match) nogen
sort rank
save "$W/groups.dta", replace
export delimited using "$OUT/eTable3_pay.csv", replace
* Choose comparison groups without using mortality outcomes.
preserve
keep if six==0
keep job income
rename job comparator
rename income pay_control
tempfile pool
save `pool'
restore
keep if six
cross using `pool'
gen double distance=abs(ln(income/pay_control))
bysort job (distance comparator): keep if _n==1
keep job comparator income pay_control distance
assert _N==6
save "$W/pairs.dta", replace

use "$W/cps2023.dta", clear
append using "$W/cps2024.dta" "$W/cps2025.dta"
isid year month mis job cell
mata: Emp=rotation_weights()
* Keep CPS composite weights in integer units for Table 1. Their four implied
* decimal places and the 11-month average give a common divisor of 110000.
* Convert only after summing so row order cannot change a printed total.
gen double units=round(workers*10000)
assert abs(workers*10000-units)<.001 & units>=0 & units<2^53
collapse (sum) units, by(year job cell)
gen double workers=units/110000
tempfile annual
save `annual'
use "$W/acs2023.dta", clear
append using "$W/acs2024.dta"
rename workers acs
merge 1:1 year job cell using `annual', assert(match using) nogen
save `annual', replace
use "$W/nvss2023.dta", clear
append using "$W/nvss2024.dta" "$W/nvss2025.dta"
merge 1:1 year job cell using `annual', assert(match master) nogen
merge m:1 job using "$W/groups.dta", assert(match master) nogen
gen double eligible=overdose
gen double omitted=overdose*(job==0)
gen double assigned=overdose-omitted
gen double men=assigned*(cell>=5)
gen double young=assigned*(mod(cell,5)<2)
gen double deaths6=assigned*(six==1)
gen double deaths16=assigned*(six==0)
gen double employment6=units*(six==1)
gen double employment16=units*(six==0)
preserve
collapse (sum) eligible omitted assigned men young deaths6 deaths16 employment6 employment16, by(year)
assert employment6<2^53 & employment16<2^53
replace employment6=employment6/110000
replace employment16=employment16/110000
foreach n of varlist eligible-deaths16 {
    assert `n'>10 & `n'<.
}
gen double coverage=100*assigned/eligible
gen double pct_omitted=100*omitted/eligible
gen double pct_deaths16=100*deaths16/assigned
gen double pct_men=100*men/assigned
gen double pct_young=100*young/assigned
gen double pct_deaths6=100*deaths6/assigned
gen double pct_workers6=100*employment6/(employment6+employment16)
save "$W/flow.dta", replace
restore
keep if job>0
sort year job cell
assert _N==660 & job==mod(floor((_n-1)/10),22)+1 & cell==mod(_n-1,10)
mata: assert(max(abs(Emp[.,1]-st_data(.,"workers")))<.00001)
mata: analyze_us(Emp)
clear
matrix colnames rates_us=year job rate low high
svmat double rates_us, names(col)
preserve
keep if job<=22
merge m:1 job using "$W/groups.dta", assert(match) keepusing(occupation six) nogen
order job occupation year rate low high
sort job year
export delimited using "$OUT/eTable1_occupations.csv", replace
keep job occupation six rate year
reshape wide rate, i(job) j(year)
gen pct_change=100*(rate2025/rate2023-1)
save "$W/plot1.dta", replace
restore
keep if job>22
reshape wide rate low high, i(year) j(job)
foreach n in rate low high {
    rename `n'23 `n'_six
    rename `n'24 `n'_other
    rename `n'25 `n'_ratio
}
rename rate_ratio ratio
gen gap=rate_six-rate_other
merge 1:1 year using "$W/flow.dta", assert(match) nogen
order year eligible omitted assigned men young deaths6 deaths16 employment6 employment16
sort year
save "$W/us.dta", replace
export delimited using "$OUT/Table1_national.csv", replace

clear
matrix colnames changes_us=id start end first_ratio last_ratio change_pct lo_pct hi_pct
svmat double changes_us, names(col)
label define tests 1 "six" 2 "lower" 3 "both" 4 "six_only" 5 "lower_only" 6 "T404" ///
 7 "without" 8 "female" 9 "male" 10 "other_causes" 11 "paired" 12 "overdose_vs_other" 13 "all"
label values id tests
decode id, gen(contrast)
drop id
order contrast
sort contrast start end
save "$W/changes.dta", replace
preserve
keep if inlist(contrast,"six","lower","paired","both","six_only","lower_only")
export delimited using "$OUT/eTable5_changes.csv", replace
restore
keep if end-start==1 & inlist(contrast,"all","T404","without","female","male","other_causes","overdose_vs_other")
export delimited using "$OUT/eTable6_outcomes.csv", replace

use "$W/us.dta", clear
rename year end
keep end deaths6 omitted
tempfile denom
save `denom'
clear
matrix colnames sensitivity_us=start end gap_start gap_end gap_change gap_low gap_high ///
 fixed_pct omit_min_pct omit_max_pct acs_pct recent_pct
svmat double sensitivity_us, names(col)
merge m:1 end using `denom', keep(match) nogen
gen contrast="six"
merge 1:1 contrast start end using "$W/changes.dta", keep(match) nogen
assert _N==3
gen reassignment_pct=100*deaths6*(first_ratio/last_ratio-1)/omitted
drop contrast deaths6 omitted first_ratio last_ratio change_pct lo_pct hi_pct
sort start end
save "$W/checks.dta", replace
export delimited using "$OUT/eTable6_sensitivity.csv", replace
mata: mata clear
