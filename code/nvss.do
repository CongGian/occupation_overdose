version 17
* R has already applied the death definition and created mortality counts.
* First external merge. Check Census occupations against the NCHS broad recode.
args y
use "$BASE/nchs/us`y'.dta", clear
isid year cell occ native, missok
assert year==`y' & inrange(cell,0,9)
assert overdose==t404+without & !missing(overdose, t404, without, othercause)
merge m:1 occ using "$W/codebook.dta", keep(master match) nogen
replace job=0 if missing(job)
assert job==cond(inrange(native,1,22),native,0) if overdose>0
* Retain the NCHS broad group for the other-cause comparison as in the paper.
replace job=cond(inrange(native,1,22),native,0)
recast double overdose t404 without othercause
collapse (sum) overdose t404 without othercause, by(year job cell)
isid year job cell
save "$W/nvss`y'.dta", replace
