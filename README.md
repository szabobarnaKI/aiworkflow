# aiworkflow

A Stata package that simplifies work with AI, by providing a simple way to share logs and test results without copy-pasting to the chat.

Code written by an AI assistant goes to a GitHub repository; `ghpull` brings it into Stata, a test do-file runs, `ghlog` uploads the log back to GitHub where the assistant can read it, and `ntfy` or `alarm` tells you when the run has finished.

| Command | Version | What it does |
|---|---|---|
| `ghpull` | 1.1.0 | download updated files from a (private) GitHub repository, reload the commands, optionally run a do-file |
| `ghlog`  | 1.2.0 | upload a log, or any other file, to a GitHub repository; `rc()` marks the file name as passed (`_ok`) or failed (`_rc#`) |
| `ntfy`   | 1.1.0 | send a push notification to your phone through [ntfy](https://ntfy.sh) |
| `alarm`  | 2.2.0 | play a sound on the computer, even when Windows system sounds are off |
| `ghrun`  | 1.0.0 | pull a job do-file (`jobs/<job>/next.do`) from GitHub, run it in a separate batch Stata, print a one-line result |
| `awtest` | 1.0.0 | test harness for test do-files: one result line per test, a summary block, upload with `ghlog` |

All of them use Stata's built-in Java, so you don't need git, curl, PowerShell or Python.

## Install

Copy this into Stata:

```stata
net install aiworkflow, from("https://raw.githubusercontent.com/szabobarnaKI/aiworkflow/main/") replace
```

To also get the runner template (`run_template.do`, copied to your working directory):

```stata
net get aiworkflow, from("https://raw.githubusercontent.com/szabobarnaKI/aiworkflow/main/")
```

Then type `help aiworkflow`.

If you copied `ghpull`, `ghlog`, `ntfy` or `alarm` into your PERSONAL folder earlier, delete those copies: Stata searches PERSONAL before PLUS, so it would keep using them. `which ghpull` shows which file is used.

Requires Stata 16 or later (`alarm`: Windows only).

### Stata 16 compatibility (assumed, not confirmed)

On Stata 17 and later the commands run their Java code from the embedded `java:` blocks of the ado-files. Stata 16 has no embedded Java, so there they call the same Java code from the plugin `aiworkflow.jar` (installed with the package) through `javacall`. This route was tested on Stata 19 by forcing it, but not on a Stata 16 installation. Feedback on whether the commands work on Stata 16, or what goes wrong there, is much appreciated through the [feedback page](https://szabobarnaki.github.io/how_to_use_an_ai/feedback.html) of my website.

On Windows, Stata keeps `aiworkflow.jar` locked once a command has used it, so updating or uninstalling the package can fail with error 608. Type `discard` first, or restart Stata.

## One-time setup

**GitHub token** (for `ghpull` and `ghlog`):

1. On GitHub: Settings > Developer settings > Personal access tokens > Fine-grained tokens > Generate new token.
2. Under *Repository access*, choose *Only select repositories* and pick the repositories you will use.
3. Under *Permissions > Contents*, choose *Read and write*, and set an expiry date.
4. Save the token as one line in a text file named `.ghlog_token` in your home folder (on Windows `C:\Users\<you>\.ghlog_token`), or set the environment variable `GHLOG_TOKEN`.

Never put the token in a do-file, an ado-file or a repository. `ghpull` can read public repositories without a token.

**Phone notifications** (for `ntfy`): install the free ntfy app (Android or iOS) and subscribe to a hard-to-guess topic name. No account is needed. On the public server, anyone who knows the topic name can read its messages, so don't send confidential data.

## Quick start

**With ghrun and awtest (1.4.0).** Put the defaults in your `profile.do`:

```stata
global GHRUN_REPO "owner/repo"
global GHRUN_ROOT "C:/work"
```

The assistant pushes a job file `jobs/mycmd/next.do` to the repository, for example

```stata
local repo : environment GHRUN_REPO
ghpull ado/mycmd/, repo(`repo') match(mycmd*.ado mycmd*.sthlp test_mycmd.do)
adopath ++ "`c(pwd)'"
do test_mycmd.do
```

and each round you type the same line:

```stata
ghrun mycmd
```

The job runs in a fresh batch Stata (no taskbar icon on Windows), so nothing from your session leaks into it, and you
get one line back, e.g. `ghrun mycmd: rc 9 | 18/20 passed, failed: 3 7 | 41 s | logs/mycmd/mycmd_test_..._rc9.log`.
`ghrun` starts only when you type it; Break stops the job and everything it started.

The test do-file uses `awtest`:

```stata
program define t1
    sysuse auto, clear
    mycmd price weight
    assert r(N) == 74
end
awtest begin mycmd, topic(my_hard_to_guess_topic)   // log; ntfy if the run takes 10+ minutes
which mycmd
awtest run 1 t1
awtest run 2 rcof "mycmd, badoption" == 198
awtest end                                          // summary block, upload with ghlog, exit 9 if a test failed
```

**Without ghrun.** A runner do-file kept on your computer and rerun after each round of fixes:

```stata
* run_mycmd.do
ghpull ado/mycmd/, repo(owner/repo) dir("C:/work/mycmd") ///
    match(mycmd*.ado mycmd*.sthlp test_mycmd.do) reload cd
do test_mycmd.do
```

The end of `test_mycmd.do`:

```stata
local rc = _rc                 // return code of the tests (capture noisily { ... } above)
log close tlog
capture noisily ghlog using "test_mycmd.log", repo(owner/repo) path(logs/mycmd/) rc(`rc')
ntfy "test_mycmd finished", topic(my_hard_to_guess_topic)
alarm, sound(chimes)
```

Other examples:

```stata
ghlog using results.log, repo(owner/repo)                 // -> logs/results_<timestamp>.log
ghlog using results.log, repo(owner/repo) rc(0)           // -> logs/results_<timestamp>_ok.log
ghpull ado/mycmd/mycmd.ado, repo(owner/repo) branch(dev)  // a single file from a branch
ntfy "Bootstrap finished", topic(my_topic) tags(white_check_mark)
alarm 3, sound(tada)                                     // play 3 times
alarm, list                                              // available Windows sounds
```

See `help ghpull`, `help ghlog`, `help ghrun`, `help awtest`, `help ntfy` and `help alarm` for all options and stored results.

## Files

- `ghpull`, `ghlog`, `ghrun`, `awtest`, `ntfy`, `alarm`: `.ado` and `.sthlp` files for each command
- `ghrun_job.do`: installed with `ghrun`; it runs `next.do` inside the batch Stata
- `aiworkflow.sthlp`: overview help file
- `run_template.do`: runner template (ancillary; get it with `net get`)
- `aiworkflow.jar`: Java plugin used on Stata 16 only (built from the ado-files' `java:` blocks, Java 8 bytecode; the build file `aiworkflow-jar.txt` inside lists the source versions)
- `jar/AwProbe.java`: source of the jar's one extra class (diagnostics); all other classes come from the `java:` blocks
- `aiworkflow.pkg`, `stata.toc`: package files for `net install`
- `aiworkflow.pdf`: the help files as a PDF (version 1.2.0 text; to be updated)

## AI disclosure

These commands were developed using substantial work from Claude AI (Anthropic), with human supervision.

## Author

Barna Szabó-Söderberg, Karolinska Institutet. Questions and feedback: [feedback page](https://szabobarnaki.github.io/how_to_use_an_ai/feedback.html).
