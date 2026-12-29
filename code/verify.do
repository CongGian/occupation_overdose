version 17
args block
if "`block'"=="national" {
    use "$W/us.dta", clear
    sort year
    assert _N==3
    assert eligible==cond(year==2023,96691,cond(year==2024,71770,61815))
    assert assigned==cond(year==2023,71315,cond(year==2024,52327,44640))
    assert abs(ratio-cond(year==2023,3.7345303,cond(year==2024,3.5085266,3.3602998)))<1e-6
    assert abs(rate_six-58.9597674)<1e-6 if year==2025
    use "$W/changes.dta", clear
    assert _N==39
    assert abs(change_pct+10.020819)<1e-5 if contrast=="six" & end-start==2
    assert abs(change_pct+5.574517)<1e-5 if contrast=="paired" & end-start==2
    assert abs(lo_pct+8.3888163)<1e-5 if contrast=="paired" & end-start==2
    assert abs(change_pct-.81661747)<1e-5 if contrast=="T404" & start==2024
    use "$W/checks.dta", clear
    assert abs(reassignment_pct-6.46758879)<1e-5 if start==2024
    assert abs(acs_pct+3.27982089)<1e-5 if start==2023 & end==2024
    assert abs(gap_change+31.68898394)<1e-5 if end-start==2
    display as result "National checks passed."
}
else {
    use "$W/pooled.dta", clear
    assert inrange(coverage_pct,0,100) & clusters<=49 & areas>=clusters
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
