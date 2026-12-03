// AwProbe: diagnostics class of aiworkflow.jar (javacall plugin for Stata 16).
// Every entry point has the javacall signature  public static int m(String[] args);
// results go back to the calling program in local macros (awp_*).
// Java 8 API only (the jar is compiled with --release 8).

import com.stata.sfi.Macro;
import com.stata.sfi.SFIToolkit;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Paths;

public class AwProbe {

    static String loc(String name) {
        String s = Macro.getLocal(name);
        return s == null ? "" : s;
    }

    // javacall AwProbe info, jars(aiworkflow.jar)
    //   awp_java awp_vendor awp_os  : JVM facts
    //   awp_token                   : 1 if GHLOG_TOKEN or ~/.ghlog_token exists (value not read)
    //   awp_build                   : build stamp of the jar (aiworkflow-jar.txt, line 1)
    //   awp_parts                   : "Class=source-version ..." lines of the build file
    //   awp_classes                 : classes of the jar that load in this class loader
    //   awp_jar                     : where the class was loaded from
    public static int info(String[] args) {
        try {
            Macro.setLocal("awp_java", System.getProperty("java.version", ""));
            Macro.setLocal("awp_vendor", System.getProperty("java.vendor", ""));
            Macro.setLocal("awp_os", System.getProperty("os.name", ""));

            String env = System.getenv("GHLOG_TOKEN");
            boolean tok = (env != null && !env.trim().isEmpty())
                || Files.exists(Paths.get(System.getProperty("user.home"), ".ghlog_token"));
            Macro.setLocal("awp_token", tok ? "1" : "0");

            String build = resource("/aiworkflow-jar.txt");
            String[] lines = build.split("\\r?\\n");
            Macro.setLocal("awp_build", lines.length > 0 ? lines[0].trim() : "");
            StringBuilder parts = new StringBuilder();
            for (int i = 1; i < lines.length; i++) {
                if (lines[i].trim().isEmpty()) continue;
                parts.append(parts.length() > 0 ? " | " : "").append(lines[i].trim());
            }
            Macro.setLocal("awp_parts", parts.toString());

            StringBuilder cls = new StringBuilder();
            for (String c : new String[] {"GhPull", "GhLog", "NtfySend", "AlarmPlayer"}) {
                String st;
                try { Class.forName(c, false, AwProbe.class.getClassLoader()); st = "ok"; }
                catch (Throwable t) { st = "MISSING"; }
                cls.append(cls.length() > 0 ? " " : "").append(c).append("=").append(st);
            }
            Macro.setLocal("awp_classes", cls.toString());

            String where = "";
            try {
                where = AwProbe.class.getProtectionDomain().getCodeSource().getLocation().toString();
            } catch (Throwable t) { where = "(unknown: " + t + ")"; }
            Macro.setLocal("awp_jar", where);
            return 0;
        } catch (Throwable t) {
            SFIToolkit.errorln("AwProbe.info: " + t);
            return 677;
        }
    }

    // javacall AwProbe echo: copies local awp_in to awp_out, its length in
    // characters (code points) to awp_len and in UTF-8 bytes to awp_bytes
    public static int echo(String[] args) {
        String s = loc("awp_in");
        Macro.setLocal("awp_out", s);
        Macro.setLocal("awp_len", Integer.toString(s.codePointCount(0, s.length())));
        Macro.setLocal("awp_bytes", Integer.toString(s.getBytes(StandardCharsets.UTF_8).length));
        return 0;
    }

    // javacall AwProbe fail, args(#): returns # (default 459) -> what rc does javacall give?
    public static int fail(String[] args) {
        int rc = 459;
        if (args != null && args.length > 0) {
            try { rc = Integer.parseInt(args[0].trim()); } catch (NumberFormatException e) { }
        }
        SFIToolkit.errorln("AwProbe.fail: deliberate failure, returning " + rc);
        return rc;
    }

    // javacall AwProbe throwit: throws -> what does javacall do with an uncaught exception?
    public static int throwit(String[] args) {
        throw new IllegalStateException("AwProbe.throwit: deliberate uncaught exception");
    }

    // javacall AwProbe args, args(...): how javacall splits args()
    //   awp_nargs, awp_arg1 ... awp_argN
    public static int args(String[] args) {
        int n = args == null ? 0 : args.length;
        Macro.setLocal("awp_nargs", Integer.toString(n));
        for (int i = 0; i < n; i++) Macro.setLocal("awp_arg" + (i + 1), args[i]);
        return 0;
    }

    // javacall AwProbe counter: static state between calls (same class loader?)
    static int counter = 0;
    public static int counter(String[] args) {
        counter++;
        Macro.setLocal("awp_counter", Integer.toString(counter));
        return 0;
    }

    static String resource(String name) throws Exception {
        InputStream in = AwProbe.class.getResourceAsStream(name);
        if (in == null) return "";
        try (InputStream is = in) {
            ByteArrayOutputStream b = new ByteArrayOutputStream();
            byte[] buf = new byte[4096];
            int k;
            while ((k = is.read(buf)) > 0) b.write(buf, 0, k);
            return new String(b.toByteArray(), StandardCharsets.UTF_8);
        }
    }
}
