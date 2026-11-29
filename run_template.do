* run_<cmd>.do -- fixed local runner: keep this file on your computer, rerun it
* after each debugging round. It pulls the newest files from GitHub, makes Stata
* use them, and runs the test wrapper (which logs and uploads with ghlog).
* Edit the four lines below once per command.

local repo "owner/repo"                                  // GitHub repository
local cmd  "mycmd"                                       // command / repo folder
local dev  "C:/work/`cmd'"                               // local working folder
local test "test_`cmd'.do"                               // test wrapper in ado/`cmd'/

ghpull ado/`cmd'/, repo(`repo') dir("`dev'") ///
    match(`cmd'*.ado `cmd'*.sthlp `test') reload cd
do "`test'"
