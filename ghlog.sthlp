{smcl}
{* *! version 1.2.1  26dec2026}
{vieweralsosee "ghpull" "help ghpull"}{...}
{vieweralsosee "aiworkflow" "help aiworkflow"}{...}
{title:Title}

{phang}
{bf:ghlog} {hline 2} Upload a file (log, ado, do, data) to a GitHub repository


{title:Syntax}

{p 8 16 2}
{cmd:ghlog} {cmd:using} {it:filename}{cmd:,} {opt repo(owner/repository)}
[{it:options}]

{synoptset 22}{...}
{synopthdr}
{synoptline}
{synopt:{opt repo(owner/repo)}}target repository; required{p_end}
{synopt:{opt path(string)}}path in the repository; a trailing {cmd:/} means a folder{p_end}
{synopt:{opt replace}}overwrite the file if it exists (creates it if not){p_end}
{synopt:{opt branch(string)}}branch; default is the repository's default branch{p_end}
{synopt:{opt message(string)}}commit message; default {cmd:ghlog: }{it:path}{p_end}
{synopt:{opt token:file(filename)}}file holding the token; default {cmd:~/.ghlog_token}{p_end}
{synopt:{opt rc(#)}}return code of the run; adds {cmd:_ok} ({it:#} = 0) or {cmd:_rc}{it:#} to the file name{p_end}
{synoptline}


{title:Description}

{pstd}
{cmd:ghlog} uploads {it:filename} to GitHub through the GitHub REST API, using
Stata's built-in Java. No PowerShell, git or Python is needed. Any file type
can be uploaded.

{pstd}
Where the file lands:

{p2colset 8 40 42 2}{...}
{p2col:{it:no path(), no replace}}{cmd:logs/}{it:name}{cmd:_}{it:yyyymmdd_hhmmss}{it:.ext} (always a new file){p_end}
{p2col:{opt path(dir/)}, no replace}{it:dir/name_timestamp.ext}{p_end}
{p2col:{opt replace}, no path()}{it:filename} at the repository root{p_end}
{p2col:{opt path(dir/)} {opt replace}}{it:dir/filename}{p_end}
{p2col:{opt path(dir/new.ext)}}exactly that path{p_end}

{pstd}
With {opt rc(#)}, {cmd:ghlog} adds the outcome of the run to the names in the first four rows, just before the
extension: {cmd:_ok} when {it:#} is 0, otherwise {cmd:_rc}{it:#}, for example
{cmd:logs/mycmd/test_mycmd_20261210_074512_ok.log} or {cmd:..._rc198.log}. A file listing then
shows which runs failed without opening them. Pass the return code that the do-file will exit
with, for example {cmd:rc(`rc')}. An empty {opt rc()} adds nothing. With {opt path(dir/new.ext)}
the name is used as given.

{pstd}
Without {opt replace}, uploading to a path that already exists fails with
HTTP 422, so nothing is overwritten by accident. Every upload is a commit, so earlier versions remain in the repository
history.

{pstd}
Close the log ({cmd:log close}) before uploading it. Use {cmd:log using} ...{cmd:, text}
(or {cmd:translate}) if you want a plain-text log rather than SMCL.


{marker setup}{...}
{title:One-time setup}

{phang}1. On GitHub: Settings > Developer settings > Personal access tokens >
Fine-grained tokens > Generate new token. Under {it:Repository access} choose
{it:Only select repositories} and pick the target repository. Under
{it:Permissions > Contents} choose {it:Read and write}. Set an expiry date.{p_end}

{phang}2. Save the token as one line in a plain text file named {cmd:.ghlog_token}
in your home folder (on Windows {cmd:C:\Users\}{it:you}{cmd:\.ghlog_token}), or
point to another file with {opt tokenfile()}. Alternatively set environment
variable {cmd:GHLOG_TOKEN}. Never put the token inside a do-file, ado-file
or the repository.{p_end}

{phang}3. Install the {helpb aiworkflow} package, which contains {cmd:ghlog}, or put {cmd:ghlog.ado} and
{cmd:ghlog.sthlp} in your PERSONAL ado folder
({cmd:sysdir}). Do not keep both: a copy in PERSONAL is found before the
installed one.{p_end}


{title:Examples}

{pstd}Upload a log as a new timestamped file{p_end}
{phang2}{cmd:. log using stcoxem_test.log, text replace}{p_end}
{phang2}{cmd:. * ... run tests ...}{p_end}
{phang2}{cmd:. log close}{p_end}
{phang2}{cmd:. ghlog using stcoxem_test.log, repo(myname/stata-logs)}{p_end}

{pstd}At the end of a test do-file: mark the log as passed or failed{p_end}
{phang2}{cmd:. local rc = _rc}{p_end}
{phang2}{cmd:. log close}{p_end}
{phang2}{cmd:. capture noisily ghlog using stcoxem_test.log, repo(myname/stata-logs) path(logs/stcoxem/) rc(`rc')}{p_end}
{phang2}{cmd:. exit `rc'}{p_end}

{pstd}Keep one rolling copy of the latest log{p_end}
{phang2}{cmd:. ghlog using stcoxem_test.log, repo(myname/stata-logs) path(latest/) replace}{p_end}

{pstd}Replace an ado-file in a code repository{p_end}
{phang2}{cmd:. ghlog using stcoxem.ado, repo(myname/stcoxem) replace message("fix EM step")}{p_end}

{pstd}Upload under a different name{p_end}
{phang2}{cmd:. ghlog using results.dta, repo(myname/stata-logs) path(data/results_v2.dta) replace}{p_end}


{title:Stored results}

{pstd}{cmd:ghlog} stores the following in {cmd:r()}:{p_end}
{synoptset 15 tabbed}{...}
{synopt:{cmd:r(url)}}web address of the uploaded file{p_end}
{synopt:{cmd:r(path)}}path of the file in the repository{p_end}
{synopt:{cmd:r(repo)}}repository{p_end}
{synopt:{cmd:r(status)}}{cmd:ok} or {cmd:rc}{it:#} with {opt rc()}; empty otherwise{p_end}


{title:Troubleshooting}

{pstd}
HTTP 401: token wrong or expired. HTTP 403: token lacks Contents write
access to this repository. HTTP 404: repository, branch or folder name
wrong, or the token cannot see the repository. HTTP 422: the file exists; add {opt replace}. Connection errors: the
network or a proxy blocks
api.github.com; ask IT to allow outbound HTTPS to that address.

{pstd}
Files above roughly 50 MB may be rejected by GitHub.


{title:Return codes}

{pstd}
198 bad {opt repo()} or {opt rc()}, empty token, or a token with a blank or line break in it; 601 file to upload or
token not found; 677 HTTP or network errors.


{marker stata16}{...}
{title:Stata 16 compatibility}

{pstd}
On Stata 17 and later, {cmd:ghlog} runs its Java code from the embedded {cmd:java:} block
of the ado-file. Stata 16 has no embedded Java, so there it calls the same Java code from the
plugin {cmd:aiworkflow.jar} (installed with the {helpb aiworkflow} package) through {helpb javacall}. This plugin route
was tested on Stata 19 by forcing it, but compatibility with Stata 16 itself is
{bf:assumed, not confirmed}: it has not been tested on a Stata 16 installation.

{pstd}
On Windows, Stata keeps {cmd:aiworkflow.jar} locked once a command has used it, so updating
or uninstalling the package can fail with error 608. Type {cmd:discard} first, or restart Stata.

{pstd}
Feedback on whether {cmd:ghlog} works on Stata 16, or what goes wrong there, is much appreciated: please write to
{ul:barna.szabo@ki.se}.


{title:AI disclosure}

{pstd}
This command was developed using substantial work from Claude AI (Anthropic), with human supervision.
{p_end}


{title:Author}

{pstd}
Barna Szabó-Söderberg{break}
{it:Karolinska Institutet}{break}
{ul:barna.szabo@ki.se}
{p_end}
