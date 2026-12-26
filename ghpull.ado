*! version 1.1.1  26dec2026
*! ghpull: download updated files from a (private) GitHub repository,
*!         overwrite the local copies, optionally reload ados and run a do-file
*! Uses Stata's built-in Java (no PowerShell, Python or git needed);
*! companion of ghlog (same token: GHLOG_TOKEN or ~/.ghlog_token)

program define ghpull, rclass
    version 16
    syntax anything(name=specs id="repository path") , REPO(string) ///
        [ DIR(string) BRANCH(string) MATCH(string) RECursive FORCE ///
          RELOAD noMATAclear DO(string) CD TOKENfile(string) ]

    di as txt "ghpull version 1.1.1"

    * --- checks ---------------------------------------------------------
    if !regexm(`"`repo'"', "^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$") {
        di as err "repo() must have the form {it:owner/repository}"
        exit 198
    }
    if `"`dir'"' == "" local dir `"`c(pwd)'"'

    * repository paths, separated by | for Java
    local ghp_specs ""
    foreach s of local specs {
        local ghp_specs `"`ghp_specs'|`s'"'
    }

    * --- hand everything to Java through locals --------------------------
    local ghp_pwd     `"`c(pwd)'"'
    local ghp_dir     `"`dir'"'
    local ghp_repo    `"`repo'"'
    local ghp_branch  `"`branch'"'
    local ghp_match   `"`match'"'
    local ghp_tokfile `"`tokenfile'"'
    local ghp_force   = ("`force'" != "")
    local ghp_recurs  = ("`recursive'" != "")
    local ghp_rc      "677"
    local ghp_absdir  ""
    local ghp_changed ""
    local ghp_all     ""
    local ghp_progs   ""
    local ghp_cmds    ""
    local ghp_nnew    "0"
    local ghp_nupd    "0"
    local ghp_nsame   "0"
    local ghp_mlib    "0"
    local ghp_self    "0"

    * Java: embedded java: block on Stata 17+; on Stata 16 the same class from
    * aiworkflow.jar via javacall ($AIWORKFLOW_SIMVERSION simulates a version)
    local awv = c(stata_version)
    if "$AIWORKFLOW_SIMVERSION" != "" local awv = real("$AIWORKFLOW_SIMVERSION")
    if `awv' < 17 {
        capture findfile aiworkflow.jar
        if _rc {
            di as err "ghpull: Stata 16 needs the Java plugin aiworkflow.jar on the adopath;"
            di as err "reinstall the package: net install aiworkflow, from(...) replace"
            exit 601
        }
        else {
            capture noisily javacall GhPull run16, jars(aiworkflow.jar)
            if _rc {
                local rc = _rc
                di as err "ghpull: the Java plugin aiworkflow.jar could not be run (rc `rc')"
                exit `rc'
            }
        }
    }
    else {
        java: GhPull.run();
    }
    if `ghp_rc' != 0 exit `ghp_rc'

    di as txt "ghpull: " as res `ghp_nnew' as txt " new, " ///
        as res `ghp_nupd' as txt " updated, " ///
        as res `ghp_nsame' as txt " unchanged in " as res `"`ghp_absdir'"'
    * a Java plugin (.jar) keeps its old classes until discard (awjar J07)
    local jarupd 0
    foreach f of local ghp_changed {
        if lower(substr(`"`f'"', -4, .)) == ".jar" local jarupd 1
    }
    if `jarupd' {
        di as txt "(note: a .jar file was updated; Java plugins called with {cmd:javacall}" ///
            " use the new version after {cmd:discard})"
    }
    if `ghp_self' {
        di as txt "(note: ghpull.ado itself was updated; it is used from the next" ///
            " call after {cmd:program drop ghpull})"
    }

    * --- reload: drop programs defined in the pulled ados, put dir first --
    if "`reload'" != "" {
        foreach p of local ghp_progs {
            capture program drop `p'
        }
        if "`mataclear'" != "nomataclear" mata: mata clear
        capture adopath - `"`ghp_absdir'"'
        quietly adopath ++ `"`ghp_absdir'"'
        if `ghp_mlib' quietly mata: mata mlib index
        local np : word count `ghp_progs'
        local mc ""
        if "`mataclear'" != "nomataclear" local mc ", cleared Mata"
        di as txt "reload: dropped " as res `np' as txt " program name(s)`mc'; " ///
            as res `"`ghp_absdir'"' as txt " is first in adopath"
        foreach c of local ghp_cmds {
            capture noisily which `c'
        }
    }

    * --- optionally run a (test) do-file ---------------------------------
    if "`cd'" != "" quietly cd `"`ghp_absdir'"'
    if `"`do'"' != "" {
        capture confirm file `"`do'"'
        if _rc {
            capture confirm file `"`ghp_absdir'/`do'"'
            if _rc {
                di as err `"do-file `do' not found (in `c(pwd)' or `ghp_absdir')"'
                exit 601
            }
            local do `"`ghp_absdir'/`do'"'
        }
        di as txt "{hline}"
        di as txt `"ghpull: running `do'"'
        di as txt "{hline}"
        do `"`do'"'
    }

    * posted last, so commands in the do-file cannot overwrite them
    return local dir      `"`ghp_absdir'"'
    return local files    `"`ghp_changed'"'
    return local allfiles `"`ghp_all'"'
    return local repo     `"`repo'"'
    return scalar n_new       = `ghp_nnew'
    return scalar n_updated   = `ghp_nupd'
    return scalar n_unchanged = `ghp_nsame'
end

* embedded java: blocks need Stata 17; Stata 16 stops reading here and uses the
* same class from aiworkflow.jar (javacall, see the program above)
if c(stata_version) < 17 exit

java:

import com.stata.sfi.Macro;
import com.stata.sfi.SFIToolkit;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.nio.file.StandardCopyOption;
import java.security.MessageDigest;
import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

public class GhPull {

    // state of one call (static fields: no nested classes under Stata's JShell)
    static int errRc;
    static boolean httpErr;
    static String token, apiBase, repo, ref;
    static Path root;
    static boolean force, recursive;
    static List<Pattern> globs;
    static int nNew, nUpd, nSame;
    static boolean anyMlib, self;
    static StringBuilder changed, all;
    static LinkedHashSet<String> progs, cmds;

    static final Pattern PROG = Pattern.compile(
        "^\\s*(?:(?:cap|capt|captu|captur|capture)\\s+)?"
        + "(?:pr|pro|prog|progr|progra|program)\\s+"
        + "(?:(?:de|def|defi|defin|define)\\s+)?"
        + "([A-Za-z_][A-Za-z0-9_]{0,31})\\b");

    static String loc(String name) {
        String s = Macro.getLocal(name);
        return s == null ? "" : s.trim();
    }

    // called from Stata with  java: GhPull.run();
    // the return code is passed back in local ghp_rc
    public static void run() {
        int rc;
        try { rc = pull(); }
        catch (Throwable t) {
            SFIToolkit.errorln("ghpull: " + t);
            rc = 677;
        }
        Macro.setLocal("ghp_rc", Integer.toString(rc));
    }

    static int pull() {
        errRc = 677; httpErr = false;
        nNew = 0; nUpd = 0; nSame = 0;
        anyMlib = false; self = false;
        changed = new StringBuilder(); all = new StringBuilder();
        progs = new LinkedHashSet<String>(); cmds = new LinkedHashSet<String>();
        try {
            System.setProperty("java.net.useSystemProxies", "true");
            Path pwd  = Paths.get(loc("ghp_pwd"));
            root      = pwd.resolve(loc("ghp_dir")).toAbsolutePath().normalize();
            repo      = loc("ghp_repo");
            String br = loc("ghp_branch");
            ref       = br.isEmpty() ? "" : "?ref=" + URLEncoder.encode(br, "UTF-8");
            force     = loc("ghp_force").equals("1");
            recursive = loc("ghp_recurs").equals("1");
            String tokf = loc("ghp_tokfile");

            globs = new ArrayList<Pattern>();
            for (String g : loc("ghp_match").split("\\s+"))
                if (!g.isEmpty()) globs.add(globToRegex(g));

            // ---- token: env var GHLOG_TOKEN, else token file (as ghlog) ----
            token = System.getenv("GHLOG_TOKEN");
            String where = "GHLOG_TOKEN";
            if (token == null || token.trim().isEmpty()) {
                Path tp = tokf.isEmpty()
                    ? Paths.get(System.getProperty("user.home"), ".ghlog_token")
                    : pwd.resolve(tokf).normalize();
                if (Files.exists(tp)) {
                    token = new String(Files.readAllBytes(tp), StandardCharsets.UTF_8)
                        .replace("\uFEFF", "").trim();
                    where = "the token file " + tp;
                } else if (!tokf.isEmpty()) {
                    SFIToolkit.errorln("token file not found: " + tp);
                    return 601;
                } else {
                    token = "";
                    SFIToolkit.displayln("(no GitHub token found; trying without one,"
                        + " which only works for public repositories)");
                }
            } else token = token.trim();
            if (!token.isEmpty() && !tokenOk(token, where)) return 198;

            apiBase = System.getenv("GHPULL_API");
            if (apiBase == null || apiBase.trim().isEmpty()) apiBase = "https://api.github.com";
            apiBase = apiBase.trim().replaceAll("/+$", "");

            Files.createDirectories(root);

            for (String spec : loc("ghp_specs").split("\\|")) {
                spec = spec.trim();
                if (spec.isEmpty()) continue;
                pullSpec(spec);
            }

            Macro.setLocal("ghp_absdir", root.toString());
            Macro.setLocal("ghp_changed", changed.toString().trim());
            Macro.setLocal("ghp_all", all.toString().trim());
            Macro.setLocal("ghp_progs", String.join(" ", progs));
            Macro.setLocal("ghp_cmds", String.join(" ", cmds));
            Macro.setLocal("ghp_nnew", Integer.toString(nNew));
            Macro.setLocal("ghp_nupd", Integer.toString(nUpd));
            Macro.setLocal("ghp_nsame", Integer.toString(nSame));
            Macro.setLocal("ghp_mlib", anyMlib ? "1" : "0");
            Macro.setLocal("ghp_self", self ? "1" : "0");
            return 0;
        }
        catch (Exception e) {
            String m = e.getMessage();
            SFIToolkit.errorln("ghpull: " + (m == null ? e.toString() : m));
            if (errRc == 677 && !httpErr)
                SFIToolkit.errorln("(check internet access to api.github.com and any proxy settings)");
            return errRc;
        }
    }

    // ---- one repository path: a file or a folder -----------------------
    static void pullSpec(String spec) throws Exception {
        String p = spec.replace('\\', '/').trim();
        while (p.startsWith("/")) p = p.substring(1);
        while (p.endsWith("/")) p = p.substring(0, p.length() - 1);
        if (p.equals(".")) p = "";
        String body = getText(p);
        String t = body.trim();
        if (t.startsWith("[")) {
            pullDir(p, t, root);
        } else {
            String type = firstString(t, "type");
            if (!"file".equals(type))
                fail(198, "'" + p + "' is a " + type + ", not a file or folder");
            String name = firstString(t, "name");
            pullFile(p, firstString(t, "sha"), root.resolve(name), true);
        }
    }

    static void pullDir(String repoDir, String json, Path local) throws Exception {
        for (String obj : objects(json)) {
            String type = firstString(obj, "type");
            String path = firstString(obj, "path");
            String name = firstString(obj, "name");
            String sha  = firstString(obj, "sha");
            if (type == null || path == null || name == null) continue;
            if (type.equals("file")) {
                if (matches(name)) pullFile(path, sha, local.resolve(name), false);
            } else if (type.equals("dir")) {
                if (recursive) pullDir(path, getText(path).trim(), local.resolve(name));
                else SFIToolkit.displayln("  (skipped folder " + path
                    + "/; specify recursive to include it)");
            }
        }
    }

    static void pullFile(String repoPath, String sha, Path target, boolean explicit)
            throws Exception {
        try {
            target = target.toAbsolutePath().normalize();
        } catch (Exception e) {
            fail(603, "cannot use local file name for " + repoPath + " (" + e.getMessage() + ")");
        }
        if (!target.startsWith(root))
            fail(198, "refusing to write outside dir(): " + target);
        String rel = root.relativize(target).toString();
        String status;
        if (!force && sha != null && Files.isRegularFile(target)
                && sha.equals(blobSha(Files.readAllBytes(target)))) {
            status = "unchanged";
            nSame++;
        } else {
            boolean existed = Files.exists(target);
            if (Files.isDirectory(target))
                fail(603, "cannot overwrite " + target + ": it is a folder");
            byte[] data = getRaw(repoPath);
            if (sha != null && !sha.equals(blobSha(data)))
                fail(677, "download of " + repoPath + " is incomplete (checksum mismatch); try again");
            Path tmp = target.resolveSibling(target.getFileName() + ".ghpull.tmp");
            try {
                Files.createDirectories(target.getParent());
                Files.write(tmp, data);
            } catch (Exception e) {
                fail(603, "cannot write " + tmp + " (" + e + ")");
            }
            try {
                Files.move(tmp, target, StandardCopyOption.REPLACE_EXISTING,
                    StandardCopyOption.ATOMIC_MOVE);
            } catch (Exception e1) {
                try {
                    Files.move(tmp, target, StandardCopyOption.REPLACE_EXISTING);
                } catch (Exception e2) {
                    try { Files.deleteIfExists(tmp); } catch (Exception e3) { }
                    fail(603, "cannot overwrite " + target + " (" + e2 + ")");
                }
            }
            status = existed ? "updated" : "new";
            if (existed) nUpd++; else nNew++;
            changed.append(" \"").append(target.toString()).append("\"");
            SFIToolkit.displayln(String.format("  %-8s %s", status, rel));
        }
        all.append(" \"").append(target.toString()).append("\"");

        String lname = target.getFileName().toString().toLowerCase();
        if (lname.endsWith(".mlib") && !status.equals("unchanged")) anyMlib = true;
        if (lname.endsWith(".ado")) {
            String cmd = target.getFileName().toString();
            cmd = cmd.substring(0, cmd.length() - 4);
            if (cmd.equals("ghpull")) {
                if (!status.equals("unchanged")) self = true;
            } else {
                cmds.add(cmd);
                addPrograms(target);
            }
        }
    }

    // program names defined in an ado (for reload): program [define] name
    static void addPrograms(Path ado) throws Exception {
        String text = new String(Files.readAllBytes(ado), StandardCharsets.UTF_8);
        for (String line : text.split("\\r?\\n|\\r")) {
            Matcher m = PROG.matcher(line);
            if (!m.find()) continue;
            String n = m.group(1);
            String nl = n.toLowerCase();
            if (nl.equals("drop") || nl.equals("dir") || nl.equals("list")
                || nl.equals("describe") || nl.equals("define") || nl.equals("ghpull"))
                continue;
            progs.add(n);
        }
    }

    // ---- HTTP ------------------------------------------------------------
    static String api(String p) throws Exception {
        return apiBase + "/repos/" + repo + "/contents/" + encodePath(p) + ref;
    }

    static String getText(String p) throws Exception {
        HttpURLConnection c = open(api(p), "application/vnd.github+json");
        int code = c.getResponseCode();
        if (code != 200) httpFail(code, readAll(c.getErrorStream()), p);
        return new String(readAll(c.getInputStream()), StandardCharsets.UTF_8);
    }

    static byte[] getRaw(String p) throws Exception {
        HttpURLConnection c = open(api(p), "application/vnd.github.raw+json");
        int code = c.getResponseCode();
        if (code != 200) httpFail(code, readAll(c.getErrorStream()), p);
        return readAll(c.getInputStream());
    }

    // 1 if the token can be sent: Java's own message for a malformed header would show the token
    static boolean tokenOk(String t, String where) {
        if (t.matches("[!-~]+")) return true;
        SFIToolkit.errorln("ghpull: " + where + " must hold the token only: one line, without blanks.");
        return false;
    }

    static HttpURLConnection open(String url, String accept) throws Exception {
        HttpURLConnection c = (HttpURLConnection) java.net.URI.create(url).toURL().openConnection();
        c.setRequestMethod("GET");
        c.setConnectTimeout(20000);
        c.setReadTimeout(120000);
        if (!token.isEmpty()) c.setRequestProperty("Authorization", "Bearer " + token);
        c.setRequestProperty("Accept", accept);
        c.setRequestProperty("X-GitHub-Api-Version", "2022-11-28");
        c.setRequestProperty("User-Agent", "stata-ghpull");
        return c;
    }

    static void httpFail(int code, byte[] body, String p) throws Exception {
        String m = firstString(new String(body, StandardCharsets.UTF_8), "message");
        String hint = "";
        switch (code) {
            case 401: hint = " Token rejected: expired, mistyped or revoked."; break;
            case 403: hint = " Token lacks permission (needs Contents: read on this repo) or rate limit hit."; break;
            case 404: hint = token.isEmpty()
                ? " A private repository needs a token (GHLOG_TOKEN or ~/.ghlog_token)."
                : " Repo, branch or path not found, or the token cannot see the repo."; break;
        }
        errRc = 677; httpErr = true;
        throw new Exception("GitHub returned HTTP " + code + " for '" + p + "'"
            + (m == null ? "" : ": " + m) + "." + hint);
    }

    static void fail(int rc, String msg) throws Exception {
        errRc = rc;
        throw new Exception(msg);
    }

    static byte[] readAll(InputStream in) throws Exception {
        if (in == null) return new byte[0];
        try (InputStream is = in) {
            ByteArrayOutputStream b = new ByteArrayOutputStream();
            byte[] buf = new byte[8192];
            int n;
            while ((n = is.read(buf)) > 0) b.write(buf, 0, n);
            return b.toByteArray();
        }
    }

    // ---- helpers ---------------------------------------------------------
    // git blob id: sha1("blob <len>\0" + bytes), as in GitHub's "sha"
    static String blobSha(byte[] data) throws Exception {
        MessageDigest md = MessageDigest.getInstance("SHA-1");
        md.update(("blob " + data.length + "\0").getBytes(StandardCharsets.US_ASCII));
        md.update(data);
        StringBuilder sb = new StringBuilder();
        for (byte b : md.digest()) sb.append(String.format("%02x", b));
        return sb.toString();
    }

    // top-level {...} objects of a JSON array
    static List<String> objects(String json) {
        List<String> out = new ArrayList<String>();
        int depth = 0, start = -1;
        boolean inStr = false, esc = false;
        for (int i = 0; i < json.length(); i++) {
            char ch = json.charAt(i);
            if (inStr) {
                if (esc) esc = false;
                else if (ch == '\\') esc = true;
                else if (ch == '"') inStr = false;
                continue;
            }
            if (ch == '"') inStr = true;
            else if (ch == '{') { if (depth == 0) start = i; depth++; }
            else if (ch == '}') { depth--; if (depth == 0 && start >= 0) out.add(json.substring(start, i + 1)); }
        }
        return out;
    }

    static boolean matches(String name) {
        if (globs.isEmpty()) return true;
        for (Pattern g : globs) if (g.matcher(name).matches()) return true;
        return false;
    }

    static Pattern globToRegex(String g) {
        StringBuilder sb = new StringBuilder();
        for (char ch : g.toCharArray()) {
            if (ch == '*') sb.append(".*");
            else if (ch == '?') sb.append('.');
            else sb.append(Pattern.quote(String.valueOf(ch)));
        }
        return Pattern.compile(sb.toString(), Pattern.CASE_INSENSITIVE);
    }

    static String firstString(String json, String key) {
        if (json == null) return null;
        Matcher m = Pattern.compile("\"" + key + "\"\\s*:\\s*\"((?:[^\"\\\\]|\\\\.)*)\"").matcher(json);
        return m.find() ? unescape(m.group(1)) : null;
    }

    static String unescape(String s) {
        if (s.indexOf('\\') < 0) return s;
        StringBuilder sb = new StringBuilder();
        for (int i = 0; i < s.length(); i++) {
            char ch = s.charAt(i);
            if (ch != '\\' || i + 1 >= s.length()) { sb.append(ch); continue; }
            char n = s.charAt(++i);
            switch (n) {
                case 'n': sb.append('\n'); break;
                case 't': sb.append('\t'); break;
                case 'r': sb.append('\r'); break;
                case 'b': sb.append('\b'); break;
                case 'f': sb.append('\f'); break;
                case 'u':
                    if (i + 4 < s.length()) {
                        sb.append((char) Integer.parseInt(s.substring(i + 1, i + 5), 16));
                        i += 4;
                    }
                    break;
                default: sb.append(n);
            }
        }
        return sb.toString();
    }

    static String encodePath(String p) throws Exception {
        StringBuilder sb = new StringBuilder();
        for (String seg : p.split("/")) {
            if (seg.isEmpty()) continue;
            if (sb.length() > 0) sb.append('/');
            sb.append(URLEncoder.encode(seg, "UTF-8").replace("+", "%20"));
        }
        return sb.toString();
    }
}

end
