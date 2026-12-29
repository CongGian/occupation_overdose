version 17
* Optional local check of two runs. Arguments are the two results/ folders
* followed by public or full. The full comparison stays in approved storage.
args current reference mode
if "`mode'"=="" local mode "public"
if !inlist("`mode'","public","full") | "`current'"=="" | "`reference'"=="" exit 198
if c(changed) exit 4
set more off
local tables Table1_national eTable1_occupations eTable3_pay eTable5_changes ///
    eTable6_outcomes eTable6_sensitivity Figure1_data
if "`mode'"=="full" {
    local allowed : environment OD_RESTRICTED
    if "`allowed'"!="YES" & "$OD_RESTRICTED"!="YES" exit 198
    local tables `tables' local_flow Table2_characteristics Table3_trends ///
        eTable2_levels eTable4_pairs eTables2_4_survey Figure2_data
}
local Table1_national year
local eTable1_occupations year job
local eTable3_pay job
local eTable5_changes contrast start end
local eTable6_outcomes contrast start end
local eTable6_sensitivity start end
local Figure1_data job
local local_flow year
local Table2_characteristics group
local Table3_trends contrast design exposure
local eTable2_levels contrast design year exposure support
local eTable4_pairs job comparator design exposure support
local eTables2_4_survey job reference
local Figure2_data job comparator

tempfile previous
local total=0
local nc=0
local nt=0
local maxerr=0
foreach table of local tables {
    display as text "Comparing `table'"
    local key ``table''
    quietly {
        import delimited using "`reference'/`table'.csv", clear varnames(1) asdouble
        isid `key'
        unab fields : _all
        local stats : list fields - key
        foreach v of local stats {
            rename `v' ref_`v'
        }
        save "`previous'", replace
        import delimited using "`current'/`table'.csv", clear varnames(1) asdouble
        unab newfields : _all
        local equal : list fields == newfields
        if !`equal' exit 459
        isid `key'
        merge 1:1 `key' using "`previous'", assert(match) nogen
        foreach v of local stats {
            capture confirm numeric variable `v'
            if _rc {
                assert `v'==ref_`v'
                local nt=`nt'+_N
            }
            else {
                assert missing(`v')==missing(ref_`v')
                assert `v'==ref_`v' if ref_`v'==floor(ref_`v')
                tempvar delta
                gen double `delta'=abs(`v'-ref_`v')
                if inlist("`v'","employment6","employment16") {
                    * Convert reported annual averages back to original CPS integer units.
                    assert round(`v'*110000)==round(ref_`v'*110000)
                }
                else assert `delta'<=1e-8 if `delta'<.
                summarize `delta', meanonly
                if r(N)>0 {
                    local nc=`nc'+r(N)
                    local maxerr=max(`maxerr',r(max))
                }
                drop `delta'
            }
        }
        local total=`total'+1
    }
}
clear
display as result "Matched `total' files, `nc' numeric entries and `nt' text entries beyond the row keys."
display as result "Largest absolute difference = " %12.5g `maxerr'
