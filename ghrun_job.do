* ghrun_job.do -- aiworkflow package. ghrun copies this file into the job
* folder and runs it in a separate batch Stata; do not run it by hand.
* It runs next.do from the job folder and writes ghrun_done.txt there:
*   rc=<return code of next.do>
*   result=<one-line test result, global AWTEST_RESULT set by awtest end>
*   log=<repository path of the log the job uploaded, global AWTEST_LOG>

local ghrun_dir : environment GHRUN_DIR
if `"`ghrun_dir'"' != "" quietly cd `"`ghrun_dir'"'
local ghrun_job : environment GHRUN_JOB
di as txt "ghrun job " as res `"`ghrun_job'"' as txt " in " as res `"`c(pwd)'"'
di as txt "Stata " c(stata_version) " on " c(os) ", " c(current_date) " " c(current_time)
global AWTEST_RESULT ""
global AWTEST_LOG ""
capture noisily do "next.do"
local ghrun_rc = _rc
if `"`ghrun_dir'"' != "" quietly cd `"`ghrun_dir'"'
tempname ghrun_fh
file open `ghrun_fh' using "ghrun_done.txt", write text replace
file write `ghrun_fh' "rc=`ghrun_rc'" _n
file write `ghrun_fh' `"result=$AWTEST_RESULT"' _n
file write `ghrun_fh' `"log=$AWTEST_LOG"' _n
file close `ghrun_fh'
di as txt "ghrun job finished, rc = `ghrun_rc'"
