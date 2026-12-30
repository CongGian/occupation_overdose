version 17
args y
do code/stage.do acs`y'
tempfile first
foreach part in a b {
    import delimited using "$W/unpack/psam_pus`part'.csv", varnames(1) case(lower) ///
        asdouble clear
    if `y'>=2023 rename state st
    local needed puma st adjinc pwgtp agep cow schl sex wagp wkhp wkl wkwn esr hisp occp rac1p
    if `y'==2024 keep `needed' pwgtp1-pwgtp80
    else keep `needed'
    rename occp occ
    capture confirm numeric variable occ
    if _rc destring occ, replace force
    quietly ds, has(type string)
    if "`r(varlist)'"!="" destring `r(varlist)', replace
    keep if inrange(agep,18,65) & inrange(st,1,56) & !inlist(st,3,7,11,14,43,52)
    merge m:1 occ using "$W/codebook.dta", keep(match) nogen
    assert inlist(sex,1,2) & pwgtp>0 & pwgtp<.
    keep if inlist(esr,1,2) | inlist(wkl,1,2)
    if "`part'"=="a" save `first', replace
    else append using `first'
    erase "$W/unpack/psam_pus`part'.csv"
}
quietly levelsof st, local(states)
local nstates : word count `states'
assert `nstates'==50
gen byte employed=inlist(esr,1,2)
if `y'<=2022 {
    keep if employed & inrange(cow,1,5) & wagp>0 & wagp<. & inrange(wkhp,35,99) & inrange(wkwn,50,52)
    gen double microdollars=wagp*adjinc
    gen double income=microdollars/1e6
    assert income>0 & income<.
    sort job income
    by job: gen double cum=sum(pwgtp)
    * First weighted CDF crossing. Do not interpolate between neighboring wages.
    by job: keep if cum>=cum[_N]/2
    by job: keep if _n==1
    * Match the original decimal rendering of binary64 medians to the cent.
    * For exact half-cents, (2*cents+1)/200 lies between two binary64 numbers.
    * Determine which is nearer using the integer remainder modulo 25.
    * Remainder zero means the midpoint is exact. Round those ties to even.
    assert microdollars==floor(microdollars) & microdollars<2^53
    gen double cents=floor(microdollars/10000)
    gen double rest=mod(microdollars,10000)
    gen int exponent=floor(ln(income)/ln(2))
    assert inrange(exponent,5,48)
    gen double residue=mod(mod(2*cents+1,25)*2^(49-exponent),25)
    gen byte up=(rest>5000) | (rest==5000 & (residue>12 | (residue==0 & mod(cents,2))))
    replace income=(cents+up)/100
    keep job income
    sort income job
    gen byte rank=_n
    gen byte lower=rank<=6
    gen byte six=inlist(job,13,14,15,19,20,22)
    assert _N==22
    save "$W/pay`y'.dta", replace
    exit
}
gen byte male=sex==1
gen byte cell=(agep>=25)+(agep>=35)+(agep>=45)+(agep>=55)+5*male
gen double workers=pwgtp*employed
gen double recent=pwgtp
preserve
collapse (sum) workers recent, by(cell job)
gen int year=`y'
assert workers>0 & recent>=workers & _N==220
save "$W/acs`y'.dta", replace
restore
drop if inlist(st,2,15)
assert st!=11
gen long origin=100000*st+puma
merge m:1 origin using "$W/pumas.dta", assert(match using) keep(match) nogen
gen byte age=(agep>=35)+(agep>=50)
assert inrange(schl,1,24) & inrange(hisp,1,24)
gen byte race=cond(hisp>1,1,cond(rac1p==1,2,cond(rac1p==2,3,4)))
gen byte edu=schl>=18
gen double sample=employed
local by place age male race edu job
if `y'==2024 {
    preserve
    keep if employed
    keep `by' pwgtp1-pwgtp80
    recast double pwgtp1-pwgtp80
    collapse (sum) pwgtp1-pwgtp80, by(`by')
    save "$W/replicates.dta", replace
    restore
}
collapse (sum) workers recent sample, by(`by')
gen int year=`y'
isid `by'
save "$W/work`y'.dta", replace
