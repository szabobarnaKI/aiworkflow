{smcl}
{* *! version 1.4.3  26dec2026}
{vieweralsosee "ghpull" "help ghpull"}{...}
{vieweralsosee "ghlog" "help ghlog"}{...}
{vieweralsosee "ntfy" "help ntfy"}{...}
{vieweralsosee "alarm" "help alarm"}{...}
{vieweralsosee "ghrun" "help ghrun"}{...}
{vieweralsosee "awtest" "help awtest"}{...}
{title:Title}

{phang}
{bf:aiworkflow} {hline 2} Tools for developing and running Stata code with an AI assistant


{title:Commands}

{synoptset 12}{...}
{synopt:{helpb ghpull}}download updated files from a (private) GitHub repository, reload the commands, optionally run a
do-file{p_end}
{synopt:{helpb ghlog}}upload a log (or any file) to a GitHub repository{p_end}
{synopt:{helpb ntfy}}send a push notification to a phone through ntfy (https://ntfy.sh){p_end}
{synopt:{helpb alarm}}play a sound on the computer, even when Windows system sounds are off (Windows){p_end}
{synopt:{helpb ghrun}}pull a job do-file from GitHub, run it in a separate batch Stata, show a one-line result{p_end}
{synopt:{helpb awtest}}test harness for test do-files: one result line per test, a summary block, upload{p_end}
{p2colreset}{...}


{title:Description}

{pstd}
The package supports a test loop in which code is written outside Stata (for
example by an AI assistant), stored in a GitHub repository, and run on your
own computer:

{phang2}1. {cmd:ghpull} fetches the newest files and makes Stata use them.{p_end}
{phang2}2. A test do-file runs and writes a log.{p_end}
{phang2}3. {cmd:ghlog} uploads the log, so it can be read without copying it by hand.{p_end}
{phang2}4. {cmd:ntfy} tells your phone, and {cmd:alarm} tells you in the room, that a long run has finished.{p_end}

{pstd}
{cmd:ghrun} does steps 1 to 3 with one command that never changes ({cmd:ghrun mycmd}): it runs the job file
{cmd:jobs/mycmd/next.do} from the repository in a fresh batch Stata and prints a one-line result. {cmd:awtest}
gives test do-files a common structure, so every log ends with the same summary block.

{pstd}
All commands use Stata's built-in Java, so no git, curl, PowerShell or Python
is needed (Stata 16 or later; see {help aiworkflow##stata16:Stata 16 compatibility}). {cmd:ghpull} and {cmd:ghlog} share
one GitHub token (environment
variable {cmd:GHLOG_TOKEN} or the file {cmd:~/.ghlog_token}); see
{help ghlog##setup:the setup in help ghlog}.


{title:Installation}

{pstd}From a public GitHub repository or a local folder holding the package files:{p_end}

{phang2}{cmd:. net install aiworkflow, from("}{it:url_or_folder}{cmd:") replace}{p_end}
{phang2}{cmd:. net get aiworkflow, from("}{it:url_or_folder}{cmd:")}{space 4}(copies {cmd:run_template.do} to the
working directory){p_end}

{pstd}
If you copied {cmd:ghpull}, {cmd:ghlog}, {cmd:ntfy} or {cmd:alarm} into your PERSONAL folder
earlier, delete those copies: PERSONAL is searched before PLUS, so an old copy
there would be used instead of the installed one. {cmd:which ghpull} shows
which file Stata uses.


{title:Example: ghrun and awtest}

{pstd}With {cmd:global GHRUN_REPO "owner/repo"} and {cmd:global GHRUN_ROOT "C:/work"} in {cmd:profile.do}, each
round is{p_end}

{phang2}{cmd:. ghrun mycmd}{p_end}

{pstd}where {cmd:jobs/mycmd/next.do} in the repository pulls the files and runs the test do-file, and the test
do-file is built with {cmd:awtest begin}, {cmd:awtest run} and {cmd:awtest end}; see {helpb ghrun} and {helpb awtest}.


{title:Example: a runner do-file}

{pstd}
Keep a small runner on your computer and rerun it after each round of fixes
({cmd:run_template.do} is a template):{p_end}

{phang2}{cmd:* run_mycmd.do}{p_end}
{phang2}{cmd:ghpull ado/mycmd/, repo(owner/repo) dir("C:/work/mycmd") match(mycmd*.ado mycmd*.sthlp test_mycmd.do) reload cd}{p_end}
{phang2}{cmd:do test_mycmd.do}{p_end}

{pstd}and end the test do-file with{p_end}

{phang2}{cmd:log close tlog}{p_end}
{phang2}{cmd:capture noisily ghlog using "test_mycmd.log", repo(owner/repo) path(logs/mycmd/) rc(`rc')}{p_end}
{phang2}{cmd:ntfy "test_mycmd finished, rc=`rc'", topic(}{it:your_topic}{cmd:)}{p_end}
{phang2}{cmd:alarm, sound(chimes)}{p_end}


{marker stata16}{...}
{title:Stata 16 compatibility}

{pstd}
On Stata 17 and later, the commands run their Java code from the embedded {cmd:java:} blocks
of their ado-files. Stata 16 has no embedded Java, so there they call the same Java code from the
plugin {cmd:aiworkflow.jar} (installed with this package) through {helpb javacall}. This plugin route was tested on
Stata 19 by forcing it, but compatibility with Stata 16 itself is
{bf:assumed, not confirmed}: it has not been tested on a Stata 16 installation.

{pstd}
On Windows, Stata keeps {cmd:aiworkflow.jar} locked once a command has used it, so updating
or uninstalling the package can fail with error 608. Type {cmd:discard} first, or restart Stata.

{pstd}
Feedback on whether the commands work on Stata 16, or what goes wrong there, is much appreciated: please write to
{ul:barna.szabo@ki.se}.


{title:AI disclosure}

{pstd}
These commands were developed using substantial work from Claude AI (Anthropic), with human supervision.
{p_end}


{title:Author}

{pstd}
Barna Szabó-Söderberg{break}
{it:Karolinska Institutet}{break}
{ul:barna.szabo@ki.se}
{p_end}
