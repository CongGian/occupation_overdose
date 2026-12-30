version 17
args block
if "`block'"=="national" {
    use "$W/plot1.dta", clear
    sort rate2024 job
    gen byte index=_n
    forvalues i=1/22 {
        label define joblab `i' "`=occupation[`i']'", add
    }
    label values index joblab
    export delimited using "$OUT/Figure1_data.csv", replace
    * Log spacing separates the low mortality rates. Bold labels denote the 6 CDC groups.
    forvalues i=1/22 {
        if six[`i'] label define joblab `i' "{bf:`=occupation[`i']'}", modify
    }
    twoway (rspike rate2024 rate2023 index, horizontal lcolor(black) lwidth(medthin)) ///
        (scatter index rate2023, msymbol(Oh) mcolor(black)) ///
        (scatter index rate2024, msymbol(O) mcolor(black)), ///
        graphregion(color(white)) plotregion(color(white)) ///
        ylabel(1(1)22, valuelabel angle(0) labsize(small) nogrid) ///
        xscale(log range(5 160)) xlabel(5 10 20 40 80 160, nogrid) ///
        xtitle("Standardized deaths per 100,000 workers" "(log scale)", size(small)) ytitle("") ///
        legend(order(2 "2023" 3 "2024") rows(1) size(small) region(lstyle(none))) ///
        xsize(10) ysize(7) name(national,replace) scheme(s2mono)
    graph export "$OUT/Figure1.pdf", replace
    graph export "$OUT/Figure1.png", width(3200) replace
}
else {
    use "$W/pair_results.dta", clear
    keep if exposure=="current" & support=="positive"
    merge m:1 job using "$W/pairs.dta", assert(match) nogen
    merge m:1 job using "$W/jobnames.dta", keep(match) nogen
    rename occupation first
    rename job index_job
    rename comparator job
    merge m:1 job using "$W/jobnames.dta", keep(match) nogen
    rename job comparator
    rename index_job job
    rename occupation second
    assert _N==6
    gen label=first+" vs "+second
    sort ratio
    gen byte index=_n
    forvalues i=1/6 {
        label define matchlab `i' "`=label[`i']'", add
    }
    label values index matchlab
    export delimited using "$OUT/Figure2_data.csv", replace
    * Print the two occupations on separate lines at journal width.
    forvalues i=1/6 {
        local a=first[`i']
        local b=second[`i']
        label define matchlab `i' `""{bf:`a'}" "vs `b'""', modify
    }
    twoway (rcap low high index, horizontal lcolor(black)) ///
        (scatter index ratio, msymbol(S) mcolor(black)), xscale(log range(.4 10)) ///
        xline(1, lcolor(black) lpattern(dash)) xlabel(.5 "0.5" 1 2 4 8, nogrid labsize(medsmall)) ///
        ylabel(1(1)6, valuelabel angle(0) labsize(medsmall) nogrid noticks) ///
        yscale(range(.5 6.5) noline) ytitle("") legend(off) ///
        graphregion(color(white)) plotregion(color(white)) xsize(8) ysize(5.5) ///
        xtitle("Adjusted rate ratio and simultaneous 95% CI" "(log scale)", size(medsmall)) ///
        scheme(s2mono) name(localfig,replace)
    graph export "$OUT/Figure2.pdf", replace
    graph export "$OUT/Figure2.png", width(3200) replace
}
