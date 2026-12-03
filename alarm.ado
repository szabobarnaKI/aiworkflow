*! version 2.2.0  03dec2026
*! alarm: play a notification sound (works even when Windows system sounds are off)
*! Plays .wav files with Stata's built-in Java (javax.sound); no PowerShell.
program define alarm, rclass
    version 16

    * repetitions may be given as  alarm 3  or  alarm, repeat(3)
    syntax [anything(name=nrep id="number of repetitions")] ///
           [, Sound(string) Repeat(string) Delay(real 0.25) noWAIT LIST]

    * ---------------------------------------------------------------
    * Location of the built-in Windows sounds
    * ---------------------------------------------------------------
    local windir : env WINDIR
    if `"`windir'"' == "" local windir "C:\Windows"
    local media `"`windir'\Media"'

    * ---------------------------------------------------------------
    * alarm, list  -> show available sounds as clickable links
    * ---------------------------------------------------------------
    if "`list'" != "" {
        local files : dir `"`media'"' files "*.wav", respectcase
        local nfiles : word count `files'
        if `nfiles' == 0 {
            di as txt `"No .wav files found in `media'"'
            return scalar N = 0
            exit
        }
        di as txt `"Sounds in `media' (click to play):"'
        foreach f of local files {
            local nm = substr(`"`f'"', 1, length(`"`f'"') - 4)
            di as txt `"  {stata alarm, sound("`nm'"):`nm'}"'
        }
        return scalar N = `nfiles'
        return local media `"`media'"'
        exit
    }

    * ---------------------------------------------------------------
    * Check options
    * ---------------------------------------------------------------
    local nrep   = strtrim(`"`nrep'"')
    local repeat = strtrim(`"`repeat'"')
    if `"`nrep'"' != "" {
        capture confirm integer number `nrep'
        if _rc | `"`nrep'"' == "." {
            di as err `"number of repetitions must be a positive integer; `nrep' found"'
            exit 198
        }
    }
    if `"`repeat'"' != "" {
        capture confirm integer number `repeat'
        if _rc | `"`repeat'"' == "." {
            di as err "repeat() must be a positive integer"
            exit 198
        }
    }
    if `"`nrep'"' != "" & `"`repeat'"' != "" {
        if `nrep' != `repeat' {
            di as err "number of repetitions given twice with different values (`nrep' and repeat(`repeat'))"
            exit 198
        }
    }
    if `"`repeat'"' == "" local repeat `"`nrep'"'
    if `"`repeat'"' == "" local repeat 1
    local repeat = `repeat'
    if `repeat' < 1 {
        if `"`nrep'"' != "" di as err "number of repetitions must be a positive integer"
        else                di as err "repeat() must be a positive integer"
        exit 198
    }
    if missing(`delay') | `delay' < 0 {
        di as err "delay() must be a non-negative number of seconds"
        exit 198
    }
    * ---------------------------------------------------------------
    * Resolve the sound file
    *   - empty          -> Windows Ding.wav, else the first existing
    *                       of the other default candidates
    *   - "notify"       -> Windows Notify System Generic.wav
    *   - a bare name    -> <WINDIR>\Media\<name>.wav, then
    *                       <WINDIR>\Media\Windows <name>.wav
    *   - a path         -> used as given (.wav added if missing)
    * ---------------------------------------------------------------
    if `"`sound'"' == "" {
        local cands `""Windows Ding" "Windows Notify System Generic" "Windows Notify" "chimes" "notify""'
    }
    else {
        local s `"`sound'"'
        if lower(`"`s'"') == "notify" local s "Windows Notify System Generic"
        local cands `"`"`s'"'"'
    }

    local file ""
    foreach c of local cands {
        local f `"`c'"'
        if lower(substr(`"`f'"', -4, .)) != ".wav" local f `"`f'.wav"'
        if strpos(`"`f'"', "\") | strpos(`"`f'"', "/") | strpos(`"`f'"', ":") {
            local tries `"`"`f'"'"'
        }
        else {
            local tries `"`"`media'\\`f'"' `"`media'\Windows `f'"'"'
        }
        foreach t of local tries {
            capture confirm file `"`t'"'
            if !_rc {
                local file `"`t'"'
                continue, break
            }
        }
        if `"`file'"' != "" continue, break
    }

    if `"`file'"' == "" {
        if `"`sound'"' == "" di as err `"no default notification sound found in `media'"'
        else                 di as err `"sound file not found: `sound'"'
        di as err `"type {stata alarm, list} to see the available sounds"'
        exit 601
    }

    * ---------------------------------------------------------------
    * Play
    * ---------------------------------------------------------------
    local alj_file   `"`file'"'
    local alj_repeat "`repeat'"
    local alj_delay  = round(`delay' * 1000)
    * noWAIT option: local wait is empty by default (= wait), "nowait" if specified
    local alj_wait   = cond("`wait'" == "", 1, 0)
    local alj_rc     "677"

    * Java: embedded java: block on Stata 17+; on Stata 16 the same class from
    * aiworkflow.jar via javacall ($AIWORKFLOW_SIMVERSION simulates a version)
    local awv = c(stata_version)
    if "$AIWORKFLOW_SIMVERSION" != "" local awv = real("$AIWORKFLOW_SIMVERSION")
    if `awv' < 17 {
        capture findfile aiworkflow.jar
        if _rc {
            di as err "alarm: Stata 16 needs the Java plugin aiworkflow.jar on the adopath;"
            di as err "reinstall the package: net install aiworkflow, from(...) replace"
            exit 601
        }
        else {
            capture noisily javacall AlarmPlayer run16, jars(aiworkflow.jar)
            if _rc {
                local rc = _rc
                di as err "alarm: the Java plugin aiworkflow.jar could not be run (rc `rc')"
                exit `rc'
            }
        }
    }
    else {
        java: AlarmPlayer.run();
    }
    if `alj_rc' != 0 exit `alj_rc'

    return local file   `"`file'"'
    return scalar repeat = `repeat'
    return scalar delay  = `delay'
end

* embedded java: blocks need Stata 17; Stata 16 stops reading here and uses the
* same class from aiworkflow.jar (javacall, see the program above)
if c(stata_version) < 17 exit

java:
import com.stata.sfi.*;
import javax.sound.sampled.*;
import java.io.File;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;

public class AlarmPlayer {

    static String loc(String name) {
        String s = Macro.getLocal(name);
        return s == null ? "" : s.trim();
    }

    // called from Stata with  java: AlarmPlayer.run();
    // the return code is passed back in local alj_rc
    public static void run() {
        int rc;
        try { rc = play(); }
        catch (Throwable t) {
            SFIToolkit.errorln("AlarmPlayer: " + t);
            rc = 677;
        }
        Macro.setLocal("alj_rc", Integer.toString(rc));
    }

    static int play() {
        final File file = new File(loc("alj_file"));
        final int n;
        final long delayMs;
        try {
            n = Integer.parseInt(loc("alj_repeat"));
            delayMs = Long.parseLong(loc("alj_delay"));
        } catch (NumberFormatException e) {
            SFIToolkit.errorln("AlarmPlayer: invalid repeat or delay");
            return 198;
        }
        final boolean wait = loc("alj_wait").equals("1");

        // Validate in the calling thread so that errors reach Stata
        try {
            Clip test = openClip(file);
            test.close();
        } catch (Exception e) {
            SFIToolkit.errorln("AlarmPlayer: cannot play " + file.getPath() + ": " + e);
            return 498;
        }

        Runnable job = new Runnable() {
            public void run() { playLoop(file, n, delayMs); }
        };
        if (wait) {
            job.run();
        } else {
            Thread t = new Thread(job, "alarm-player");
            t.setDaemon(true);
            t.start();
        }
        return 0;
    }

    private static Clip openClip(File f) throws Exception {
        AudioInputStream ais = AudioSystem.getAudioInputStream(f);
        try {
            AudioFormat fmt = ais.getFormat();
            DataLine.Info info = new DataLine.Info(Clip.class, fmt);
            if (!AudioSystem.isLineSupported(info)) {
                // e.g. ADPCM or 24-bit files: convert to 16-bit PCM
                AudioFormat pcm = new AudioFormat(AudioFormat.Encoding.PCM_SIGNED,
                        fmt.getSampleRate(), 16, fmt.getChannels(),
                        fmt.getChannels() * 2, fmt.getSampleRate(), false);
                ais = AudioSystem.getAudioInputStream(pcm, ais);
                info = new DataLine.Info(Clip.class, pcm);
            }
            Clip clip = (Clip) AudioSystem.getLine(info);
            clip.open(ais);
            return clip;
        } finally {
            ais.close();
        }
    }

    private static void playLoop(File f, int n, long delayMs) {
        for (int i = 1; i <= n; i++) {
            try {
                Clip clip = openClip(f);
                final CountDownLatch done = new CountDownLatch(1);
                clip.addLineListener(new LineListener() {
                    public void update(LineEvent ev) {
                        if (ev.getType() == LineEvent.Type.STOP) done.countDown();
                    }
                });
                clip.start();
                long ms = clip.getMicrosecondLength() / 1000L;
                done.await(ms + 2000L, TimeUnit.MILLISECONDS);
                clip.close();
            } catch (Exception e) {
                return;
            }
            if (i < n && delayMs > 0) {
                try { Thread.sleep(delayMs); } catch (InterruptedException e) { return; }
            }
        }
    }
}
end
