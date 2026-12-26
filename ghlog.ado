*! version 1.2.1  26dec2026
*! ghlog: upload a file (e.g. a Stata log) to a GitHub repository
*! Uses Stata's built-in Java (no PowerShell, Python or git needed)

program define ghlog, rclass
    version 16
    syntax using/ , REPO(string) [ PATH(string) BRANCH(string) ///
        MESSAGE(string) TOKENfile(string) REPLACE RC(string) ]

    * --- checks ---------------------------------------------------------
    confirm file `"`using'"'
    if !regexm(`"`repo'"', "^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$") {
        di as err "repo() must have the form {it:owner/repository}"
        exit 198
    }

    * --- rc(): run status in the file name (_ok or _rc#) ------------------
    * The name is built here and handed to Java as an exact path, so the Java
    * code (and aiworkflow.jar for Stata 16) is the same as in 1.1.0.
    local status ""
    if `"`rc'"' != "" {
        capture confirm integer number `rc'
        if _rc {
            di as err "rc() must be a nonnegative integer (the return code of the run)"
            exit 198
        }
        if `rc' < 0 {
            di as err "rc() must be a nonnegative integer (the return code of the run)"
            exit 198
        }
        local status = cond(`rc' == 0, "ok", "rc" + string(`rc'))
        local p = subinstr(`"`path'"', "\", "/", .)
        if `"`p'"' == "" | substr(`"`p'"', -1, 1) == "/" {
            local fn = subinstr(`"`using'"', "\", "/", .)
            mata: st_local("fn", pathbasename(st_local("fn")))
            mata: st_local("ext", pathsuffix(st_local("fn")))
            local base = substr(`"`fn'"', 1, strlen(`"`fn'"') - strlen(`"`ext'"'))
            if "`replace'" == "" {
                local d = string(date(c(current_date), "DMY"), "%tdCCYYNNDD")
                local t = subinstr(c(current_time), ":", "", .)
                local base `"`base'_`d'_`t'"'
                if `"`p'"' == "" local p "logs/"
            }
            local path `"`p'`base'_`status'`ext'"'
        }
        else di as txt "(ghlog: path() names the file itself, so rc() is not added to it)"
    }

    * --- hand everything to Java through locals --------------------------
    * (Java resolves relative paths against Stata's working directory)
    local ghl_pwd     `"`c(pwd)'"'
    local ghl_file    `"`using'"'
    local ghl_repo    `"`repo'"'
    local ghl_path    `"`path'"'
    local ghl_branch  `"`branch'"'
    local ghl_message `"`message'"'
    local ghl_tokfile `"`tokenfile'"'
    local ghl_replace = ("`replace'" != "")
    local ghl_url     ""
    local ghl_repopath ""
    local ghl_rc       "677"

    * Java: embedded java: block on Stata 17+; on Stata 16 the same class from
    * aiworkflow.jar via javacall ($AIWORKFLOW_SIMVERSION simulates a version)
    local awv = c(stata_version)
    if "$AIWORKFLOW_SIMVERSION" != "" local awv = real("$AIWORKFLOW_SIMVERSION")
    if `awv' < 17 {
        capture findfile aiworkflow.jar
        if _rc {
            di as err "ghlog: Stata 16 needs the Java plugin aiworkflow.jar on the adopath;"
            di as err "reinstall the package: net install aiworkflow, from(...) replace"
            exit 601
        }
        else {
            capture noisily javacall GhLog run16, jars(aiworkflow.jar)
            if _rc {
                local rc = _rc
                di as err "ghlog: the Java plugin aiworkflow.jar could not be run (rc `rc')"
                exit `rc'
            }
        }
    }
    else {
        java: GhLog.run();
    }
    if `ghl_rc' != 0 exit `ghl_rc'

    di as txt "Uploaded to " as res `"`repo'"' as txt ": " ///
        as res `"`ghl_repopath'"'
    if `"`ghl_url'"' != "" di as txt `"{browse "`ghl_url'":`ghl_url'}"'

    return local url      `"`ghl_url'"'
    return local path     `"`ghl_repopath'"'
    return local repo     `"`repo'"'
    return local status   `"`status'"'
end

* embedded java: blocks need Stata 17; Stata 16 stops reading here and uses the
* same class from aiworkflow.jar (javacall, see the program above)
if c(stata_version) < 17 exit

java:

import com.stata.sfi.Macro;
import com.stata.sfi.SFIToolkit;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.Base64;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

public class GhLog {

    static String loc(String name) {
        String s = Macro.getLocal(name);
        return s == null ? "" : s.trim();
    }

    // called from Stata with  java: GhLog.run();
    // the return code is passed back in local ghl_rc
    public static void run() {
        int rc;
        try { rc = upload(); }
        catch (Throwable t) {
            SFIToolkit.errorln("ghlog: " + t);
            rc = 677;
        }
        Macro.setLocal("ghl_rc", Integer.toString(rc));
    }

    static int upload() {
        try {
            System.setProperty("java.net.useSystemProxies", "true");

            Path pwd     = Paths.get(loc("ghl_pwd"));
            Path file    = pwd.resolve(loc("ghl_file")).normalize();
            String repo  = loc("ghl_repo");
            String path  = loc("ghl_path").replace('\\', '/');
            String branch = loc("ghl_branch");
            String msg   = loc("ghl_message");
            String tokf  = loc("ghl_tokfile");
            boolean replace = loc("ghl_replace").equals("1");

            // ---- token: env var GHLOG_TOKEN, else token file ----------
            String token = System.getenv("GHLOG_TOKEN");
            String where = "GHLOG_TOKEN";
            if (token == null || token.trim().isEmpty()) {
                Path tp = tokf.isEmpty()
                    ? Paths.get(System.getProperty("user.home"), ".ghlog_token")
                    : pwd.resolve(tokf).normalize();
                if (!Files.exists(tp)) {
                    SFIToolkit.errorln("GitHub token not found. Put it in " + tp
                        + " or set environment variable GHLOG_TOKEN.");
                    return 601;
                }
                token = new String(Files.readAllBytes(tp), StandardCharsets.UTF_8)
                    .replace("\uFEFF", "").trim();
                where = "the token file " + tp;
            } else token = token.trim();
            if (token.isEmpty()) {
                SFIToolkit.errorln("GitHub token is empty.");
                return 198;
            }
            if (!tokenOk(token, where)) return 198;

            // ---- repository path: default logs/<name>_<timestamp>.<ext> --
            String fname = file.getFileName().toString();
            if (replace && path.isEmpty()) {
                // replace without path(): keep the file's own name at the repo root
                path = fname;
            } else if (replace && path.endsWith("/")) {
                // replace into a folder: keep the file's own name in that folder
                path = path + fname;
            } else if (path.isEmpty() || path.endsWith("/")) {
                String stamp = LocalDateTime.now()
                    .format(DateTimeFormatter.ofPattern("yyyyMMdd_HHmmss"));
                int dot = fname.lastIndexOf('.');
                String base = dot > 0 ? fname.substring(0, dot) : fname;
                String ext  = dot > 0 ? fname.substring(dot) : "";
                String dir  = path.isEmpty() ? "logs/" : path;
                path = dir + base + "_" + stamp + ext;
            }
            while (path.startsWith("/")) path = path.substring(1);
            if (msg.isEmpty()) msg = "ghlog: " + path;

            String apiBase = System.getenv("GHLOG_API");
            if (apiBase == null || apiBase.trim().isEmpty()) apiBase = "https://api.github.com";
            apiBase = apiBase.trim().replaceAll("/+$", "");
            String api = apiBase + "/repos/" + repo + "/contents/" + encodePath(path);

            // ---- existing file's sha (needed to overwrite) ---------------
            String sha = null;
            if (replace) {
                String getUrl = api + (branch.isEmpty() ? ""
                    : "?ref=" + URLEncoder.encode(branch, "UTF-8"));
                HttpURLConnection g = open(getUrl, "GET", token);
                int gc = g.getResponseCode();
                if (gc == 200) {
                    sha = firstString(readAll(g.getInputStream()), "sha");
                } else if (gc != 404) {
                    return fail(gc, readAll(g.getErrorStream()));
                }
            }

            // ---- PUT the file -------------------------------------------
            byte[] data = Files.readAllBytes(file);
            StringBuilder json = new StringBuilder();
            json.append("{\"message\":\"").append(esc(msg)).append("\"");
            json.append(",\"content\":\"")
                .append(Base64.getEncoder().encodeToString(data)).append("\"");
            if (!branch.isEmpty()) json.append(",\"branch\":\"").append(esc(branch)).append("\"");
            if (sha != null) json.append(",\"sha\":\"").append(sha).append("\"");
            json.append("}");

            HttpURLConnection c = open(api, "PUT", token);
            c.setDoOutput(true);
            c.setRequestProperty("Content-Type", "application/json");
            try (OutputStream os = c.getOutputStream()) {
                os.write(json.toString().getBytes(StandardCharsets.UTF_8));
            }
            int code = c.getResponseCode();
            if (code != 200 && code != 201) return fail(code, readAll(c.getErrorStream()));

            String body = readAll(c.getInputStream());
            String url = firstString(body, "html_url");
            Macro.setLocal("ghl_url", url == null ? "" : url);
            Macro.setLocal("ghl_repopath", path);
            return 0;
        }
        catch (java.nio.file.NoSuchFileException e) {
            SFIToolkit.errorln("file not found: " + e.getMessage());
            return 601;
        }
        catch (Exception e) {
            SFIToolkit.errorln("ghlog: " + e.getClass().getSimpleName() + ": " + e.getMessage());
            SFIToolkit.errorln("(check internet access to api.github.com and any proxy settings)");
            return 677;
        }
    }

    // 1 if the token can be sent: Java's own message for a malformed header would show the token
    static boolean tokenOk(String t, String where) {
        if (t.matches("[!-~]+")) return true;
        SFIToolkit.errorln("ghlog: " + where + " must hold the token only: one line, without blanks.");
        return false;
    }

    static HttpURLConnection open(String url, String method, String token) throws Exception {
        HttpURLConnection c = (HttpURLConnection) java.net.URI.create(url).toURL().openConnection();
        c.setRequestMethod(method);
        c.setConnectTimeout(20000);
        c.setReadTimeout(120000);
        c.setRequestProperty("Authorization", "Bearer " + token);
        c.setRequestProperty("Accept", "application/vnd.github+json");
        c.setRequestProperty("X-GitHub-Api-Version", "2022-11-28");
        c.setRequestProperty("User-Agent", "stata-ghlog");
        return c;
    }

    static int fail(int code, String body) {
        String m = firstString(body, "message");
        SFIToolkit.errorln("GitHub returned HTTP " + code + (m == null ? "" : ": " + m));
        switch (code) {
            case 401: SFIToolkit.errorln("Token rejected: expired, mistyped or revoked."); break;
            case 403: SFIToolkit.errorln("Token lacks permission (needs Contents: read and write on this repo)."); break;
            case 404: SFIToolkit.errorln("Repo, branch or path not found, or the token cannot see the repo."); break;
            case 409: SFIToolkit.errorln("Conflict: the file changed meanwhile, or the branch does not exist."); break;
            case 422: SFIToolkit.errorln("File already exists: use the replace option or a different path()."); break;
        }
        return 677;
    }

    static String readAll(InputStream in) throws Exception {
        if (in == null) return "";
        try (InputStream is = in) {
            ByteArrayOutputStream b = new ByteArrayOutputStream();
            byte[] buf = new byte[8192];
            int n;
            while ((n = is.read(buf)) > 0) b.write(buf, 0, n);
            return new String(b.toByteArray(), StandardCharsets.UTF_8);
        }
    }

    static String firstString(String json, String key) {
        if (json == null) return null;
        Matcher m = Pattern.compile("\"" + key + "\"\\s*:\\s*\"((?:[^\"\\\\]|\\\\.)*)\"").matcher(json);
        return m.find() ? m.group(1) : null;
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

    static String esc(String s) {
        StringBuilder sb = new StringBuilder();
        for (char ch : s.toCharArray()) {
            switch (ch) {
                case '"':  sb.append("\\\""); break;
                case '\\': sb.append("\\\\"); break;
                case '\n': sb.append("\\n");  break;
                case '\r': sb.append("\\r");  break;
                case '\t': sb.append("\\t");  break;
                default:
                    if (ch < 0x20) sb.append(String.format("\\u%04x", (int) ch));
                    else sb.append(ch);
            }
        }
        return sb.toString();
    }
}

end
