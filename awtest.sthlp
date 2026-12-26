{smcl}
{* *! version 1.0.1  26dec2026}
{vieweralsosee "ghrun" "help ghrun"}{...}
{vieweralsosee "ghlog" "help ghlog"}{...}
{vieweralsosee "aiworkflow" "help aiworkflow"}{...}
{title:Title}

{phang}
{bf:awtest} {hline 2} Test harness for test do-files: one log, one result line per test, a summary, upload


{title:Syntax}

{p 8 16 2}
{cmd:awtest begin} {it:name} [{cmd:,} {it:begin_options}]

{p 8 16 2}
{cmd:awtest run} {it:id} {it:command}

{p 8 16 2}
{cmd:awtest end} [{cmd:,} {opt noexit}]

{synoptset 22}{...}
{synopthdr:begin_options}
{synoptline}
{synopt:{opt log:file(filename)}}test log; default {it:name}{cmd:_test.log} in the working directory{p_end}
{synopt:{opt repo(owner/repo)}}repository for the log; default: as set by {helpb ghrun}, else global
{cmd:GHRUN_REPO}{p_end}
{synopt:{opt path(string)}}folder in the repository; default {cmd:logs/}{it:name}{cmd:/}{p_end}
{synopt:{opt topic(string)}}ntfy topic: send a phone notification at the end ...{p_end}
{synopt:{opt min:utes(#)}}... if the run took at least {it:#} minutes; default 10{p_end}
{synopt:{opt noupload}}do not upload the log{p_end}
{synoptline}


{title:Description}

{pstd}
{cmd:awtest} replaces the helper programs that each test do-file would otherwise carry.

{phang2}{cmd:awtest begin} opens the log (named {cmd:awtest}) and resets the results.{p_end}
{phang2}{cmd:awtest run} {it:id} {it:command} runs {it:command} with {cmd:capture noisily} and keeps one
line: {cmd:passed} or {cmd:FAILED rc=}{it:#}, the seconds, and a note the test may leave in the global {cmd:S_NOTE}. A
failing test does not stop the do-file. {it:id} is letters, digits or {cmd:_}.{p_end}
{phang2}{cmd:awtest end} writes the summary block, closes the log, uploads it with {helpb ghlog} (the file name ends in
{cmd:_ok} or {cmd:_rc9}), sends the notification if {opt topic()} was given, and exits with error 9 if any test
failed ({opt noexit}: return the results instead).{p_end}

{pstd}The summary block is the part of the log to read first:{p_end}

{phang2}{cmd:<<<SUMMARY mycmd}{p_end}
{phang2}{cmd:Stata 19 Windows 11 Dec 2026 19:03:12; awtest 1.0.1;  3.2 min}{p_end}
{phang2}{cmd:test 1: passed 2s}{p_end}
{phang2}{cmd:test 2: FAILED rc=9 5s n=43}{p_end}
{phang2}{cmd:failed: 2}{p_end}
{phang2}{cmd:adopath restored: yes}{p_end}
{phang2}{cmd:SUMMARY>>>}{p_end}

{pstd}
{cmd:adopath restored: no} means that the tests left the ado-path changed; the next line then shows the ado-path as it
is at the end.

{pstd}
The list of failed tests is also kept in the global {cmd:FAILS}. Tests should not use {cmd:clear all} or
{cmd:program drop _all}, which would drop the running harness; with {helpb ghrun} each run starts from a fresh
Stata anyway. Under {cmd:mutrun} (package stmutate) {cmd:awtest} stops at the first failure and does not upload or
notify.


{title:Example}

{phang2}{cmd:* test_mycmd.do}{p_end}
{phang2}{cmd:program define t1}{p_end}
{phang2}{cmd:    sysuse auto, clear}{p_end}
{phang2}{cmd:    mycmd price weight}{p_end}
{phang2}{cmd:    assert r(N) == 74}{p_end}
{phang2}{cmd:end}{p_end}
{phang2}{cmd:awtest begin mycmd, topic(my_ntfy_topic)}{p_end}
{phang2}{cmd:which mycmd}{p_end}
{phang2}{cmd:awtest run 1 t1}{p_end}
{phang2}{cmd:awtest run 2 rcof "mycmd, badoption" == 198}{p_end}
{phang2}{cmd:awtest end}{p_end}


{title:Stored results}

{pstd}{cmd:awtest end, noexit} stores:{p_end}

{synoptset 18 tabbed}{...}
{p2col 5 18 22 2: Scalars}{p_end}
{synopt:{cmd:r(N)}}number of tests{p_end}
{synopt:{cmd:r(failures)}}number of failed tests{p_end}
{synopt:{cmd:r(rc)}}9 if a test failed, else 0{p_end}

{p2col 5 18 22 2: Macros}{p_end}
{synopt:{cmd:r(result)}}e.g. {cmd:18/20 passed, failed: 3 7}{p_end}
{synopt:{cmd:r(failed)}}ids of the failed tests{p_end}
{synopt:{cmd:r(log)}}repository path of the uploaded log{p_end}
{p2colreset}{...}

{pstd}
The same result and log path are left in the globals {cmd:AWTEST_RESULT} and {cmd:AWTEST_LOG}, which {helpb ghrun}
reports.


{title:AI disclosure}

{pstd}
Developed using substantial work from Claude AI (Anthropic), with human supervision.
{p_end}


{title:Author}

{pstd}
Barna Szabó-Söderberg{break}
{it:Karolinska Institutet}{break}
{ul:barna.szabo@ki.se}
{p_end}
