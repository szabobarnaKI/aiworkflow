{smcl}
{* *! version 2.2.0  03dec2026}
{vieweralsosee "ntfy" "help ntfy"}{...}
{vieweralsosee "aiworkflow" "help aiworkflow"}{...}
{title:Title}

{phang}
{bf:alarm} {hline 2} Play a notification sound, even when Windows system sounds are off


{title:Syntax}

{p 8 15 2}
{cmd:alarm} [{it:#}] [{cmd:,} {it:options}]

{pstd}
{it:#} is the number of repetitions; it is the same as {opt repeat(#)}.

{synoptset 20 tabbed}{...}
{synopthdr}
{synoptline}
{synopt:{opt s:ound(name|path)}}sound to play; default is {cmd:Windows Ding}{p_end}
{synopt:{opt r:epeat(#)}}number of times to play the sound; default {cmd:1}{p_end}
{synopt:{opt d:elay(#)}}pause in seconds between repetitions; default {cmd:0.25}{p_end}
{synopt:{opt nowait}}return immediately and play the sound in the background{p_end}
{synopt:{opt list}}list the built-in Windows sounds as clickable links and exit{p_end}
{synoptline}


{title:Description}

{pstd}
{cmd:alarm} plays a {cmd:.wav} file directly, rather than through the Windows
sound scheme, so it is heard even when system sounds are turned off.
It uses Stata's built-in Java, so no other software, PowerShell or
administrator rights are needed, and no window opens. The sound is still
subject to the master volume and to Stata's volume in the Windows volume mixer. Typical use is at the end of a long do-file.

{pstd}
By default Stata waits until the sound (and all repetitions) has finished;
specify {opt nowait} to play it in the background instead.


{title:Options}

{phang}
{opt sound()}: if omitted, {cmd:Windows Ding.wav} is played; if that file does not
exist, the first available of {cmd:Windows Notify System Generic}, {cmd:Windows Notify},
{cmd:chimes} and {cmd:notify} is used. {opt sound()} accepts a name from {cmd:%WINDIR%\Media} with or without the
{cmd:.wav} extension and with or without the leading "Windows "
(e.g. {cmd:chimes}, {cmd:tada}, {cmd:Ding}, {cmd:Alarm01}, {cmd:Ring05}),
the shortcut {cmd:notify}, or a full path to any {cmd:.wav} file.
Use {cmd:alarm, list} to see what is available.

{phang}
{opt repeat(#)} plays the sound {it:#} times (default 1). The number can also be
typed directly after the command name: {cmd:alarm 3} is the same as
{cmd:alarm, repeat(3)}. If both are given they must agree.

{phang}
{opt delay(#)} sets the pause between the end of one repetition and the start
of the next, in seconds (fractions allowed, e.g. {cmd:delay(0.25)}).

{phang}
{opt nowait} makes {cmd:alarm} return immediately while the sound plays in the
background. Do not use it as the last command of a batch job
({cmd:stata /e do ...}): Stata may exit before the sound is heard.


{title:Examples}

{phang}{cmd:. alarm}{p_end}
{phang}{cmd:. alarm, sound(chimes)}{p_end}
{phang}{cmd:. alarm, sound(Alarm01) repeat(3) delay(0.5)}{p_end}
{phang}{cmd:. alarm 3}{space 17}(3 times, default 0.25-second pause){p_end}
{phang}{cmd:. alarm 2, sound(tada) delay(1)}{p_end}
{phang}{cmd:. alarm, sound("C:\Users\me\Music\done.wav") nowait}{p_end}
{phang}{cmd:. alarm, list}{p_end}


{title:Stored results}

{synoptset 15 tabbed}{...}
{synopt:{cmd:r(file)}}full path of the sound played{p_end}
{synopt:{cmd:r(repeat)}}number of repetitions{p_end}
{synopt:{cmd:r(delay)}}delay in seconds{p_end}


{title:Return codes}

{pstd}
198 invalid number of repetitions or {opt delay()}; 601 sound file not found;
498 the file cannot be played (not a supported .wav); 677 other Java errors.
Requires Stata 16 or later (Stata 16: see {help alarm##stata16:Stata 16 compatibility}) and Windows
(sounds in {cmd:%WINDIR%\Media}).


{marker stata16}{...}
{title:Stata 16 compatibility}

{pstd}
On Stata 17 and later, {cmd:alarm} runs its Java code from the embedded {cmd:java:} block
of the ado-file. Stata 16 has no embedded Java, so there it calls the same Java code from the
plugin {cmd:aiworkflow.jar} (installed with the {helpb aiworkflow} package) through {helpb javacall}.
This plugin route was tested on Stata 19 by forcing it, but compatibility with Stata 16 itself is
{bf:assumed, not confirmed}: it has not been tested on a Stata 16 installation.

{pstd}
On Windows, Stata keeps {cmd:aiworkflow.jar} locked once a command has used it, so updating
or uninstalling the package can fail with error 608. Type {cmd:discard} first, or restart Stata.

{pstd}
Feedback on whether {cmd:alarm} works on Stata 16, or what goes wrong there, is much appreciated:
please write to {ul:barna.szabo@ki.se}.


{title:AI disclosure}

{pstd}
This command was developed using substantial work from Claude AI (Anthropic), with human supervision.
{p_end}


{title:Author}

{pstd}
Barna Szabó-Söderberg{break}
{it:Karolinska Institutet}{break}
{ul:barna.szabo@ki.se}
{p_end}
