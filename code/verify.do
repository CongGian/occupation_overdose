version 17
args block
if "`block'"=="national" {
    use "$W/us.dta", clear
    sort year
    isid year
    assert _N==2 & year==2022+_n
    assert eligible==assigned+omitted & assigned==deaths6+deaths16
    assert min(deaths6,deaths16,omitted,men,young)>10
    assert inrange(coverage,0,100) & inrange(pct_workers6,0,100)
    assert abs(ratio-rate_six/rate_other)<1e-9
    assert inrange(ratio,low_ratio,high_ratio) & low_ratio>0
    assert inrange(rate_six,low_six,high_six) & inrange(rate_other,low_other,high_other)
    scalar ratio23=ratio[1]
    scalar ratio24=ratio[2]
    scalar diff_gap=gap[2]-gap[1]
    use "$W/changes.dta", clear
    isid contrast
    assert _N==13 & start==2023 & end==2024
    assert abs(change_pct-100*(last_ratio/first_ratio-1))<1e-8
    assert inrange(change_pct,lo_pct,hi_pct)
    assert abs(first_ratio-ratio23)+abs(last_ratio-ratio24)<1e-8 if inlist(contrast,"six","all")
    quietly summarize change_pct if contrast=="lower", meanonly
    scalar rr_low=1+r(mean)/100
    assert abs(change_pct-100*(ratio24/ratio23/rr_low-1))<1e-8 if contrast=="paired"
    use "$W/checks.dta", clear
    assert _N==1 & start==2023 & end==2024
    assert abs(gap_change-diff_gap)<1e-8 & inrange(gap_change,gap_low,gap_high)
    assert !missing(acs_pct,recent_pct,fixed_pct) & omit_min_pct<=omit_max_pct
    display as result "National checks passed."
}
else {
    use "$W/pooled.dta", clear
    assert inrange(coverage_pct,0,100) & clusters<=48 & areas<=992 & areas>=clusters
    assert clusters>10 & count0>10 & count1>10
    assert _N>=53 & _N<=59
    count if block==4
    assert r(N)==7
    count if block==1
    assert r(N)==20
    count if block==2
    assert r(N)==14
    count if block==3 & threshold==1
    assert r(N)==12
    * Independently reconcile each replicate point estimate and standard error.
    keep if year==2024 & spec==4 & den==1 & threshold==1 & block!=2 & code!=2
    bysort code (block): assert _N==2 & block[2]==4 & abs(ratio[1]-ratio[2])<1e-9
    keep if block==4
    gen double width=invnormal(1-.025/cond(code==1,1,6))*sqrt(se_log_acs^2+se_log_counts^2)
    assert abs(ln(high/ratio)-width)<1e-8 & abs(ln(ratio/low)-width)<1e-8
    display as result "Geographic checks passed."
}
