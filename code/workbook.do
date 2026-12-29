version 17
* Unrounded estimates for the journal displays. Keep local and national releases separate.
args block
if "`block'"=="national" {
    local tabs Table1_national eTable1_occupations eTable3_pay eTable5_changes ///
        eTable6_outcomes eTable6_sensitivity Figure1_data
}
else {
    local tabs local_flow Table2_characteristics Table3_trends eTable2_levels ///
        eTable4_pairs eTables2_4_survey Figure2_data
}
local book "$OUT/`block'_tables.xlsx"
local first=1
foreach t of local tabs {
    import delimited using "$OUT/`t'.csv", varnames(1) asdouble clear
    if `first' export excel using "`book'", sheet("`t'") firstrow(variables) replace
    else export excel using "`book'", sheet("`t'", replace) firstrow(variables)
    local first=0
}
