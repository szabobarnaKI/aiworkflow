{smcl}
{* *! version 1.0.1  19dec2026}
{vieweralsosee "awtest" "help awtest"}{...}
{vieweralsosee "ghpull" "help ghpull"}{...}
{vieweralsosee "ghlog" "help ghlog"}{...}
{vieweralsosee "aiworkflow" "help aiworkflow"}{...}
{title:Title}

{phang}
{bf:ghrun} {hline 2} Run a job do-file from GitHub in a separate batch Stata and show a one-line result


{title:Syntax}

{p 8 16 2}
{cmd:ghrun} {it:job} [{cmd:,} {it:options}]

{synoptset 22}{...}
{synopthdr}
{synoptline}
{synopt:{opt repo(owner/repo)}}repository holding {cmd:jobs/}{it:job}{cmd:/next.do}; default: global
{cmd:GHRUN_REPO}{p_end}
{synopt:{opt root(folder)}}local folder; the job runs in {it:folder}{cmd:/}{it:job}; default: global
{cmd:GHRUN_ROOT}, else the working directory{p_end}
{synopt:{opt time:out(#)}}stop the batch Stata after {it:#} seconds; default 0 (no limit){p_end}
{synopt:{opt stata(filename)}}Stata executable for the batch run; default: the running Stata{p_end}
{synopt:{opt log:path(string)}}folder in the repository for the batch log; default {cmd:logs/}{it:job}{cmd:/}{p_end}
{synopt:{opt branch(string)}}branch to pull from and upload to{p_end}
{synopt:{opt token:file(filename)}}file holding the GitHub token (see {help ghlog##setup:help ghlog}){p_end}
{synopt:{opt nopull}}run the {cmd:next.do} already in the job folder{p_end}
{synopt:{opt noupload}}do not upload the batch log{p_end}
{synopt:{opt nohide}}show the batch Stata in the Windows taskbar (it is hidden by default){p_end}
{synoptline}


{title:Description}

{pstd}
{cmd:ghrun} runs one round of a test loop with a single command that never changes:

{phang2}1. It pulls the folder {cmd:jobs/}{it:job}{cmd:/} of the repository (with {helpb ghpull}) into
{it:root}{cmd:/}{it:job}. The folder holds {cmd:next.do}, the job to run, and any files next to it.{p_end}
{phang2}2. It starts a separate Stata in batch mode in that folder, which runs {cmd:next.do}. The job starts from a
fresh session: nothing from your session (programs, data, globals, loaded
Java classes) can leak into it, so no {cmd:discard} or reloading is needed.{p_end}
{phang2}3. It waits for the batch Stata to finish. Press {hi:Break} to stop it.{p_end}
{phang2}4. It prints one line: the outcome, the test result (if the job used {helpb awtest}), the run time and the
uploaded log.{p_end}

{pstd}
For example:

{phang2}{res:ghrun mycmd: ok | 20/20 passed | 3 min 12 s | logs/mycmd/mycmd_test_20261211_190312_ok.log}{p_end}
{phang2}{err:ghrun mycmd: rc 9 | 18/20 passed, failed: 3 7 | 41 s | logs/mycmd/mycmd_test_20261211_191020_rc9.log}{p_end}

{pstd}
If the job did not upload a log itself (no {cmd:awtest end}), {cmd:ghrun} uploads the batch log with {helpb ghlog}
as {it:logpath}{cmd:/}{it:job}{cmd:_ghrun_}{it:timestamp}{cmd:_ok.log} or {cmd:..._rc}{it:#}{cmd:.log}, so the
output can always be read from the repository.

{pstd}
In the batch Stata, the environment variables {cmd:GHRUN_ACTIVE} (1), {cmd:GHRUN_JOB}, {cmd:GHRUN_DIR} (the job
folder) and {cmd:GHRUN_REPO} are set; {cmd:next.do} can read them with
{cmd:local x : environment GHRUN_REPO}. {cmd:ghrun} runs only when you type it: it never starts jobs by itself.


{title:A job file}

{pstd}A typical {cmd:jobs/mycmd/next.do} pulls the files under test and runs the test do-file:{p_end}

{phang2}{cmd:local repo : environment GHRUN_REPO}{p_end}
{phang2}{cmd:ghpull ado/mycmd/, repo(`repo') match(mycmd*.ado mycmd*.sthlp test_mycmd.do)}{p_end}
{phang2}{cmd:adopath ++ "`c(pwd)'"}{p_end}
{phang2}{cmd:do test_mycmd.do}{p_end}

{pstd}and {cmd:test_mycmd.do} uses {helpb awtest} ({cmd:awtest begin}, {cmd:awtest run}, {cmd:awtest end}).


{title:Setup}

{pstd}Put the defaults in your {cmd:profile.do}, so that {cmd:ghrun mycmd} is all you type:{p_end}

{phang2}{cmd:global GHRUN_REPO "owner/repo"}{p_end}
{phang2}{cmd:global GHRUN_ROOT "C:/work"}{p_end}

{pstd}
On Windows the batch Stata runs without a taskbar icon (switch {cmd:/i}); {opt nohide} shows it. The batch Stata is the
same flavour as the running one (for example {cmd:StataMP-64.exe} in {cmd:c(sysdir_stata)}); give
another one in {opt stata()}. Your Stata licence must allow two Stata sessions at the same time.


{title:Examples}

{phang2}{cmd:. ghrun mycmd}{p_end}
{phang2}{cmd:. ghrun mycmd, timeout(1800)}{p_end}
{phang2}{cmd:. ghrun mycmd, nopull}{space 8}(rerun the local next.do){p_end}


{title:Stored results}

{synoptset 18 tabbed}{...}
{p2col 5 18 22 2: Scalars}{p_end}
{synopt:{cmd:r(rc)}}return code of {cmd:next.do}; 1 if stopped or ended without a result{p_end}
{synopt:{cmd:r(seconds)}}run time{p_end}
{synopt:{cmd:r(lost)}}1 if the end of the run was taken from the result file only (should be 0){p_end}
{synopt:{cmd:r(hidden)}}1 if the batch Stata was started without a taskbar icon (Windows switch {cmd:/i}){p_end}

{p2col 5 18 22 2: Macros}{p_end}
{synopt:{cmd:r(status)}}{cmd:ok}, {cmd:failed}, {cmd:timeout}, {cmd:break} or {cmd:noresult}{p_end}
{synopt:{cmd:r(line)}}the one-line result{p_end}
{synopt:{cmd:r(result)}}test result from {cmd:awtest end}, e.g. {cmd:18/20 passed, failed: 3 7}{p_end}
{synopt:{cmd:r(log)}}repository path of the uploaded log{p_end}
{synopt:{cmd:r(batchlog)}}local batch log{p_end}
{synopt:{cmd:r(dir)}}job folder{p_end}
{p2colreset}{...}

{pstd}
{cmd:ghrun} itself exits without an error when the job fails; the outcome is in {cmd:r(rc)} and {cmd:r(status)}.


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
