version 17
args y
do code/stage.do cps`y'
* Staging leaves the validated manifest in memory. Store the filenames before reading people.
isid sequence
assert inrange(sequence,1,12)
forvalues i=1/12 {
    local m=sequence[`i']
    local member`m'=subinstr(file[`i'],".zip",".dat",1)
}
tempfile stack
forvalues m=1/12 {
    local path "$W/unpack/`member`m''"
    infix byte month 16-17 int year 18-21 byte mis 63-64 byte st 93-94 byte age 122-123 ///
        byte sex 129-130 byte universe 161-162 byte employed 180-181 ///
        double weight 846-855 int occ 860-863 using "`path'", clear
    assert year==`y' & month==`m'
    * GESTFIPS is state of residence.
    keep if inrange(st,1,56) & !inlist(st,3,7,11,14,43,52)
    quietly levelsof st, local(states)
    local nstates : word count `states'
    assert `nstates'==50
    keep if universe==2 & inlist(employed,1,2) & inrange(age,18,65) & weight>0 & weight<.
    assert inlist(sex,1,2) & inrange(mis,1,8)
    quietly summarize weight, meanonly
    scalar total=r(sum)
    merge m:1 occ using "$W/codebook.dta", keep(match) nogen
    quietly summarize weight, meanonly
    assert r(sum)/total>.995
    gen byte cell=(age>=25)+(age>=35)+(age>=45)+(age>=55)+5*(sex==1)
    collapse (sum) weight, by(year month mis job cell)
    gen double workers=weight/10000
    drop weight
    if `m'>1 append using `stack'
    save `stack', replace
    erase "`path'"
}
gen int cohort=12*(year-2023)+month-(mis-1)-8*(mis>=5)
isid year month mis job cell
sort year month mis job cell
save "$W/cps`y'.dta", replace
