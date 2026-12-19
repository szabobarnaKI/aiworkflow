*! version 1.0.1  19dec2026
*! ghrun: pull a job do-file from GitHub, run it in a separate batch Stata
*! and print a one-line result

program define ghrun, rclass
    version 16
    syntax name(name=job id="job name") [, REPO(string) ROOT(string) ///
        BRANCH(string) TOKENfile(string) STATA(string) TIMEout(real 0) ///
        LOGpath(string) noPULL noUPLOAD noHIDE ]

    * --- defaults: globals GHRUN_REPO and GHRUN_ROOT (e.g. set in profile.do)
    if `"`repo'"' == "" local repo `"$GHRUN_REPO"'
    if `"`root'"' == "" local root `"$GHRUN_ROOT"'
    if `"`root'"' == "" local root `"`c(pwd)'"'
    local root = subinstr(`"`root'"', "\", "/", .)
    if substr(`"`root'"', -1, 1) == "/" local root = substr(`"`root'"', 1, strlen(`"`root'"') - 1)
    if `"`logpath'"' == "" local logpath "logs/`job'/"
    if `timeout' < 0 {
        di as err "timeout() must be 0 (no limit) or a number of seconds"
        exit 198
    }
    if `"`repo'"' != "" & !regexm(`"`repo'"', "^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$") {
        di as err "repo() must have the form {it:owner/repository}"
        exit 198
    }
    if `"`repo'"' == "" & "`pull'" == "" {
        di as err "ghrun needs repo() or the global GHRUN_REPO (or nopull to run a local next.do)"
        exit 198
    }

    * --- the job folder: <root>/<job> ---------------------------------------
    mata: st_local("root", _grn_abs(st_local("root")))
    mata: st_local("ok", strofreal(direxists(st_local("root"))))
    if !`ok' {
        di as err `"root folder not found: `root'"'
        exit 601
    }
    local dir `"`root'/`job'"'
    mata: st_local("ok", strofreal(direxists(st_local("dir"))))
    if !`ok' quietly mkdir `"`dir'"'

    * --- pull jobs/<job>/ (next.do and any files next to it) -----------------
    if "`pull'" == "" {
        local gopt ""
        if `"`branch'"' != "" local gopt `"`gopt' branch(`branch')"'
        if `"`tokenfile'"' != "" local gopt `"`gopt' tokenfile(`tokenfile')"'
        capture noisily ghpull jobs/`job'/, repo(`repo') dir(`"`dir'"') `gopt'
        if _rc {
            local rc = _rc
            di as err "ghrun: could not pull jobs/`job'/ from `repo' (rc `rc')"
            exit `rc'
        }
    }
    capture confirm file `"`dir'/next.do"'
    if _rc {
        di as err `"ghrun: no next.do in `dir'"'
        exit 601
    }

    * --- the batch Stata ------------------------------------------------------
    if `"`stata'"' == "" mata: _grn_defexe()
    else local exe `"`stata'"'
    local flag = cond(c(os) == "Windows", "/e", "-b")
    * Windows: /i keeps the batch Stata out of the taskbar (as mutrun's hide;
    * confirmed on Stata 19); nohide shows it
    local hidden = (c(os) == "Windows" & "`hide'" == "")
    if `hidden' local flag "/e /i"
    capture confirm file `"`exe'"'
    if _rc {
        di as err `"Stata executable not found: `exe'"'
        di as err "give its full path in stata(), e.g. stata(C:/Program Files/Stata19/StataMP-64.exe)"
        exit 601
    }
    * the package's copy: the adopath without "." (from inside the job folder,
    * "." would find the folder's own, possibly older, copy)
    mata: st_local("apath", _grn_nodot(c("adopath")))
    capture findfile ghrun_job.do, path(`"`apath'"')
    if _rc {
        di as err "ghrun_job.do not found on the adopath; reinstall the aiworkflow package"
        exit 601
    }
    local jobdo `"`r(fn)'"'
    foreach f in ghrun_done.txt ghrun_job.log ghrun_launcher.txt {
        capture erase `"`dir'/`f'"'
    }
    mata: st_local("same", strofreal(strlower(_grn_abs(st_local("jobdo"))) == strlower(_grn_abs(st_local("dir") + "/ghrun_job.do"))))
    if !`same' copy `"`jobdo'"' `"`dir'/ghrun_job.do"', replace

    _grn_java start `"`exe'"' `"`flag'"' `"`dir'"' `"`job'"' `"`repo'"'
    if "`grn_rc'" != "0" {
        di as err `"ghrun: the batch Stata could not be started: `grn_msg'"'
        exit `grn_rc'
    }
    tempname t0 sec
    scalar `t0' = clock(c(current_date) + " " + c(current_time), "DMYhms")
    di as txt "ghrun `job': running " as res `"`dir'/next.do"' as txt " in a batch Stata (Break stops it)"

    * --- wait; Break or timeout() stop the batch Stata -------------------------
    local why ""
    local lost 0
    capture {
        while 1 {
            sleep 1000
            _grn_java poll
            if "`grn_alive'" == "0" continue, break
            * the Java side lost the process (should not happen): fall back on
            * the done-file of ghrun_job.do
            if "`grn_alive'" != "1" {
                local lost 1
                capture confirm file `"`dir'/ghrun_done.txt"'
                if !_rc {
                    sleep 2000
                    continue, break
                }
            }
            scalar `sec' = (clock(c(current_date) + " " + c(current_time), "DMYhms") - `t0') / 1000
            if `timeout' > 0 & `sec' > `timeout' {
                local why "timeout"
                continue, break
            }
        }
    }
    if _rc == 1 local why "break"
    else if _rc {
        local rc = _rc
        _grn_java kill
        exit `rc'
    }
    if "`why'" != "" _grn_java kill
    scalar `sec' = round((clock(c(current_date) + " " + c(current_time), "DMYhms") - `t0') / 1000)

    * --- result: ghrun_done.txt (written by ghrun_job.do) ----------------------
    local jrc ""
    local result ""
    local log ""
    capture confirm file `"`dir'/ghrun_done.txt"'
    if !_rc & "`why'" == "" {
        tempname fh
        file open `fh' using `"`dir'/ghrun_done.txt"', read text
        file read `fh' line
        while r(eof) == 0 {
            if substr(`"`macval(line)'"', 1, 3) == "rc=" local jrc = substr(`"`macval(line)'"', 4, .)
            if substr(`"`macval(line)'"', 1, 7) == "result=" local result = substr(`"`macval(line)'"', 8, .)
            if substr(`"`macval(line)'"', 1, 4) == "log=" local log = substr(`"`macval(line)'"', 5, .)
            file read `fh' line
        }
        file close `fh'
    }
    if "`why'" != "" local status "`why'"
    else if "`jrc'" == "" local status "noresult"
    else local status = cond("`jrc'" == "0", "ok", "failed")
    local nrc = cond("`jrc'" == "", 1, real("`jrc'"))

    * --- no log uploaded by the job: upload the batch log ----------------------
    local blog ""
    capture confirm file `"`dir'/ghrun_job.log"'
    if !_rc local blog `"`dir'/ghrun_job.log"'
    if `"`log'"' == "" & "`upload'" == "" & `"`repo'"' != "" & `"`blog'"' != "" {
        copy `"`blog'"' `"`dir'/`job'_ghrun.log"', replace
        local gopt ""
        if `"`branch'"' != "" local gopt `"`gopt' branch(`branch')"'
        if `"`tokenfile'"' != "" local gopt `"`gopt' tokenfile(`tokenfile')"'
        capture noisily ghlog using `"`dir'/`job'_ghrun.log"', repo(`repo') path(`logpath') rc(`nrc') `gopt'
        if !_rc local log `"`r(path)'"'
    }

    * --- the one-line result ----------------------------------------------------
    local s = `sec'
    local dur = cond(`s' < 120, "`s' s", string(floor(`s'/60)) + " min " + string(mod(`s', 60)) + " s")
    if "`status'" == "ok" local head "ok"
    else if "`status'" == "failed" local head "rc `jrc'"
    else if "`status'" == "timeout" local head "stopped after timeout(`timeout')"
    else if "`status'" == "break" local head "stopped by Break"
    else {
        local head "no result (the batch Stata ended before next.do finished)"
        if `hidden' local head "`head'; if this repeats, try nohide (this Stata may not know /i)"
    }
    local line "ghrun `job': `head'"
    if `"`result'"' != "" local line `"`line' | `result'"'
    local line `"`line' | `dur'"'
    if `"`log'"' != "" local line `"`line' | `log'"'
    else if `"`blog'"' != "" local line `"`line' | batch log `blog'"'
    if "`status'" == "ok" di as res `"`line'"'
    else di as err `"`line'"'

    if `lost' di as txt "(ghrun: Java did not keep the process; the end was taken from ghrun_done.txt)"
    return local line    `"`line'"'
    return local log     `"`log'"'
    return local batchlog `"`blog'"'
    return local result  `"`result'"'
    return local status  "`status'"
    return local dir     `"`dir'"'
    return scalar seconds = `s'
    return scalar rc = `nrc'
    return scalar lost = `lost'
    return scalar hidden = `hidden'
end

* _grn_java <action> [exe flag dir job repo]: GhRun in Java (start | poll |
* kill); results back as
* locals grn_rc, grn_msg, grn_alive in the caller
program define _grn_java
    args grn_action grn_exe grn_flag grn_dir grn_job grn_repo
    local grn_rc "677"
    local grn_msg ""
    local grn_alive ""
    local awv = c(stata_version)
    if "$AIWORKFLOW_SIMVERSION" != "" local awv = real("$AIWORKFLOW_SIMVERSION")
    if `awv' < 17 {
        capture findfile aiworkflow.jar
        if _rc {
            di as err "ghrun: Stata 16 needs the Java plugin aiworkflow.jar on the adopath;"
            di as err "reinstall the package: net install aiworkflow, from(...) replace"
            exit 601
        }
        capture noisily javacall GhRun run16, jars(aiworkflow.jar)
        if _rc {
            local rc = _rc
            di as err "ghrun: the Java plugin aiworkflow.jar could not be run (rc `rc')"
            exit `rc'
        }
    }
    else {
        java: GhRun.run();
    }
    c_local grn_rc    `"`grn_rc'"'
    c_local grn_msg   `"`grn_msg'"'
    c_local grn_alive `"`grn_alive'"'
end

mata:
// absolute path with / (relative paths against the working directory);
// "/./" and "//" become "/" except in the first 2 characters (UNC head)
string scalar _grn_abs(string scalar p)
{
    string scalar h

    p = subinstr(p, char(92), "/", .)
    if (!pathisabs(p)) p = subinstr(c("pwd"), char(92), "/", .) + "/" + p
    h = substr(p, 1, 2)
    p = substr(p, 3, .)
    while (strpos(p, "/./") | strpos(p, "//")) {
        p = subinstr(p, "/./", "/", .)
        p = subinstr(p, "//", "/", .)
    }
    return(h + p)
}

// the adopath without its "." entries
string scalar _grn_nodot(string scalar ap)
{
    string rowvector t
    string scalar r
    real scalar i

    t = tokens(ap, ";")
    r = ""
    for (i = 1; i <= length(t); i++) {
        if (t[i] == ";" | strtrim(t[i]) == ".") continue
        r = r + (r == "" ? "" : ";") + t[i]
    }
    return(r)
}

// default Stata executable: the running flavour in c(sysdir_stata)
void _grn_defexe()
{
    string scalar sd, ed, exe, os

    sd = subinstr(c("sysdir_stata"), char(92), "/", .)
    if (substr(sd, -1, 1) != "/") sd = sd + "/"
    os = c("os")
    if (c("MP")) ed = "MP"
    else if (c("SE")) ed = "SE"
    else ed = (c("stata_version") >= 17 ? "BE" : "IC")
    if (os == "Windows") {
        exe = sd + "Stata" + ed + (c("bit") == 64 ? "-64" : "") + ".exe"
    }
    else if (os == "MacOSX") {
        exe = sd + "Stata" + ed + ".app/Contents/MacOS/stata" + (ed == "IC" ? "" : "-" + strlower(ed))
    }
    else {
        exe = sd + "stata" + (ed == "IC" | ed == "BE" ? "" : "-" + strlower(ed))
    }
    st_local("exe", exe)
}
end

* embedded java: blocks need Stata 17; Stata 16 stops reading here and uses the
* same class from aiworkflow.jar (javacall, see _grn_java above)
if c(stata_version) < 17 exit

java:

import com.stata.sfi.Macro;
import com.stata.sfi.SFIToolkit;

import java.io.File;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.concurrent.TimeUnit;

public class GhRun {

    // the batch Stata of the current ghrun call (kept between calls)
    static Process proc = null;

    static String loc(String name) {
        String s = Macro.getLocal(name);
        return s == null ? "" : s.trim();
    }

    // called from Stata with  java: GhRun.run();  action in local grn_action:
    //   start: launch  <grn_exe> <grn_flag> do <grn_dir>/ghrun_job.do  in grn_dir
    //   poll:  grn_alive = 1 while it runs, 0 when it has ended
    //   kill:  stop it and the processes it started (wait up to 10 s)
    // grn_rc = 0 or an error code, grn_msg = error text
    public static void run() {
        String rc = "0";
        String msg = "";
        try {
            String a = loc("grn_action");
            if (a.equals("start")) {
                if (proc != null && proc.isAlive()) {
                    rc = "110";
                    msg = "the batch Stata of an earlier ghrun call is still running";
                }
                else {
                    File d = new File(loc("grn_dir"));
                    List<String> cmd = new ArrayList<String>();
                    cmd.add(new File(loc("grn_exe")).getAbsolutePath());
                    for (String sw : loc("grn_flag").split("\\s+")) {
                        if (!sw.isEmpty()) cmd.add(sw);
                    }
                    cmd.add("do");
                    cmd.add(new File(d, "ghrun_job.do").getAbsolutePath());
                    ProcessBuilder pb = new ProcessBuilder(cmd);
                    pb.directory(d);
                    Map<String, String> env = pb.environment();
                    env.put("GHRUN_ACTIVE", "1");
                    env.put("GHRUN_JOB", loc("grn_job"));
                    env.put("GHRUN_DIR", d.getAbsolutePath());
                    env.put("GHRUN_REPO", loc("grn_repo"));
                    pb.redirectErrorStream(true);
                    pb.redirectOutput(new File(d, "ghrun_launcher.txt"));
                    proc = pb.start();
                }
            }
            else if (a.equals("poll")) {
                // "?" = no process known to this class (statics lost)
                Macro.setLocal("grn_alive", proc == null ? "?" : (proc.isAlive() ? "1" : "0"));
            }
            else if (a.equals("kill")) {
                if (proc != null && proc.isAlive()) {
                    // first whatever the batch Stata started (e.g. mutrun's
                    // batch Statas): Process.toHandle().descendants() is Java 9+,
                    // called through reflection so the class loads on Java 8
                    try {
                        Class<?> ph = Class.forName("java.lang.ProcessHandle");
                        Object h = Process.class.getMethod("toHandle").invoke(proc);
                        java.util.stream.Stream<?> st =
                            (java.util.stream.Stream<?>) ph.getMethod("descendants").invoke(h);
                        java.lang.reflect.Method k = ph.getMethod("destroyForcibly");
                        for (Object d : st.toArray()) k.invoke(d);
                    }
                    catch (Throwable t) {
                        // Java 8: only the batch Stata itself is stopped
                    }
                    proc.destroyForcibly();
                    proc.waitFor(10, TimeUnit.SECONDS);
                }
                Macro.setLocal("grn_alive", (proc != null && proc.isAlive()) ? "1" : "0");
            }
            else {
                rc = "198";
                msg = "unknown action " + a;
            }
        }
        catch (Throwable t) {
            rc = "677";
            msg = t.toString();
        }
        Macro.setLocal("grn_rc", rc);
        Macro.setLocal("grn_msg", msg);
    }
}
end
