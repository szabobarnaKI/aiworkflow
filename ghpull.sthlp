{smcl}
{* *! version 1.1.1  26dec2026}
{vieweralsosee "ghlog" "help ghlog"}{...}
{vieweralsosee "aiworkflow" "help aiworkflow"}{...}
{title:Title}

{phang}
{bf:ghpull} {hline 2} Download updated files from a (private) GitHub repository, overwrite the local copies, and
optionally reload ados and run a test do-file


{title:Syntax}

{p 8 16 2}
{cmd:ghpull} {it:repopath} [{it:repopath} ...] {cmd:,}
{opt repo(owner/repository)} [{it:options}]

{pstd}
{it:repopath} is a file or a folder in the repository, for example
{cmd:ado/stcoxem/} or {cmd:ado/stcoxem/stcoxem.ado}; use {cmd:.} for the
repository root. Quote paths that contain spaces.

{synoptset 22 tabbed}{...}
{synopthdr}
{synoptline}
{syntab:Main}
{p2coldent:* {opt repo(owner/repo)}}repository, e.g. {cmd:szabobarnaKI/claude_communication}{p_end}
{synopt:{opt dir(folder)}}local folder to write to; default is the current working directory; created if needed{p_end}
{synopt:{opt branch(name)}}branch, tag or commit; default is the repository's default branch{p_end}
{synopt:{opt match(patterns)}}only files in folders whose names match one of the space-separated
patterns, e.g. {cmd:match(*.ado *.sthlp stcoxem_test.do)}; {cmd:*} and {cmd:?} wildcards, case-insensitive{p_end}
{synopt:{opt rec:ursive}}include subfolders (written to matching subfolders of {opt dir()}){p_end}
{synopt:{opt force}}download even files that are already identical{p_end}

{syntab:After downloading}
{synopt:{opt reload}}drop programs defined in the pulled .ado files, clear Mata, and put {opt dir()} first in the
adopath, so the next call of each command loads the new file{p_end}
{synopt:{opt nomata:clear}}with {opt reload}: do not clear Mata{p_end}
{synopt:{opt cd}}change the working directory to {opt dir()}{p_end}
{synopt:{opt do(dofile)}}run {it:dofile} afterwards; looked for in the working directory, then in {opt dir()}{p_end}

{syntab:Access}
{synopt:{opt token:file(file)}}file with the GitHub token; default {cmd:~/.ghlog_token}{p_end}
{synoptline}
{p 4 6 2}* {opt repo()} is required.{p_end}


{title:Description}

{pstd}
{cmd:ghpull} is the download counterpart of {helpb ghlog}. It reads the
requested files and folders through the GitHub contents API and writes each
file into {opt dir()}, replacing an older local copy. A file whose local copy
is already identical (same git blob checksum) is not downloaded again, so a
repeated call only transfers what changed. Each download is checked against
GitHub's checksum and written to a temporary file first, so an interrupted
transfer never leaves a half-written file.

{pstd}
Folders are pulled non-recursively unless {opt recursive} is given; files are
written flat into {opt dir()}. A file named explicitly is always pulled, even
if it does not match {opt match()}.

{pstd}
With {opt reload}, {cmd:ghpull} reads every pulled .ado file, drops all
programs it defines (the command and its subprograms, which would otherwise
cause "program already defined" on reload), clears Mata, rebuilds the Mata
library index if a .mlib was pulled, and moves {opt dir()} to the front of the
adopath. The commands are then loaded from the new files on their next call. This works for ados containing a
{cmd:java:} block too, because they are
autoloaded rather than {cmd:run}. {cmd:which} is shown for each pulled
command. Programs defined in {cmd:ghpull.ado} itself are never dropped.

{pstd}
The token is found the same way as by {helpb ghlog}: environment variable
{cmd:GHLOG_TOKEN} first, then {opt tokenfile()} or {cmd:~/.ghlog_token}. It needs
{it:Contents: read} access to the repository. Without a token, only public
repositories can be read.


{title:Remarks}

{pstd}
{bf:Running tests with do().} The do-file runs inside {cmd:ghpull}. If a test
do-file uses {cmd:clear all}, {cmd:discard} or {cmd:program drop _all}, do not
run it through {opt do()}; put {cmd:ghpull} and {cmd:do} on two lines of a small
runner do-file instead (see the examples).

{pstd}
{bf:Bootstrapping.} Install the {helpb aiworkflow} package, which contains
{cmd:ghpull}, or copy {cmd:ghpull.ado} and {cmd:ghpull.sthlp} once by hand
into your PERSONAL folder (see {cmd:sysdir}); do not keep both, because a copy
in PERSONAL is found before the installed one. Later versions of {cmd:ghpull}
itself can be pulled with {cmd:ghpull ado/aiworkflow/, repo(...) dir("`c(sysdir_personal)'") match(ghpull.*)}; they are
used after {cmd:program drop ghpull}.

{pstd}
{bf:Java plugins (.jar).} When a pulled file is a {cmd:.jar}, {cmd:ghpull} notes it: a Java plugin
called with {helpb javacall} keeps its old classes until you type {cmd:discard}. On Windows a jar that
has been used is also locked, so {cmd:ghpull} cannot overwrite it (error 603) until you type {cmd:discard}. This also
applies to {cmd:aiworkflow.jar} itself on Stata 16.


{title:Examples}

{pstd}A runner do-file kept on your computer, rerun after each round of fixes:{p_end}

{phang2}{cmd:* run_stcoxem.do}{p_end}
{phang2}{cmd:ghpull ado/stcoxem/, repo(szabobarnaKI/claude_communication) dir("C:/work/stcoxem") match(stcoxem*.ado *.sthlp stcoxem_test.do) reload cd}{p_end}
{phang2}{cmd:do stcoxem_test.do}{p_end}

{pstd}The same in one line, when the test file does not use {cmd:clear all}:{p_end}

{phang2}{cmd:. ghpull ado/stcoxem/, repo(szabobarnaKI/claude_communication) dir("C:/work/stcoxem") reload cd do(stcoxem_test.do)}{p_end}

{pstd}Single files from another branch:{p_end}

{phang2}{cmd:. ghpull ado/docx/docx.ado ado/docx/docx.sthlp, repo(szabobarnaKI/docx) branch(dev) dir("C:/work/docx")}{p_end}


{title:Stored results}

{pstd}{cmd:ghpull} stores the following in {cmd:r()} (posted after the {opt do()} file has run):{p_end}

{synoptset 20 tabbed}{...}
{p2col 5 20 24 2: Scalars}{p_end}
{synopt:{cmd:r(n_new)}}files that did not exist locally{p_end}
{synopt:{cmd:r(n_updated)}}files that were replaced{p_end}
{synopt:{cmd:r(n_unchanged)}}files already identical{p_end}

{p2col 5 20 24 2: Macros}{p_end}
{synopt:{cmd:r(files)}}quoted list of the files written (new or updated){p_end}
{synopt:{cmd:r(allfiles)}}quoted list of all files pulled, including unchanged ones{p_end}
{synopt:{cmd:r(dir)}}absolute local folder{p_end}
{synopt:{cmd:r(repo)}}repository{p_end}


{title:Return codes}

{pstd}
198 bad {opt repo()}, a path that is not a file or folder, or a token with a blank or line break in it; 601 token file
in
{opt tokenfile()} or do-file not found; 603 a local file cannot be written; 677 HTTP or network errors (401 bad
token, 403 no permission or rate limit, 404 repository, branch or path not found or not visible to the token).


{title:Author}

{pstd}
Barna Szabó-Söderberg{break}
{it:Karolinska Institutet}{break}
{ul:barna.szabo@ki.se}
{p_end}

{pstd}Uses Stata's built-in Java (Stata 16 or later; see {help ghpull##stata16:Stata 16 compatibility}).{p_end}


{marker stata16}{...}
{title:Stata 16 compatibility}

{pstd}
On Stata 17 and later, {cmd:ghpull} runs its Java code from the embedded {cmd:java:} block
of the ado-file. Stata 16 has no embedded Java, so there it calls the same Java code from the
plugin {cmd:aiworkflow.jar} (installed with the {helpb aiworkflow} package) through {helpb javacall}. This plugin route
was tested on Stata 19 by forcing it, but compatibility with Stata 16 itself is
{bf:assumed, not confirmed}: it has not been tested on a Stata 16 installation.

{pstd}
On Windows, Stata keeps {cmd:aiworkflow.jar} locked once a command has used it, so updating
or uninstalling the package can fail with error 608. Type {cmd:discard} first, or restart Stata.

{pstd}
Feedback on whether {cmd:ghpull} works on Stata 16, or what goes wrong there, is much appreciated: please write to
{ul:barna.szabo@ki.se}.


{title:AI disclosure}

{pstd}
This command was developed using substantial work from Claude AI (Anthropic), with human supervision.
{p_end}
