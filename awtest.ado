*! version 1.0.1  26dec2026
*! awtest: test harness for Stata test do-files (begin, run, end): one log,
*! one result line per test, a SUMMARY block, upload with ghlog

program define awtest, rclass
    version 16
    * parse on the comma too: "awtest end, noexit" must give "end"
    gettoken sub 0 : 0, parse(" ,")
    if "`sub'" == "begin" {
        _awt_begin `0'
    }
    else if "`sub'" == "run" {
        _awt_run `0'
    }
    else if "`sub'" == "end" {
        _awt_end `0'
        return add
    }
    else {
        di as err "awtest: subcommand must be begin, run or end"
        exit 198
    }
end

* awtest begin <name> [, ...]: open the log, reset the results
program define _awt_begin
    syntax name(name=name id="test name") [, LOGfile(string) REPO(string) ///
        PATH(string) TOPIC(string) MINutes(real 10) noUPLOAD ]
    if `"`logfile'"' == "" local logfile "`name'_test.log"
    if `"`repo'"' == "" local repo : environment GHRUN_REPO
    if `"`repo'"' == "" local repo `"$GHRUN_REPO"'
    if `"`path'"' == "" local path "logs/`name'/"
    if `"`repo'"' != "" & !regexm(`"`repo'"', "^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$") {
        di as err "repo() must have the form {it:owner/repository}"
        exit 198
    }
    local logfile = subinstr(`"`logfile'"', "\", "/", .)
    mata: st_local("pabs", strofreal(pathisabs(st_local("logfile"))))
    if !`pabs' local logfile = subinstr(`"`c(pwd)'"', "\", "/", .) + "/" + `"`logfile'"'

    * under mutrun (stmutate): the failure list goes to the global it names
    local failg : environment MUTRUN_FAILG
    if "`failg'" == "" local failg "FAILS"
    local mut : environment MUTRUN_ACTIVE

    * results of an earlier awtest run in this session
    foreach id of global AWTEST_IDS {
        global AWTEST_R_`id'
    }
    global AWTEST_NAME    "`name'"
    global AWTEST_FILE    `"`logfile'"'
    global AWTEST_REPO    `"`repo'"'
    global AWTEST_PATH    `"`path'"'
    global AWTEST_TOPIC   `"`topic'"'
    global AWTEST_MINUTES "`minutes'"
    global AWTEST_UPLOAD  = ("`upload'" == "")
    global AWTEST_FAILG   "`failg'"
    global AWTEST_MUT     = ("`mut'" == "1")
    global AWTEST_AP0     `"`c(adopath)'"'
    global AWTEST_T0      = clock(c(current_date) + " " + c(current_time), "DMYhms")
    global AWTEST_IDS     ""
    global AWTEST_RESULT  ""
    global AWTEST_LOG     ""
    global `failg'        ""
    global MUT_RCS        ""
    global MUT_TIMES      ""
    global S_NOTE         ""

    capture log close awtest
    log using `"`logfile'"', text replace name(awtest)
    di as txt "awtest `name': Stata " c(stata_version) " on " c(os) ", " ///
        c(current_date) " " c(current_time)
    di as txt `"log: `logfile'"'
    di as txt `"adopath: `c(adopath)'"'
end

* awtest run <id> <command>: run one test, keep its result line
program define _awt_run
    gettoken id 0 : 0
    if "$AWTEST_NAME" == "" {
        di as err "awtest run: type awtest begin first"
        exit 198
    }
    if !regexm("`id'", "^[A-Za-z0-9_]+$") | strlen("`id'") > 22 {
        di as err `"awtest run: test id `id' must be letters, digits or _ (at most 22)"'
        exit 198
    }
    if `"`0'"' == "" {
        di as err "awtest run `id': no command given"
        exit 198
    }
    local failg "$AWTEST_FAILG"
    if "`failg'" == "" local failg "FAILS"
    local ids " $AWTEST_IDS "
    if strpos("`ids'", " `id' ") {
        di as err "awtest run: test id `id' used twice"
        exit 198
    }
    global AWTEST_IDS "$AWTEST_IDS `id'"

    * under mutrun: stop at the first failure (fail fast)
    if 0$AWTEST_MUT & `"${`failg'}"' != "" {
        global AWTEST_R_`id' "skipped"
        exit
    }

    di as txt _n "{hline 10} test `id' {hline 10}"
    global S_NOTE ""
    * start time in a local, not a scalar: the test may drop all scalars
    local t0 = clock(c(current_date) + " " + c(current_time), "DMYhms")
    capture noisily `0'
    local rc = _rc
    local s = round((clock(c(current_date) + " " + c(current_time), "DMYhms") - `t0') / 1000)
    local note `"$S_NOTE"'
    if `"`note'"' != "" local note `" `note'"'
    if `rc' {
        di as err "  -> test `id' FAILED (rc = `rc')"
        global `failg' `"${`failg'} `id'"'
        global MUT_RCS "$MUT_RCS `id':`rc'"
        global AWTEST_R_`id' `"FAILED rc=`rc' `s's`note'"'
    }
    else {
        di as res "  -> test `id' passed"
        global AWTEST_R_`id' `"passed `s's`note'"'
    }
    global MUT_TIMES "$MUT_TIMES `id':`s'"
end

* awtest end: SUMMARY block, close and upload the log, exit 9 if a test failed
program define _awt_end, rclass
    syntax [, noEXIT ]
    if "$AWTEST_NAME" == "" {
        di as err "awtest end: type awtest begin first"
        exit 198
    }
    local name "$AWTEST_NAME"
    local failg "$AWTEST_FAILG"
    if "`failg'" == "" local failg "FAILS"
    local fails `"${`failg'}"'
    local fails : list retokenize fails
    local nf : word count `fails'
    local n : word count $AWTEST_IDS
    local nskip 0
    foreach id of global AWTEST_IDS {
        if `"${AWTEST_R_`id'}"' == "skipped" local ++nskip
    }
    local npass = `n' - `nf' - `nskip'
    local result "`npass'/`n' passed"
    if `nf' local result "`result', failed: `fails'"
    if `nskip' local result "`result', skipped: `nskip'"
    * compare without compound quotes: adopath ++/- can put them around every entry
    local ap0 = subinstr(subinstr(`"$AWTEST_AP0"', char(96) + char(34), "", .), char(34) + char(39), "", .)
    local ap1 = subinstr(subinstr(`"`c(adopath)'"', char(96) + char(34), "", .), char(34) + char(39), "", .)
    local aprest = cond(`"`ap1'"' == `"`ap0'"', "yes", "no")
    tempname min
    scalar `min' = (clock(c(current_date) + " " + c(current_time), "DMYhms") - $AWTEST_T0) / 60000

    * ---- compact summary between the markers: read this block first
    di as txt _n "<<<SUMMARY `name'"
    di as txt "Stata " c(stata_version) " " c(os) " " c(current_date) " " c(current_time) ///
        "; awtest 1.0.1; " %4.1f `min' " min"
    foreach id of global AWTEST_IDS {
        di as txt "test `id': ${AWTEST_R_`id'}"
    }
    di as txt "failed: " cond(`nf', "`fails'", "none")
    di as txt "adopath restored: `aprest'"
    if "`aprest'" == "no" di as txt `"adopath now: `ap1'"'
    di as txt "SUMMARY>>>"
    local rc = cond(`nf', 9, 0)
    capture log close awtest

    * ---- upload and notify (not for mutants run by mutrun)
    local log ""
    if $AWTEST_UPLOAD & !0$AWTEST_MUT {
        if `"$AWTEST_REPO"' == "" {
            di as txt "(awtest: no repo() and no global GHRUN_REPO: the log was not uploaded)"
        }
        else {
            capture noisily ghlog using `"$AWTEST_FILE"', repo($AWTEST_REPO) path($AWTEST_PATH) rc(`rc')
            if !_rc local log `"`r(path)'"'
        }
    }
    if `"$AWTEST_TOPIC"' != "" & !0$AWTEST_MUT & `min' >= $AWTEST_MINUTES {
        capture noisily ntfy "`name': `result'", topic($AWTEST_TOPIC) title("Stata") ///
            priority(`=cond(`nf', 5, 3)') tags(`=cond(`nf', "x", "white_check_mark")')
    }
    di as txt "awtest `name': " cond(`nf', "{err}", "{res}") "`result'"
    global AWTEST_RESULT "`result'"
    global AWTEST_LOG    `"`log'"'
    global AWTEST_NAME   ""

    return local result "`result'"
    return local failed "`fails'"
    return local log    `"`log'"'
    return scalar N = `n'
    return scalar failures = `nf'
    return scalar rc = `rc'
    if `rc' & "`exit'" == "" exit `rc'
end
