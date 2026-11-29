# aiworkflow

A Stata package that simplifies work with AI, by providing a simple way to share logs and test results without copy-pasting to the chat.

Code written by an AI assistant goes to a GitHub repository; `ghpull` brings it into Stata, a test do-file runs, `ghlog` uploads the log back to GitHub where the assistant can read it, and `ntfy` or `alarm` tells you when the run has finished.

| Command | Version | What it does |
|---|---|---|
| `ghpull` | 1.0.0 | download updated files from a (private) GitHub repository, reload the commands, optionally run a do-file |
| `ghlog`  | 1.0.1 | upload a log, or any other file, to a GitHub repository |
| `ntfy`   | 1.0.0 | send a push notification to your phone through [ntfy](https://ntfy.sh) |
| `alarm`  | 2.1.0 | play a sound on the computer, even when Windows system sounds are off |

All four use Stata's built-in Java, so you don't need git, curl, PowerShell or Python.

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

Requires Stata 16 or later (`alarm`: Stata 17 or later on Windows).

## One-time setup

**GitHub token** (for `ghpull` and `ghlog`):

1. On GitHub: Settings > Developer settings > Personal access tokens > Fine-grained tokens > Generate new token.
2. Under *Repository access*, choose *Only select repositories* and pick the repositories you will use.
3. Under *Permissions > Contents*, choose *Read and write*, and set an expiry date.
4. Save the token as one line in a text file named `.ghlog_token` in your home folder (on Windows `C:\Users\<you>\.ghlog_token`), or set the environment variable `GHLOG_TOKEN`.

Never put the token in a do-file, an ado-file or a repository. `ghpull` can read public repositories without a token.

**Phone notifications** (for `ntfy`): install the free ntfy app (Android or iOS) and subscribe to a hard-to-guess topic name. No account is needed. On the public server, anyone who knows the topic name can read its messages, so don't send confidential data.

## Quick start

A runner do-file kept on your computer and rerun after each round of fixes:

```stata
* run_mycmd.do
ghpull ado/mycmd/, repo(owner/repo) dir("C:/work/mycmd") ///
    match(mycmd*.ado mycmd*.sthlp test_mycmd.do) reload cd
do test_mycmd.do
```

The end of `test_mycmd.do`:

```stata
log close tlog
capture noisily ghlog using "test_mycmd.log", repo(owner/repo) path(logs/mycmd/)
ntfy "test_mycmd finished", topic(my_hard_to_guess_topic)
alarm, sound(chimes)
```

Other examples:

```stata
ghlog using results.log, repo(owner/repo)                 // -> logs/results_<timestamp>.log
ghpull ado/mycmd/mycmd.ado, repo(owner/repo) branch(dev)  // a single file from a branch
ntfy "Bootstrap finished", topic(my_topic) tags(white_check_mark)
alarm 3, sound(tada)                                     // play 3 times
alarm, list                                              // available Windows sounds
```

See `help ghpull`, `help ghlog`, `help ntfy` and `help alarm` for all options and stored results.

## Files

- `ghpull`, `ghlog`, `ntfy`, `alarm`: `.ado` and `.sthlp` files for each command
- `aiworkflow.sthlp`: overview help file
- `run_template.do`: runner template (ancillary; get it with `net get`)
- `aiworkflow.pkg`, `stata.toc`: package files for `net install`

## AI disclosure

These commands were developed using substantial work from Claude AI (Anthropic), with human supervision.

## Author

Barna Szabó-Söderberg, Karolinska Institutet, barna.szabo@ki.se
