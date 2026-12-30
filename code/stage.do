version 17
* Census inputs only. R prepares all NCHS files separately.
* 24 CPS archives, 4 ACS archives and 1 Census geographic crosswalk.
args key cache
display as text "Staging `key'"
capture erase "$W/`key'.ok"
quietly do code/census_sources.do
keep if inlist(source,"cps","acs","geo")
assert _N==29
isid file
assert regexm(file,"^[A-Za-z0-9_]+[.](zip|csv)$")
assert regexm(sha256,"^[a-f0-9]+$") & strlen(sha256)==64
assert regexm(url,"^https://www2[.]census[.]gov/[a-zA-Z0-9_./-]+$")
assert real(bytes)>0 & real(bytes)<. & inrange(real(stata_crc),0,4294967295)
keep if source+year=="`key'"
assert _N==cond(substr("`key'",1,3)=="cps",12,1)
gen byte sequence=real(month)
sort sequence
local codebase "`c(pwd)'"
capture mkdir "$W/unpack"
forvalues i=1/`=_N' {
    local name=file[`i']
    local link=url[`i']
    local kind=source[`i']
    local yr=year[`i']
    local archive "$BASE/raw/`name'"
    local path "`archive'"
    capture confirm file "`archive'"
    local fetch=(_rc!=0)
    if `fetch' {
        if "$NET"!="online" {
            display as error "Missing cached source `name'. Stage public Census inputs in raw/ before running."
            exit 601
        }
        local path "`archive'.part"
        display as text "Downloading `name'"
        copy "`link'" "`path'", replace
    }
    * Byte count and POSIX CRC for the pinned file, computed within Stata.
    quietly checksum "`path'"
    local actual=r(filelen)
    local crc=r(checksum)
    if `actual'!=real(bytes[`i']) | `crc'!=real(stata_crc[`i']) {
        display as error "Unexpected version of `name'. Verify it against code/census_sources.do."
        exit 459
    }
    if `fetch' {
        copy "`path'" "`archive'"
        erase "`path'"
    }
    if "`cache'"!="cache" & inlist("`kind'","cps","acs") {
        * Stata extracts the original public-use files into the private workspace.
        quietly cd "$W/unpack"
        capture noisily unzipfile "`archive'", replace
        local rc=_rc
        quietly cd "`codebase'"
        if `rc' exit `rc'
        if "`kind'"=="acs" {
            confirm file "$W/unpack/psam_pusa.csv"
            confirm file "$W/unpack/psam_pusb.csv"
            capture erase "$W/unpack/ACS`yr'_PUMS_README.pdf"
        }
        else {
            local member=subinstr("`name'",".zip",".dat",1)
            confirm file "$W/unpack/`member'"
        }
    }
}
tempname mark
file open `mark' using "$W/`key'.ok", text write replace
file write `mark' "`key'" _n
file close `mark'
display as text "Validated `key'"
